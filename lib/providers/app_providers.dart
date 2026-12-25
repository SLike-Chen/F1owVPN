import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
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
import '../services/flow_api.dart';
import '../services/flow_portal.dart';
import '../services/ikev2_profile_parser.dart';
import '../views/settings/avatar_crop_page.dart';
import 'traffic_providers.dart';

final storageServiceProvider = Provider<StorageService>(
  (ref) => StorageService(),
);

// ----------------------------------------------------------------------------
// Logs
// ----------------------------------------------------------------------------
final logProvider = NotifierProvider<LogController, List<LogEntry>>(
  LogController.new,
);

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
    state = next.length > 300 ? next.sublist(next.length - 300) : next;
  }

  void clear() => state = <LogEntry>[];
}

// ----------------------------------------------------------------------------
// Theme / navigation
// ----------------------------------------------------------------------------
/// Overridden in `main()` with the mode read from storage before the first
/// frame, so startup never flashes the wrong theme.
final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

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

final tabIndexProvider = NotifierProvider<TabIndexController, int>(
  TabIndexController.new,
);

class TabIndexController extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

/// Tracks whether the Flutter UI is currently in the foreground so timers and
/// continuous animations pause cleanly while the VPN runs in the background.
final appInForegroundProvider =
    NotifierProvider<AppForegroundController, bool>(
      AppForegroundController.new,
    );

class AppForegroundController extends Notifier<bool> {
  @override
  bool build() => true;
  void set(bool foreground) {
    if (state != foreground) state = foreground;
  }
}

// ----------------------------------------------------------------------------
// Local user avatar (picked and persisted natively in app-private storage)
// ----------------------------------------------------------------------------
class AvatarSource {
  const AvatarSource({
    required this.path,
    required this.width,
    required this.height,
  });

  final String path;
  final int width;
  final int height;
}

class AvatarSourcePickResult {
  const AvatarSourcePickResult._({
    this.source,
    required this.cancelled,
    this.error,
  });

  const AvatarSourcePickResult.ok(AvatarSource source)
    : this._(source: source, cancelled: false);
  const AvatarSourcePickResult.cancelled() : this._(cancelled: true);
  const AvatarSourcePickResult.fail([String? error])
    : this._(cancelled: false, error: error);

  final AvatarSource? source;
  final bool cancelled;
  final String? error;

  bool get ok => source != null && !cancelled;
}

class AvatarPickResult {
  const AvatarPickResult._({
    required this.saved,
    required this.cancelled,
    this.error,
  });

  const AvatarPickResult.ok() : this._(saved: true, cancelled: false);
  const AvatarPickResult.cancelled() : this._(saved: false, cancelled: true);
  const AvatarPickResult.fail([String? error])
    : this._(saved: false, cancelled: false, error: error);

  final bool saved;
  final bool cancelled;
  final String? error;
}

final avatarPathProvider = NotifierProvider<AvatarController, String?>(
  AvatarController.new,
);

class AvatarController extends Notifier<String?> {
  static const MethodChannel _channel = MethodChannel(
    'com.f1ow.slike.app/avatar',
  );

  @override
  String? build() {
    unawaited(_load());
    return null;
  }

