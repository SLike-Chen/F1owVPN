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
import '../services/speed_meter.dart';
import '../services/storage_service.dart';

final storageServiceProvider = Provider<StorageService>((ref) => StorageService());

// ----------------------------------------------------------------------------
// Logs
// ----------------------------------------------------------------------------
final logProvider = NotifierProvider<LogController, List<LogEntry>>(LogController.new);

class LogController extends Notifier<List<LogEntry>> {
  @override
  List<LogEntry> build() => <LogEntry>[];

  void add(LogLevel level, String source, String message) {
    final next = [
      ...state,
      LogEntry(time: DateTime.now(), level: level, source: source, message: message),
    ];
    state = next.length > 800 ? next.sublist(next.length - 800) : next;
  }

  void clear() => state = <LogEntry>[];
}

// ----------------------------------------------------------------------------
// Theme / navigation
// ----------------------------------------------------------------------------
final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;
  void set(ThemeMode mode) => state = mode;
}

final themePresetIndexProvider = NotifierProvider<ThemePresetController, int>(ThemePresetController.new);

class ThemePresetController extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

final dynamicColorEnabledProvider = NotifierProvider<DynamicColorController, bool>(DynamicColorController.new);

class DynamicColorController extends Notifier<bool> {
  @override
  bool build() => true;
  void set(bool v) => state = v;
}

final tabIndexProvider = NotifierProvider<TabIndexController, int>(TabIndexController.new);

class TabIndexController extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

// ----------------------------------------------------------------------------
// Protocol + nodes
// ----------------------------------------------------------------------------
final protocolProvider = NotifierProvider<ProtocolController, ProtocolType>(ProtocolController.new);

class ProtocolController extends Notifier<ProtocolType> {
  @override
  ProtocolType build() => ProtocolType.ikev2;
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

/// Seed hosts come from the project brief (known FlowVPN hostnames). They are
/// placeholders only — latency is `null` (-> `--`) until actually measured.
const List<VpnNode> kSeedNodes = <VpnNode>[
  VpnNode(name: '香港 · DC1', host: 'dc1.hk.flow.host', country: 'Hong Kong', countryCode: 'HK'),
  VpnNode(name: '香港 · DC7', host: 'dc7.hk.flow.host', country: 'Hong Kong', countryCode: 'HK'),
  VpnNode(name: '韩国 · DC4', host: 'dc4.kr.flow.host', country: 'South Korea', countryCode: 'KR'),
  VpnNode(name: '荷兰 · NL', host: 'nl.vpn.bewhere.co.uk', country: 'Netherlands', countryCode: 'NL'),
];

final nodesProvider = NotifierProvider<NodesController, List<VpnNode>>(NodesController.new);

class NodesController extends Notifier<List<VpnNode>> {
  @override
  List<VpnNode> build() => List<VpnNode>.of(kSeedNodes);

  void replace(List<VpnNode> nodes) => state = nodes;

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
  VpnNode? build() => kSeedNodes.first;
  void select(VpnNode? node) => state = node;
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
    if (state.busy) return;
    if (state.connected || state.status == ConnectionStatus.unverified) {
      await disconnect();
    } else {
      await connect();
    }
  }

  Future<void> connect() async {
    final proto = ref.read(protocolProvider);
    final node = ref.read(selectedNodeProvider);
    if (node == null) {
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
    String? tlsHost;
    int? sshPort;
    int? sshTargetPort;
    try {
      username = await storage.readUsername();
      password = await storage.readPassword();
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
    final cfg = ref.read(configsProvider.notifier).firstOkFor(proto);
    if (cfg != null) {
      wg = cfg.wireGuard;
      ovpn = cfg.openVpn;
      ikev2 = cfg.ikev2;
    }
    final backend = createBackend(proto, _sink,
        host: node.host,
        username: username,
        password: password,
        wireGuard: wg,
        openVpn: ovpn,
        ikev2: ikev2,
        tlsHost: tlsHost,
        sshPort: sshPort,
        sshTargetPort: sshTargetPort);
    _backend = backend;
    _sub = backend.changes.listen((s) => state = s);
    _sink(LogLevel.info, proto.label, '目标节点 ${node.name} (${node.host})');
    await backend.connect();
    // ensure the final state is reflected deterministically (stream delivery is async)
    state = backend.snapshot;
    // real byte-rate sampling for transports that expose counters (TLS tunnels)
    if (backend is TunnelStats) {
      final TunnelStats stats = backend as TunnelStats;
      _meter = SpeedMeter();
      _statTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        final s = _meter!.sample(stats.uploadBytes, stats.downloadBytes, DateTime.now());
        state = state.copyWith(
            uploadBytesPerSec: s.upBps, downloadBytesPerSec: s.downBps);
      });
    }
  }

  Future<void> disconnect() async {
    await _backend?.disconnect();
    _statTimer?.cancel();
    _statTimer = null;
    _meter = null;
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
