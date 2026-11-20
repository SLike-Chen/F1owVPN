import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../backends/protocol_backends.dart';
import '../backends/tunnel_backend.dart';
import '../models/app_config.dart';
import '../models/connection_state.dart';
import '../models/ikev2_profile.dart';
import '../models/log_entry.dart';
import '../models/node.dart';
import '../models/protocol_type.dart';
import '../models/tunnel_config.dart';
import '../services/network_probe.dart';
import '../services/log_redaction.dart';
import '../services/speed_meter.dart';
import '../services/storage_service.dart';
import 'traffic_providers.dart';

final storageServiceProvider = Provider<StorageService>((ref) => StorageService());

// ----------------------------------------------------------------------------
// Logs
// ----------------------------------------------------------------------------
final logProvider = NotifierProvider<LogController, List<LogEntry>>(LogController.new);

class LogController extends Notifier<List<LogEntry>> {
  @override
  List<LogEntry> build() => <LogEntry>[];

  void add(LogLevel level, String source, String message) {
    final safeMessage = redactLogMessage(message);
    final next = [
      ...state,
      LogEntry(
        time: DateTime.now(),
        level: level,
        source: source,
        message: safeMessage,
      ),
    ];
    state = next.length > 800 ? next.sublist(next.length - 800) : next;
  }

  void clear() => state = <LogEntry>[];
}

// ----------------------------------------------------------------------------
// Theme / navigation
// ----------------------------------------------------------------------------
/// Overridden in `main()` with the mode read from storage before the first
/// frame, so startup never flashes the wrong theme.
final initialThemeModeProvider =
    Provider<ThemeMode>((ref) => ThemeMode.system);

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(initialThemeModeProvider);

  /// Light / dark / system — the only appearance choice in the app.
  void set(ThemeMode mode, {bool persist = true}) {
    state = mode;
    if (persist) {
      unawaited(
        ref
            .read(storageServiceProvider)
            .savePref(StorageService.kThemeMode, mode.name),
      );
    }
  }

}

final tabIndexProvider = NotifierProvider<TabIndexController, int>(TabIndexController.new);

class TabIndexController extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

// ----------------------------------------------------------------------------
// Favourites — pinned to the top of the node list.
//
// Keys are namespaced so a node and a country can be stored side by side:
//   n:<host>   a single node
//   c:<country> every node in that country
// ----------------------------------------------------------------------------
final favoritesProvider =
    NotifierProvider<FavoritesController, Set<String>>(FavoritesController.new);

class FavoritesController extends Notifier<Set<String>> {
  static const _nodePrefix = 'n:';
  static const _countryPrefix = 'c:';

  @override
  Set<String> build() {
    unawaited(_load());
    return const <String>{};
  }

  Future<void> _load() async {
    try {
      final raw = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kFavorites);
      if (raw == null || raw.trim().isEmpty) return;
      state = raw
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toSet();
    } catch (_) {}
  }

  bool isNodeFavorite(String host) => state.contains('$_nodePrefix$host');

  bool isCountryFavorite(String country) =>
      state.contains('$_countryPrefix$country');

  Future<void> toggleNode(String host) async {
    final key = '$_nodePrefix$host';
    _toggle(key);
  }

  Future<void> toggleCountry(String country) async {
    if (country.trim().isEmpty) return;
    _toggle('$_countryPrefix$country');
  }

  void _toggle(String key) {
    final next = {...state};
    if (!next.remove(key)) next.add(key);
    state = next;
    unawaited(
      ref
          .read(storageServiceProvider)
          .savePref(StorageService.kFavorites, next.join('\n')),
    );
  }
}

// ----------------------------------------------------------------------------
// Protocol + nodes
// ----------------------------------------------------------------------------
final protocolProvider = NotifierProvider<ProtocolController, ProtocolType>(ProtocolController.new);

class ProtocolController extends Notifier<ProtocolType> {
  @override
  ProtocolType build() => ProtocolType.openvpn;
  void set(ProtocolType p) => state = p;
}

// ----------------------------------------------------------------------------
// Imported configs (parsed .conf / .ovpn) — fed to the matching backend.
// ----------------------------------------------------------------------------
final configsProvider = NotifierProvider<ConfigsController, List<AppConfig>>(ConfigsController.new);