  Future<void> _load() async {
    try {
      final path = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kAvatarPath);
      if (path != null && path.isNotEmpty && File(path).existsSync()) {
        state = path;
      }
    } catch (_) {}
  }

  Future<AvatarSourcePickResult> pickSource() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'pickAvatarSource',
      );
      if (raw == null) return const AvatarSourcePickResult.cancelled();
      final path = '${raw['path'] ?? ''}'.trim();
      final rawW = raw['width'];
      final rawH = raw['height'];
      final width = rawW is int ? rawW : int.tryParse('$rawW') ?? 0;
      final height = rawH is int ? rawH : int.tryParse('$rawH') ?? 0;
      if (path.isEmpty || !File(path).existsSync() || width <= 0 || height <= 0) {
        return const AvatarSourcePickResult.fail('所选图片无法读取');
      }
      return AvatarSourcePickResult.ok(
        AvatarSource(path: path, width: width, height: height),
      );
    } on PlatformException catch (e) {
      final message = e.message?.trim();
      final reason = (message != null && message.isNotEmpty) ? message : e.code;
      ref.read(logProvider.notifier).add(LogLevel.warning, 'Avatar', reason);
      return AvatarSourcePickResult.fail(reason);
    } catch (e) {
      final reason = '$e';
      ref.read(logProvider.notifier).add(LogLevel.warning, 'Avatar', reason);
      return AvatarSourcePickResult.fail(reason);
    }
  }

  Future<AvatarPickResult> cropAndSave({
    required String sourcePath,
    required NormalizedCropRect crop,
    int quarterTurns = 0,
  }) async {
    try {
      final oldPath = state;
      final path = await _channel.invokeMethod<String>('cropAndSaveAvatar', {
        'sourcePath': sourcePath,
        'left': crop.left,
        'top': crop.top,
        'right': crop.right,
        'bottom': crop.bottom,
        'quarterTurns': quarterTurns,
      });
      if (path == null || path.isEmpty) {
        return const AvatarPickResult.cancelled();
      }
      if (!File(path).existsSync()) {
        return const AvatarPickResult.fail('保存的文件不存在');
      }
      if (oldPath != null && oldPath.isNotEmpty) {
        PaintingBinding.instance.imageCache.evict(
          FileImage(File(oldPath)),
        );
      }
      await ref
          .read(storageServiceProvider)
          .savePref(StorageService.kAvatarPath, path);
      state = path;
      return const AvatarPickResult.ok();
    } on PlatformException catch (e) {
      final message = e.message?.trim();
      final reason = (message != null && message.isNotEmpty) ? message : e.code;
      ref.read(logProvider.notifier).add(LogLevel.warning, 'Avatar', reason);
      return AvatarPickResult.fail(reason);
    } catch (e) {
      final reason = '$e';
      ref.read(logProvider.notifier).add(LogLevel.warning, 'Avatar', reason);
      return AvatarPickResult.fail(reason);
    }
  }

  Future<void> discardSource(String sourcePath) async {
    try {
      await _channel.invokeMethod<void>('discardAvatarSource', {
        'sourcePath': sourcePath,
      });
    } catch (_) {}
  }

  Future<void> clear() async {
    final oldPath = state;
    try {
      await _channel.invokeMethod<void>('deleteAvatar');
    } catch (_) {}
    if (oldPath != null && oldPath.isNotEmpty) {
      PaintingBinding.instance.imageCache.evict(FileImage(File(oldPath)));
      try {
        final oldFile = File(oldPath);
        if (oldFile.existsSync()) await oldFile.delete();
      } catch (_) {}
    }
    try {
      await ref
          .read(storageServiceProvider)
          .deletePref(StorageService.kAvatarPath);
    } catch (_) {}
    state = null;
  }
}

// ----------------------------------------------------------------------------
// Favourites — pinned to the top of the node list.
//
// Keys are namespaced so a node and a country can be stored side by side:
//   n:<host>   a single node
//   c:<country> every node in that country
// ----------------------------------------------------------------------------
final favoritesProvider = NotifierProvider<FavoritesController, Set<String>>(
  FavoritesController.new,
);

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
// Latency-test scope (settings) and user-defined node order (drag to sort).
// ----------------------------------------------------------------------------
enum ProbeScope { all, favorites }

final probeScopeProvider = NotifierProvider<ProbeScopeController, ProbeScope>(
  ProbeScopeController.new,
);

class ProbeScopeController extends Notifier<ProbeScope> {
  @override
  ProbeScope build() {
    unawaited(_load());
    return ProbeScope.all;
  }

  Future<void> _load() async {
    try {
      final raw = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kProbeScope);
      if (raw == ProbeScope.favorites.name) state = ProbeScope.favorites;
    } catch (_) {}
  }

  void set(ProbeScope scope) {
    state = scope;
    unawaited(
      ref
          .read(storageServiceProvider)
          .savePref(StorageService.kProbeScope, scope.name),
    );
  }
}

/// Hosts in the order the user dragged them into. Hosts not listed keep the
/// server order after the listed ones.
final nodeOrderProvider = NotifierProvider<NodeOrderController, List<String>>(
  NodeOrderController.new,
);

class NodeOrderController extends Notifier<List<String>> {
  @override
  List<String> build() {
    unawaited(_load());
    return const <String>[];
  }

  Future<void> _load() async {
    try {
      final raw = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kNodeOrder);
      if (raw == null || raw.trim().isEmpty) return;
      state = raw
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
    } catch (_) {}
  }

  /// [visibleHosts] is the group currently on screen in display order; the
  /// dragged host is moved from [oldIndex] to [newIndex] (already adjusted\n  /// for the removal, as given by onReorderItem) within it.
  void move(List<String> visibleHosts, int oldIndex, int newIndex) {
    final list = [...visibleHosts];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    // Keep other hosts' relative order: put this group first, rest after.
    final rest = state.where((h) => !list.contains(h));
    state = [...list, ...rest];
    unawaited(
      ref
          .read(storageServiceProvider)
          .savePref(StorageService.kNodeOrder, state.join('\n')),
    );
  }
}

// ----------------------------------------------------------------------------
// Protocol + nodes
// ----------------------------------------------------------------------------
final protocolProvider = NotifierProvider<ProtocolController, ProtocolType>(
  ProtocolController.new,
);

class ProtocolController extends Notifier<ProtocolType> {
  @override
  // TLS on 443 is the transport that survives networks blocking TCP 1194,
  // so it is the safest default. Everything is still OpenVPN underneath.
  ProtocolType build() {
    unawaited(_load());
    return ProtocolType.tlsHttps;
  }

  Future<void> _load() async {
    try {
      final raw = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kDefaultProtocol);
      if (raw == null || raw.isEmpty) return;
      for (final p in ProtocolType.values) {
        if (p.name == raw && p != ProtocolType.wireguard) {
          if (state == ProtocolType.tlsHttps) {
            state = p;
          }
          break;
        }
      }
    } catch (_) {}
  }

  Future<void> _persist(ProtocolType p) async {
    try {
      await ref
          .read(storageServiceProvider)
          .savePref(StorageService.kDefaultProtocol, p.name);
    } catch (_) {}
  }

  void set(ProtocolType p, {bool persist = true}) {
    if (state == p) return;
    state = p;
    if (persist && p != ProtocolType.wireguard) {
      unawaited(_persist(p));
    }
    // Tear the previous engine down so the next tap starts cleanly instead of
    // talking to a backend that belongs to the protocol we just left.
    unawaited(ref.read(connectionProvider.notifier).handleProtocolChanged(p));
  }
}

// ----------------------------------------------------------------------------
// Imported configs (parsed .conf / .ovpn) — fed to the matching backend.
// ----------------------------------------------------------------------------
final configsProvider = NotifierProvider<ConfigsController, List<AppConfig>>(
  ConfigsController.new,
);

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

final nodesProvider = NotifierProvider<NodesController, List<VpnNode>>(
  NodesController.new,
);

class NodesController extends Notifier<List<VpnNode>> {
  @override
  List<VpnNode> build() => <VpnNode>[];

  void replace(List<VpnNode> nodes) {
    final prevLatency = <String, int>{
      for (final n in state)
        if (n.latencyMs != null) n.host: n.latencyMs!,
    };
    final merged = [
      for (final n in nodes)
        if (n.latencyMs == null && prevLatency.containsKey(n.host))
          n.copyWith(latencyMs: prevLatency[n.host])
        else
          n,
    ];
    state = merged;
    final current = ref.read(selectedNodeProvider);
    if (merged.isEmpty) {
      ref.read(selectedNodeProvider.notifier).select(null);
      return;
    }
    final active = ref.read(activeNodeProvider);
    if (active != null) {
      for (final node in merged) {
        if (node.host == active.host) {
          ref.read(activeNodeProvider.notifier).set(node);
          break;
        }
      }
    }
    VpnNode? match;
    if (current != null) {
      for (final node in merged) {
        if (node.host == current.host) {
          match = node;
          break;
        }
      }
    }
    if (current == null) {
      unawaited(_restoreSelection(merged));
      return;
    }
    if (match != null) {
      ref.read(selectedNodeProvider.notifier).syncFromList(match);
    } else {
      ref.read(selectedNodeProvider.notifier).select(merged.first);
    }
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

  /// Probes every node, or only [onlyHosts] when given (favourites scope),
  /// using a bounded pool of concurrent workers for responsive completion.
  Future<void> probeAll({int port = 1194, Set<String>? onlyHosts}) async {
    final hosts = [
      for (final n in state)
        if (onlyHosts == null || onlyHosts.contains(n.host)) n.host,
    ];
    if (hosts.isEmpty) return;
    var cursor = 0;
    const maxWorkers = 6;
    final workerCount = hosts.length < maxWorkers ? hosts.length : maxWorkers;
    await Future.wait([
      for (var w = 0; w < workerCount; w++)
        () async {
          while (cursor < hosts.length) {
            final host = hosts[cursor++];
            final ms = await probeTcpLatency(host, port: port);
            updateLatency(host, ms);
          }
        }(),
    ]);
  }

  void updateLatency(String host, int? ms) {
    final value = ms ?? -1;
    VpnNode? updated;
    state = [
      for (final n in state)
        if (n.host == host) (updated = n.copyWith(latencyMs: value)) else n,
    ];
    if (updated != null) {
      if (ref.read(selectedNodeProvider)?.host == host) {
        ref.read(selectedNodeProvider.notifier).syncFromList(updated);
      }
      if (ref.read(activeNodeProvider)?.host == host) {
        ref.read(activeNodeProvider.notifier).set(updated);
      }
    }
  }
}

final selectedNodeProvider = NotifierProvider<SelectedNodeController, VpnNode?>(
  SelectedNodeController.new,
);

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