class ConfigsController extends Notifier<List<AppConfig>> {
  @override
  List<AppConfig> build() => <AppConfig>[];

  void add(AppConfig c) => state = [...state, c];

  void removeAt(int i) {
    final l = [...state]..removeAt(i);
    state = l;
  }

  void clear() => state = <AppConfig>[];

  AppConfig? firstOkFor(ProtocolType p) {
    for (final c in state) {
      if (c.ok && c.protocol == p) return c;
    }
    return null;
  }
}

final nodesProvider = NotifierProvider<NodesController, List<VpnNode>>(NodesController.new);

class NodesController extends Notifier<List<VpnNode>> {
  @override
  List<VpnNode> build() => <VpnNode>[];

  void replace(List<VpnNode> nodes) {
    state = nodes;
    final current = ref.read(selectedNodeProvider);
    if (nodes.isEmpty) {
      ref.read(selectedNodeProvider.notifier).select(null);
      return;
    }
    VpnNode? match;
    if (current != null) {
      for (final node in nodes) {
        if (node.host == current.host) {
          match = node;
          break;
        }
      }
    }
    if (match == null && current == null) {
      unawaited(_restoreSelection(nodes));
      return;
    }
    ref.read(selectedNodeProvider.notifier).select(match ?? nodes.first);
  }

  Future<void> _restoreSelection(List<VpnNode> nodes) async {
    String? host;
    try {
      host = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kSelectedNodeHost);
    } catch (_) {}
    if (ref.read(selectedNodeProvider) != null) return;
    VpnNode? match;
    if (host != null) {
      for (final node in nodes) {
        if (node.host == host) {
          match = node;
          break;
        }
      }
    }
    ref.read(selectedNodeProvider.notifier).select(match ?? nodes.first);
  }

  Future<void> probeAll() async {
    final current = List<VpnNode>.of(state);
    for (var i = 0; i < current.length; i++) {
      final ms = await probeTcpLatency(current[i].host, port: 443);
      current[i] = current[i].copyWith(latencyMs: ms ?? -1);
    }
    state = current;
  }

  void updateLatency(String host, int? ms) {
    state = [
      for (final n in state)
        if (n.host == host) n.copyWith(latencyMs: ms ?? -1) else n,
    ];
  }
}

final selectedNodeProvider = NotifierProvider<SelectedNodeController, VpnNode?>(SelectedNodeController.new);

class SelectedNodeController extends Notifier<VpnNode?> {
  @override
  VpnNode? build() => null;

  void select(VpnNode? node) {
    state = node;
    final host = node?.host;
    if (host != null && host.isNotEmpty) {
      unawaited(
        ref
            .read(storageServiceProvider)
            .savePref(StorageService.kSelectedNodeHost, host),
      );
    }
  }
}

// ----------------------------------------------------------------------------
// Connection controller (unified backend lifecycle)
// ----------------------------------------------------------------------------
final connectionProvider =
    NotifierProvider<ConnectionController, ConnectionSnapshot>(ConnectionController.new);

class ConnectionController extends Notifier<ConnectionSnapshot> {
  TunnelBackend? _backend;
  StreamSubscription<ConnectionSnapshot>? _sub;
  Timer? _statTimer;
  SpeedMeter? _meter;

  @override
  ConnectionSnapshot build() {
    ref.onDispose(() {
      _statTimer?.cancel();
      _sub?.cancel();
      _backend?.dispose();
    });
    return ConnectionSnapshot.idle;
  }

  LogSink get _sink => (level, source, message) =>
      ref.read(logProvider.notifier).add(level, source, message);

  Future<void> toggle() async {
    if (state.status == ConnectionStatus.disconnecting) return;
    if (state.busy ||
        state.connected ||
        state.status == ConnectionStatus.unverified) {
      await disconnect();
    } else {
      await connect();
    }
  }