  /// Updates the in-memory node snapshot (e.g. fresh latency) without
  /// rewriting [StorageService.kSelectedNodeHost].
  void syncFromList(VpnNode node) => state = node;
}

/// The node that the current tunnel was actually started against.
///
/// The node list stays selectable while connected, so the dashboard cannot use
/// [selectedNodeProvider] for the live exit card: picking a different node must
/// not relabel the tunnel that is already running.
final activeNodeProvider = NotifierProvider<ActiveNodeController, VpnNode?>(
  ActiveNodeController.new,
);

class ActiveNodeController extends Notifier<VpnNode?> {
  @override
  VpnNode? build() => null;

  void set(VpnNode? node) => state = node;

  void clear() => state = null;
}

// ----------------------------------------------------------------------------
// Per-app split tunneling (bypass packages)
// ----------------------------------------------------------------------------
class InstalledApp {
  const InstalledApp({
    required this.packageName,
    required this.label,
    required this.isSystem,
  });

  final String packageName;
  final String label;
  final bool isSystem;
}

const MethodChannel _appsChannel = MethodChannel('com.f1ow.slike.app/apps');

Future<List<InstalledApp>> fetchInstalledApps() async {
  final raw = await _appsChannel.invokeListMethod<dynamic>('listLaunchableApps');
  if (raw == null) return const <InstalledApp>[];
  final apps = <InstalledApp>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final pkg = '${item['packageName'] ?? ''}'.trim();
    if (pkg.isEmpty) continue;
    final label = '${item['label'] ?? pkg}'.trim();
    final isSystem = item['isSystem'] == true;
    apps.add(
      InstalledApp(
        packageName: pkg,
        label: label.isEmpty ? pkg : label,
        isSystem: isSystem,
      ),
    );
  }
  return apps;
}

final bypassPackagesProvider =
    NotifierProvider<BypassPackagesController, Set<String>>(
      BypassPackagesController.new,
    );

class BypassPackagesController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    unawaited(_load());
    return const <String>{};
  }

  Future<void> _load() async {
    try {
      final raw = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kBypassPackages);
      if (raw == null || raw.trim().isEmpty) return;
      final loaded = raw
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      state = loaded;
    } catch (_) {}
  }

  void toggle(String packageName) {
    final pkg = packageName.trim();
    if (pkg.isEmpty) return;
    final next = <String>{...state};
    if (!next.remove(pkg)) {
      next.add(pkg);
    }
    state = next;
    unawaited(_persist(next));
  }

  void setAll(Set<String> packages) {
    final next = packages
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    state = next;
    unawaited(_persist(next));
  }

  void clear() {
    state = const <String>{};
    unawaited(_persist(const <String>{}));
  }

  Future<void> _persist(Set<String> packages) async {
    try {
      final list = packages.toList()..sort();
      await ref
          .read(storageServiceProvider)
          .savePref(StorageService.kBypassPackages, list.join('\n'));
    } catch (_) {}
  }
}

// ----------------------------------------------------------------------------
// Disconnect guard (swipe-to-confirm when enabled)
// ----------------------------------------------------------------------------
final confirmDisconnectProvider =
    NotifierProvider<ConfirmDisconnectController, bool>(
      ConfirmDisconnectController.new,
    );

class ConfirmDisconnectController extends Notifier<bool> {
  @override
  bool build() {
    unawaited(_load());
    return false;
  }

  Future<void> _load() async {
    try {
      final raw = await ref
          .read(storageServiceProvider)
          .readPref(StorageService.kConfirmDisconnect);
      if (raw == 'true' || raw == '1') {
        state = true;
      } else if (raw == 'false' || raw == '0') {
        state = false;
      }
    } catch (_) {}
  }

  void set(bool value) {
    state = value;
    unawaited(_persist(value));
  }

  Future<void> _persist(bool value) async {
    try {
      await ref
          .read(storageServiceProvider)
          .savePref(StorageService.kConfirmDisconnect, value ? 'true' : 'false');
    } catch (_) {}
  }
}

// ----------------------------------------------------------------------------
// Connection controller (unified backend lifecycle)
// ----------------------------------------------------------------------------
final connectionProvider =
    NotifierProvider<ConnectionController, ConnectionSnapshot>(
      ConnectionController.new,
    );

/// TCP port that decides whether a node is usable for this protocol.
/// IKEv2 (UDP 500/4500) and WireGuard (UDP) cannot be probed with a TCP connect.
int? latencyPortFor(ProtocolType protocol) => switch (protocol) {
  ProtocolType.wireguard => 443,
  ProtocolType.openvpn => 1194,
  // IKEv2 itself is UDP 500/4500; TCP 443 is the reachability proxy the
  // official client also uses for its server-latency probe.
  ProtocolType.ikev2 => 443,
  ProtocolType.tlsHttps => 443,
  ProtocolType.tlsSmtp => 465,
  ProtocolType.ssh => 2222,
};

class ConnectionController extends Notifier<ConnectionSnapshot> {
  static const MethodChannel _tileChannel = MethodChannel(
    'com.f1ow.slike.app/tile',
  );

  TunnelBackend? _backend;
  StreamSubscription<ConnectionSnapshot>? _sub;
  Timer? _statTimer;
  Timer? _networkReconnectTimer;
  SpeedMeter? _meter;
  bool _inForeground = true;
  ConnectionSnapshot? _deferredSnapshot;

  @override
  ConnectionSnapshot build() {
    ref.onDispose(() {
      _networkReconnectTimer?.cancel();
      _statTimer?.cancel();
      _sub?.cancel();
      _backend?.dispose();
    });
    return ConnectionSnapshot.idle;
  }

  void _syncTile(ConnectionSnapshot snap) {
    final tileState = switch (snap.status) {
      ConnectionStatus.connected => 'connected',
      ConnectionStatus.connecting => 'connecting',
      _ => 'idle',
    };
    final activeNode = ref.read(activeNodeProvider);
    final nodeName = snap.status == ConnectionStatus.connected
        ? (activeNode?.name ?? '')
        : '';
    unawaited(() async {
      try {
        await _tileChannel.invokeMethod<void>('syncTileState', <String, String>{
          'state': tileState,
          'nodeName': nodeName,
        });
      } catch (_) {}
    }());
  }

  void _setState(ConnectionSnapshot next) {
    final prevStatus = state.status;
    // While the UI is backgrounded, skip redundant per-second byte/duration
    // rebuilds; status transitions (drop/reconnect/error) still propagate.
    if (!_inForeground && next.status == prevStatus) {
      _deferredSnapshot = next;
      return;
    }
    _deferredSnapshot = null;
    state = next;
    if (next.status != prevStatus) {
      _syncTile(next);
    }
  }

  /// Pauses foreground-only traffic polling when the app moves to background
  /// and restores live updates immediately upon resume.
  void setForeground(bool foreground) {
    if (_inForeground == foreground) return;
    _inForeground = foreground;
    if (!foreground) {
      _statTimer?.cancel();
      _statTimer = null;
      return;
    }
    final deferred = _deferredSnapshot;
    _deferredSnapshot = null;
    if (deferred != null) {
      state = deferred;
    }
    final backend = _backend;
    if (backend != null && state.status == ConnectionStatus.connected) {
      _startStatTimer(backend);
    }
  }