  Future<void> connect() async {
    final proto = ref.read(protocolProvider);
    final node = ref.read(selectedNodeProvider);
    final cfg = ref.read(configsProvider.notifier).firstOkFor(proto);
    final fallbackHost = cfg?.openVpn?.primaryRemote?.host ??
        cfg?.ikev2?.gateway ??
        (cfg?.wireGuard?.peers.isNotEmpty == true
            ? cfg!.wireGuard!.peers.first.endpointHost
            : null);
    final host = node?.host ?? fallbackHost;
    if (host == null || host.isEmpty) {
      _sink(LogLevel.warning, 'App', '未选择节点，无法连接');
      state = state.copyWith(status: ConnectionStatus.error, message: '未选择节点');
      return;
    }
    await _sub?.cancel();
    await _backend?.dispose();
    _statTimer?.cancel();
    _meter = null;
    final storage = ref.read(storageServiceProvider);
    String? username;
    String? password;
    String? vpnPassword;
    String? tlsHost;
    int? sshPort;
    int? sshTargetPort;
    try {
      username = await storage.readUsername();
      password = await storage.readPassword();
      vpnPassword = await storage.readVpnPassword();
      final th = await storage.readPref(StorageService.kTlsTunnelHost);
      if (th != null && th.trim().isNotEmpty) tlsHost = th.trim();
      sshPort = int.tryParse(await storage.readPref(StorageService.kSshPort) ?? '');
      sshTargetPort = int.tryParse(await storage.readPref(StorageService.kSshTargetPort) ?? '');
    } catch (_) {
      // secure storage may be unavailable (e.g. tests) — proceed without prefs
    }
    WireGuardConfig? wg;
    OpenVpnConfig? ovpn;
    Ikev2Profile? ikev2;
    if (cfg != null) {
      wg = cfg.wireGuard;
      ovpn = cfg.openVpn;
      ikev2 = cfg.ikev2;
    }
    final backend = createBackend(proto, _sink,
        host: host,
        username: username,
        password: password,
        vpnPassword: vpnPassword,
        wireGuard: wg,
        openVpn: ovpn,
        ikev2: ikev2,
        tlsHost: tlsHost,
        sshPort: sshPort,
        sshTargetPort: sshTargetPort);
    _backend = backend;
    _sub = backend.changes.listen((s) => state = s);
    final targetName = node?.name ?? host;
    _sink(LogLevel.info, proto.label, '目标节点 $targetName ($host)');
    await backend.connect();
    // ensure the final state is reflected deterministically (stream delivery is async)
    state = backend.snapshot;
    ref.read(trafficHistoryProvider.notifier).reset();
    // One-second sampling drives both the live figures and the dashboard chart.
    // OpenVPN reports its own rates; counter-based tunnels are converted here.
    _meter = SpeedMeter();
    _statTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (backend is TunnelStats) {
        final TunnelStats stats = backend as TunnelStats;
        final s = _meter!.sample(
          stats.uploadBytes,
          stats.downloadBytes,
          DateTime.now(),
        );
        state = state.copyWith(
          uploadBytesPerSec: s.upBps,
          downloadBytesPerSec: s.downBps,
          totalUploadBytes: stats.uploadBytes,
          totalDownloadBytes: stats.downloadBytes,
        );
      }
      final current = state;
      if (current.status != ConnectionStatus.connected) return;
      ref.read(trafficHistoryProvider.notifier).record(
            uploadBytesPerSec: current.uploadBytesPerSec,
            downloadBytesPerSec: current.downloadBytesPerSec,
            totalUploadBytes:
                current.totalUploadBytes > 0 ? current.totalUploadBytes : null,
            totalDownloadBytes: current.totalDownloadBytes > 0
                ? current.totalDownloadBytes
                : null,
          );
    });
  }

  Future<void> disconnect() async {
    await _backend?.disconnect();
    _statTimer?.cancel();
    _statTimer = null;
    _meter = null;
    ref.read(trafficHistoryProvider.notifier).record(
          uploadBytesPerSec: 0,
          downloadBytesPerSec: 0,
          totalUploadBytes: state.totalUploadBytes,
          totalDownloadBytes: state.totalDownloadBytes,
        );
    state = _backend?.snapshot ?? ConnectionSnapshot.idle;
  }

  Future<int?> measureSelected() async {
    final node = ref.read(selectedNodeProvider);
    if (node == null) return null;
    final ms = await probeTcpLatency(node.host, port: 443);
    ref.read(nodesProvider.notifier).updateLatency(node.host, ms);
    return ms;
  }
}