  void _startStatTimer(TunnelBackend backend) {
    _statTimer?.cancel();
    if (!_inForeground) return;
    _meter ??= SpeedMeter();
    _statTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_inForeground) return;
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
      ref
          .read(trafficHistoryProvider.notifier)
          .record(
            uploadBytesPerSec: current.uploadBytesPerSec,
            downloadBytesPerSec: current.downloadBytesPerSec,
            totalUploadBytes: current.totalUploadBytes > 0
                ? current.totalUploadBytes
                : null,
            totalDownloadBytes: current.totalDownloadBytes > 0
                ? current.totalDownloadBytes
                : null,
          );
    });
  }

  /// Debounced reconnect when Android reports a switch between non-VPN
  /// networks (e.g. Wi-Fi <-> cellular). strongSwan IKEv2 manages mobility
  /// natively via its own NetworkManager.
  void handleNetworkChanged() {
    if (state.status != ConnectionStatus.connected) return;
    final proto = ref.read(protocolProvider);
    if (proto == ProtocolType.ikev2 || proto == ProtocolType.wireguard) return;
    _networkReconnectTimer?.cancel();
    _networkReconnectTimer = Timer(const Duration(seconds: 2), () {
      if (state.status != ConnectionStatus.connected) return;
      final currentProto = ref.read(protocolProvider);
      if (currentProto == ProtocolType.ikev2 ||
          currentProto == ProtocolType.wireguard) {
        return;
      }
      _sink(LogLevel.info, currentProto.label, '检测到网络切换，正在重连隧道…');
      unawaited(connect());
    });
  }

  LogSink get _sink =>
      (level, source, message) =>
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
    var node = ref.read(selectedNodeProvider);
    node = await _reachableNode(proto, node);
    final cfg = ref.read(configsProvider.notifier).firstOkFor(proto);
    final fallbackHost =
        cfg?.openVpn?.primaryRemote?.host ??
        cfg?.ikev2?.gateway ??
        (cfg?.wireGuard?.peers.isNotEmpty == true
            ? cfg!.wireGuard!.peers.first.endpointHost
            : null);
    final host = node?.host ?? fallbackHost;
    if (host == null || host.isEmpty) {
      _sink(LogLevel.warning, 'App', '未选择节点，无法连接');
      _setState(state.copyWith(status: ConnectionStatus.error, message: '未选择节点'));
      return;
    }
    _networkReconnectTimer?.cancel();
    _networkReconnectTimer = null;
    await _sub?.cancel();
    _sub = null;
    await _releaseBackend();
    _statTimer?.cancel();
    _meter = null;
    final storage = ref.read(storageServiceProvider);
    String? username;
    String? password;
    String? vpnPassword;
    String? tlsHost;
    String? tlsSni;
    int? sshPort;
    int? sshTargetPort;
    WireGuardAccountConfig? wgAccount;
    try {
      username = await storage.readUsername();
      password = await storage.readPassword();
      vpnPassword = await storage.readVpnPassword();
      wgAccount = await storage.readWireGuardAccount();
      final th = await storage.readPref(StorageService.kTlsTunnelHost);
      if (th != null && th.trim().isNotEmpty) tlsHost = th.trim();
      final sni = await storage.readPref(StorageService.kTlsTunnelSni);
      if (sni != null && sni.trim().isNotEmpty) tlsSni = sni.trim();
      sshPort = int.tryParse(
        await storage.readPref(StorageService.kSshPort) ?? '',
      );
      sshTargetPort = int.tryParse(
        await storage.readPref(StorageService.kSshTargetPort) ?? '',
      );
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
    if (proto == ProtocolType.wireguard && wg == null && wgAccount != null) {
      wg = wgAccount.toNodeConfig(host);
      _sink(
        LogLevel.info,
        proto.label,
        '已按当前节点生成 WireGuard 配置（$host:${wgAccount.endpointPort}）',
      );
    }
    // IKEv2 profiles are issued per node by ss.php; fetch one when the user
    // did not import a static profile of their own.
    if (proto == ProtocolType.ikev2 && ikev2 == null && node != null) {
      final api = FlowApiClient();
      try {
        final raw = await api.fetchIkev2Profile(
          serverName: node.name,
          host: node.host,
          username: username ?? '',
        );
        ikev2 = Ikev2ProfileParser.parse(raw);
        _sink(
          LogLevel.info,
          proto.label,
          '已获取 ${node.name} 的 IKEv2 配置（${ikev2.serverIdentity}）',
        );
      } catch (e) {
        _sink(
          LogLevel.warning,
          proto.label,
          'IKEv2 配置下发失败：${redactLogMessage('$e')}',
        );
      } finally {
        api.close();
      }
    }
    final bypass = ref.read(bypassPackagesProvider).toList()..sort();
    if (bypass.isNotEmpty) {
      _sink(LogLevel.info, proto.label, '已绕过 ${bypass.length} 个应用直连');
    }
    final backend = createBackend(
      proto,
      _sink,
      host: host,
      username: username,
      password: password,
      vpnPassword: vpnPassword,
      wireGuard: wg,
      openVpn: ovpn,
      ikev2: ikev2,
      tlsHost: tlsHost,
      tlsSni: tlsSni,
      sshPort: sshPort,
      sshTargetPort: sshTargetPort,
      bypassPackages: bypass,
    );
    _backend = backend;
    ref.read(activeNodeProvider.notifier).set(node);
    _sub = backend.changes.listen((s) => _setState(s));
    final targetName = node?.name ?? host;
    _sink(LogLevel.info, proto.label, '目标节点 $targetName ($host)');
    await backend.connect();
    // ensure the final state is reflected deterministically (stream delivery is async)
    _setState(backend.snapshot);
    if (!state.connected && !state.busy) {
      ref.read(activeNodeProvider.notifier).clear();
    }
    ref.read(trafficHistoryProvider.notifier).reset();
    // One-second sampling drives both the live figures and the dashboard chart.
    // OpenVPN reports its own rates; counter-based tunnels are converted here.
    _meter = SpeedMeter();
    _startStatTimer(backend);
  }

  Future<void> disconnect() async {
    _networkReconnectTimer?.cancel();
    _networkReconnectTimer = null;
    try {
      await _backend?.disconnect().timeout(const Duration(seconds: 6));
    } catch (_) {}
    _statTimer?.cancel();
    _statTimer = null;
    _meter = null;
    ref
        .read(trafficHistoryProvider.notifier)
        .record(
          uploadBytesPerSec: 0,
          downloadBytesPerSec: 0,
          totalUploadBytes: state.totalUploadBytes,
          totalDownloadBytes: state.totalDownloadBytes,
        );
    ref.read(activeNodeProvider.notifier).clear();
    _setState(_backend?.snapshot ?? ConnectionSnapshot.idle);
    if (state.status == ConnectionStatus.error) {
      // A failed engine keeps its error snapshot; leaving it on screen makes
      // the next tap look like a no-op, so fall back to a neutral state.
      _setState(
        state.copyWith(
          status: ConnectionStatus.disconnected,
          message: '',
        ),
      );
    }
  }

  /// Stops and disposes the current engine, tolerating a wedged native layer.
  Future<void> _releaseBackend() async {
    final old = _backend;
    _backend = null;
    if (old == null) return;
    try {
      await old.disconnect().timeout(const Duration(seconds: 4));
    } catch (_) {}
    try {
      await old.dispose().timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// Called when the user picks another protocol. Keeps the node selection and
  /// logs, but drops the previous tunnel and any stale error card.
  Future<void> handleProtocolChanged(ProtocolType next) async {
    _networkReconnectTimer?.cancel();
    _networkReconnectTimer = null;
    _statTimer?.cancel();
    _statTimer = null;
    _meter = null;
    await _sub?.cancel();
    _sub = null;
    await _releaseBackend();
    ref.read(activeNodeProvider.notifier).clear();
    _setState(ConnectionSnapshot.idle.copyWith(protocol: next.label));
  }

  Future<int?> measureSelected() async {
    final node = ref.read(selectedNodeProvider);
    if (node == null) return null;
    final port = latencyPortFor(ref.read(protocolProvider)) ?? 443;
    final ms = await probeTcpLatency(node.host, port: port);
    ref.read(nodesProvider.notifier).updateLatency(node.host, ms);
    return ms;
  }

  /// Never swaps the node the user picked. If the protocol's TCP port looks
  /// closed we only log a warning and still try the chosen node, so a failure
  /// is reported honestly instead of silently connecting somewhere else.
  Future<VpnNode?> _reachableNode(
    ProtocolType proto,
    VpnNode? preferred,
  ) async {
    final port = latencyPortFor(proto);
    if (port == null || preferred == null) return preferred;
    if (await probeTcpLatency(preferred.host, port: port) == null) {
      _sink(
        LogLevel.warning,
        proto.label,
        '${preferred.name} 的 $port 端口探测未通，仍将按你的选择尝试连接；'
        '如连不上，可手动换节点或协议',
      );
    }
    return preferred;
  }
}