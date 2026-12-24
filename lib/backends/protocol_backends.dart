import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:openvpn_flutter/openvpn_flutter.dart';

import '../models/connection_state.dart';
import '../models/ikev2_profile.dart';
import '../models/log_entry.dart';
import '../models/protocol_type.dart';
import '../models/tunnel_config.dart';
import '../services/ikev2_native.dart';
import '../services/ovpn_builder.dart';
import '../services/ssh_tunnel.dart';
import '../services/tls_tunnel.dart';
import '../services/wireguard_codec.dart';
import '../services/wireguard_native.dart';
import 'tunnel_backend.dart';

/// Builds the inner tunnel that rides on top of an outer transport.
/// Overridable in tests so the transport can be exercised without native code.
typedef InnerVpnFactory = TunnelBackend Function();

/// Concrete backends. WireGuard / OpenVPN / IKEv2 need native kernels and TUN,
/// so they honestly report 未验证. TLS HTTPS / TLS SMTP / SSH actually establish
/// their OUTER transport with real network code and report "transport established,
/// data plane not wired" — never faking a full VPN connection.

class WireGuardBackend extends BaseBackend implements TunnelStats {
  WireGuardBackend(LogSink log, {this.config, WireGuardNative? native})
    : _native = native ?? WireGuardNative(),
      super(ProtocolType.wireguard, log);

  final WireGuardConfig? config;
  final WireGuardNative _native;

  Timer? _statsTimer;
  bool _stopRequested = false;
  int _upBytes = 0;
  int _downBytes = 0;
  DateTime? _connectedAt;
  DateTime? _lastSampleAt;

  @override
  int get uploadBytes => _upBytes;

  @override
  int get downloadBytes => _downBytes;

  @override
  String get unimplementedReason => '未导入 WireGuard 配置（.conf），也未同步账号密钥。';

  @override
  Future<void> connect() async {
    _stopRequested = false;
    _statsTimer?.cancel();
    _statsTimer = null;
    _upBytes = 0;
    _downBytes = 0;
    _connectedAt = null;
    _lastSampleAt = null;
    final cfg = config;
    if (cfg == null) {
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '未导入 WireGuard 配置（.conf），也未同步账号密钥，请先完成验证',
        ),
      );
      return;
    }
    log(LogLevel.info, type.label, '启动 WireGuard 内核（${cfg.primaryEndpoint}）');
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.connecting,
        message: '正在启动 WireGuard 内核…',
        protocol: type.label,
      ),
    );
    final supported = await _native.isSupported();
    if (!supported) {
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '原生 WireGuard 内核未接入（isSupported=false），未验证',
        ),
      );
      return;
    }
    final granted = await _native.isPrepared() || await _native.prepare();
    if (!granted) {
      log(LogLevel.error, type.label, '已取消系统 VPN 授权');
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.error,
          message: '已取消系统 VPN 授权',
          protocol: type.label,
        ),
      );
      return;
    }
    final r = await _native.up(
      name: 'f1ow0',
      uapi: WireGuardCodec.toConf(
        cfg,
        excludePackage: OpenVPNBackend.appPackageId,
      ),
    );
    if (r == 'ok') {
      _connectedAt = DateTime.now();
      _lastSampleAt = _connectedAt;
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.connected,
          message: '已连接 · ${cfg.primaryEndpoint}',
          protocol: type.label,
          duration: Duration.zero,
        ),
      );
      log(LogLevel.info, type.label, 'WireGuard 隧道已建立（${cfg.primaryEndpoint}）');
      _statsTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(_pollStats()),
      );
    } else if (r == 'unimplemented') {
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '原生 WireGuard 内核未接入，未验证',
        ),
      );
    } else {
      final msg = r == 'denied' ? '已取消系统 VPN 授权' : 'WireGuard 启动失败：$r';
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.error,
          message: msg,
          protocol: type.label,
        ),
      );
      log(LogLevel.error, type.label, msg);
    }
  }

  Future<void> _pollStats() async {
    if (_stopRequested || snapshot.status != ConnectionStatus.connected) return;
    final sample = await _native.stats();
    if (_stopRequested || snapshot.status != ConnectionStatus.connected) return;
    final now = DateTime.now();
    var upBps = snapshot.uploadBytesPerSec;
    var downBps = snapshot.downloadBytesPerSec;
    if (sample != null) {
      final prevAt = _lastSampleAt;
      final dt = prevAt == null
          ? 1.0
          : now.difference(prevAt).inMilliseconds / 1000.0;
      if (dt > 0.1) {
        final upDelta = sample.txBytes - _upBytes;
        final downDelta = sample.rxBytes - _downBytes;
        upBps = upDelta > 0 ? (upDelta / dt).round() : 0;
        downBps = downDelta > 0 ? (downDelta / dt).round() : 0;
      }
      _upBytes = sample.txBytes;
      _downBytes = sample.rxBytes;
      _lastSampleAt = now;
    }
    final dur = _connectedAt == null
        ? snapshot.duration
        : now.difference(_connectedAt!);
    emit(
      snapshot.copyWith(
        duration: dur,
        uploadBytesPerSec: upBps,
        downloadBytesPerSec: downBps,
        totalUploadBytes: _upBytes,
        totalDownloadBytes: _downBytes,
      ),
    );
  }

  @override
  Future<void> disconnect() async {
    _stopRequested = true;
    _statsTimer?.cancel();
    _statsTimer = null;
    await _native.down();
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }

  @override
  Future<void> dispose() async {
    _stopRequested = true;
    _statsTimer?.cancel();
    _statsTimer = null;
    await super.dispose();
  }
}

/// Real OpenVPN tunnel through openvpn_flutter (ics-openvpn + OpenVPN 2.7).
///
/// FlowVPN accounts authenticate with the Fort-Funston client certificate the
/// official app ships plus `auth-user-pass`, over TCP 1194. When the user
/// imported an `.ovpn` file that raw profile is used as-is; otherwise the
/// profile is assembled from the selected node and the bundled assets.
class OpenVPNBackend extends BaseBackend {
  OpenVPNBackend(
    LogSink log, {
    this.config,
    this.host,
    this.username,
    this.password,
    this.connectHost,
    this.connectPort,
    this.bypassPackages = const <String>[],
  }) : super(ProtocolType.openvpn, log);

  static const String certAsset = 'assets/ovpn/fort_funston_cert.pem';
  static const String keyAsset = 'assets/ovpn/fort_funston_key.pem';
  static const String caAsset = 'assets/ovpn/fort_funston_ca.pem';

  final OpenVpnConfig? config;
  final String? host;
  final String? username;
  final String? password;

  /// When set, the OpenVPN engine dials this endpoint instead of the node.
  /// TLS HTTPS / TLS SMTP / SSH use it to point at their local tunnel proxy.
  final String? connectHost;
  final int? connectPort;

  /// Android packages whose traffic stays outside the tunnel.
  ///
  /// The outer TLS/SSH sockets live in this app's process. Once the tun is up
  /// with a default route they would be routed back into the tunnel and the
  /// connection would die, so the app itself must always bypass its own VPN.
  /// This mirrors `VpnService.Builder.addDisallowedApplication(getPackageName())`.
  final List<String> bypassPackages;

  static const String appPackageId = 'com.f1ow.slike.app';

  OpenVPN? _engine;
  StreamSubscription<VPNStage>? _stageSub;
  StreamSubscription<VpnStatus>? _statusSub;
  StreamSubscription<VpnLog>? _logSub;
  bool _stopRequested = false;
  int _autoRetries = 0;
  Timer? _retryTimer;
  Timer? _connectTimeout;

  @override
  String get unimplementedReason {
    if (config != null || (host != null && host!.trim().isNotEmpty)) {
      return 'OpenVPN 未就绪';
    }
    return '未选择节点，也未导入 OpenVPN 配置（.ovpn）。';
  }

  @override
  Future<void> connect() async {
    _stopRequested = false;
    _connectTimeout?.cancel();
    final remoteHost = _effectiveHost();
    if (remoteHost == null) {
      _emitStatus(ConnectionStatus.error, '未选择节点，无法连接');
      return;
    }
    final user = username?.trim() ?? '';
    final pass = password ?? '';
    if (user.isEmpty) {
      _emitStatus(ConnectionStatus.error, '登录信息已失效，请重新登录');
      return;
    }
    if (pass.isEmpty) {
      _emitStatus(ConnectionStatus.error, '尚未获取连接密码，请先完成一次验证');
      return;
    }

    _emitStatus(ConnectionStatus.connecting, '正在准备 OpenVPN 配置…');
    String profile;
    try {
      profile = await _buildProfile(remoteHost, user, pass);
    } catch (e) {
      log(LogLevel.error, type.label, 'OpenVPN 配置准备失败：$e');
      _emitStatus(ConnectionStatus.error, 'OpenVPN 配置准备失败：$e');
      return;
    }

    final engine = OpenVPN(
      onVpnStageChanged: _onStage,
      onVpnStatusChanged: (status) {
        if (status != null) _onStatus(status);
      },
    );
    _engine = engine;
    _stageSub = engine.stageStream.listen(
      (stage) => _onStage(stage, stage.name),
    );
    _statusSub = engine.statusStream.listen(_onStatus);
    _logSub = engine.logStream.listen(_onLog);

    final tunnel = connectHost?.trim();
    log(
      LogLevel.info,
      type.label,
      tunnel != null && tunnel.isNotEmpty
          ? '经本地隧道 $tunnel:${connectPort ?? 1194} 连接 $remoteHost（证书 + 账号认证）'
          : '连接 $remoteHost:1194/tcp（证书 + 账号认证）',
    );
    try {
      await engine.initialize(
        showTrafficInNotification: true,
        disconnectOnTaskRemoved: false,
      );
      final started = await engine.connect(
        profile,
        'F1ow',
        username: user,
        password: pass,
        bypassPackages: bypassPackages.isEmpty ? null : bypassPackages,
      );
      if (!started && snapshot.status != ConnectionStatus.error) {
        _emitStatus(ConnectionStatus.error, '未能启动 VPN，请检查系统授权');
      } else if (started) {
        _connectTimeout = Timer(const Duration(seconds: 40), () {
          if (_stopRequested) return;
          if (snapshot.status == ConnectionStatus.connecting ||
              snapshot.status == ConnectionStatus.reconnecting) {
            log(LogLevel.warning, type.label, '连接超时（40 秒），已停止本次连接');
            _emitStatus(ConnectionStatus.error, '该节点无响应，请更换节点后重试');
            unawaited(_releaseEngine(stopSession: true));
          }
        });
      }
    } catch (e) {
      log(LogLevel.error, type.label, 'OpenVPN 启动失败：$e');
      _emitStatus(ConnectionStatus.error, 'OpenVPN 启动失败：$e');
      await _releaseEngine(stopSession: true);
    }
  }

  Future<String> _buildProfile(
    String remoteHost,
    String user,
    String pass,
  ) async {
    final raw = config?.raw;
    if (raw != null && raw.trim().isNotEmpty) return raw;
    final ca = await rootBundle.loadString(caAsset);
    final cert = await rootBundle.loadString(certAsset);
    final key = await rootBundle.loadString(keyAsset);
    final tunnel = connectHost?.trim();
    final remote = (tunnel != null && tunnel.isNotEmpty) ? tunnel : remoteHost;
    return OvpnBuilder.build(
      remoteHost: remote,
      port: connectPort ?? 1194,
      username: user,
      password: pass,
      ca: ca,
      cert: cert,
      key: key,
    );
  }

  String? _effectiveHost() {
    final raw = config?.raw;
    if (raw != null && raw.trim().isNotEmpty) {
      final remote = config?.primaryRemote;
      if (remote != null && remote.host.trim().isNotEmpty) {
        return remote.host.trim();
      }
    }
    final h = host?.trim();
    if (h != null && h.isNotEmpty) return h;
    final remote = config?.primaryRemote;
    if (remote != null && remote.host.trim().isNotEmpty) {
      return remote.host.trim();
    }
    return null;
  }

  void _onStage(VPNStage stage, String raw) {
    log(LogLevel.debug, type.label, 'stage: $raw');
    switch (stage) {
      case VPNStage.prepare:
        _emitStatus(ConnectionStatus.connecting, '等待系统 VPN 授权…');
      case VPNStage.authenticating:
      case VPNStage.authentication:
      case VPNStage.auth_pending:
        _emitStatus(ConnectionStatus.connecting, '正在验证账号…');
      case VPNStage.connected:
        _connectTimeout?.cancel();
        _autoRetries = 0;
        _emitStatus(
          ConnectionStatus.connected,
          '已连接 · ${_effectiveHost() ?? ''}',
        );
        log(LogLevel.info, type.label, 'OpenVPN 隧道已建立');
      case VPNStage.reconnect:
        _emitStatus(ConnectionStatus.reconnecting, '连接中断，正在重连…');
      case VPNStage.disconnecting:
      case VPNStage.exiting:
        _emitStatus(ConnectionStatus.disconnecting, '正在断开…');
      case VPNStage.disconnected:
        _connectTimeout?.cancel();
        if (_stopRequested ||
            snapshot.status == ConnectionStatus.disconnecting ||
            snapshot.status == ConnectionStatus.connected ||
            snapshot.status == ConnectionStatus.reconnecting) {
          emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
        }
      case VPNStage.denied:
        _connectTimeout?.cancel();
        _emitStatus(ConnectionStatus.error, '已取消系统 VPN 授权');
      case VPNStage.auth_failed:
        _connectTimeout?.cancel();
        _emitStatus(ConnectionStatus.error, '账号或密码被服务器拒绝');
      case VPNStage.no_network:
        _emitStatus(ConnectionStatus.connecting, '网络不可用，等待网络恢复…');
      case VPNStage.paused:
        _emitStatus(ConnectionStatus.connecting, 'VPN 已暂停，等待恢复…');
      case VPNStage.error:
        _connectTimeout?.cancel();
        if (!_stopRequested && _autoRetries < 3) {
          _autoRetries++;
          final delay = Duration(seconds: 2 * _autoRetries);
          log(
            LogLevel.warning,
            type.label,
            '连接被系统中断，$delay 后自动恢复（$_autoRetries/3）',
          );
          _emitStatus(ConnectionStatus.reconnecting, '连接中断，正在自动恢复…');
          _retryTimer?.cancel();
          _retryTimer = Timer(delay, _autoReconnect);
        } else {
          unawaited(_reportEngineError());
        }
      default:
        if (stage.isConnecting) {
          _emitStatus(ConnectionStatus.connecting, _stageLabel(stage));
        }
    }
  }

  String _stageLabel(VPNStage stage) => switch (stage) {
    VPNStage.resolve => '正在解析服务器地址…',
    VPNStage.tcp_connect || VPNStage.udp_connect => '正在连接服务器…',
    VPNStage.wait_connection => '等待服务器响应…',
    VPNStage.get_config => '正在获取服务器配置…',
    VPNStage.assign_ip || VPNStage.add_routes => '正在配置网络…',
    VPNStage.vpn_generate_config => '正在生成配置…',
    _ => '正在连接…',
  };

  Future<void> _reportEngineError() async {
    String? detail;
    try {
      detail = await _engine?.lastError();
    } catch (_) {}
    final message = (detail == null || detail.trim().isEmpty)
        ? 'OpenVPN 连接失败，请查看日志'
        : 'OpenVPN 连接失败：${detail.trim()}';
    log(LogLevel.error, type.label, message);
    _emitStatus(ConnectionStatus.error, message);
  }

  Future<void> _autoReconnect() async {
    if (_stopRequested) return;
    await _releaseEngine(stopSession: true);
    if (_stopRequested) return;
    await connect();
  }

  void _onStatus(VpnStatus status) {
    if (snapshot.status != ConnectionStatus.connected) return;
    final duration = status.connectedOn == null
        ? snapshot.duration
        : DateTime.now().difference(status.connectedOn!);
    final totalIn = int.tryParse(status.byteIn ?? '') ?? 0;
    final totalOut = int.tryParse(status.byteOut ?? '') ?? 0;
    emit(
      snapshot.copyWith(
        duration: duration.isNegative ? Duration.zero : duration,
        uploadBytesPerSec: status.speedOut ?? 0,
        downloadBytesPerSec: status.speedIn ?? 0,
        totalUploadBytes: totalOut,
        totalDownloadBytes: totalIn,
      ),
    );
  }

  void _onLog(VpnLog entry) {
    final level = switch (entry.level) {
      VpnLogLevel.debug || VpnLogLevel.verbose => LogLevel.debug,
      VpnLogLevel.info => LogLevel.info,
      VpnLogLevel.warning => LogLevel.warning,
      VpnLogLevel.error => LogLevel.error,
    };
    log(level, type.label, entry.message);
  }

  void _emitStatus(ConnectionStatus status, String message) {
    emit(
      snapshot.copyWith(
        status: status,
        message: message,
        protocol: type.label,
        uploadBytesPerSec: status == ConnectionStatus.connected
            ? snapshot.uploadBytesPerSec
            : 0,
        downloadBytesPerSec: status == ConnectionStatus.connected
            ? snapshot.downloadBytesPerSec
            : 0,
        duration: status == ConnectionStatus.connected
            ? snapshot.duration
            : Duration.zero,
      ),
    );
  }

  @override
  Future<void> disconnect() async {
    _stopRequested = true;
    _connectTimeout?.cancel();
    _retryTimer?.cancel();
    _retryTimer = null;
    log(LogLevel.info, type.label, '断开 OpenVPN');
    _emitStatus(ConnectionStatus.disconnecting, '正在断开…');
    await _releaseEngine(stopSession: true);
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }

  Future<void> _releaseEngine({required bool stopSession}) async {
    final engine = _engine;
    _engine = null;
    await _stageSub?.cancel();
    await _statusSub?.cancel();
    await _logSub?.cancel();
    _stageSub = null;
    _statusSub = null;
    _logSub = null;
    if (engine == null) return;
    if (stopSession) {
      try {
        await engine.disconnect();
      } catch (_) {}
    }
    engine.dispose();
  }

  @override
  Future<void> dispose() async {
    _connectTimeout?.cancel();
    _connectTimeout = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    await _releaseEngine(stopSession: true);
    await super.dispose();
  }
}

/// Real IKEv2-EAP tunnel through the bundled strongSwan engine.
///
/// The official client ships `libcharon.so`/`libstrongswan.so` and configures a
/// profile from `ss.php`: type `ikev2-eap`, gateway = remote.addr,
/// server identity = remote.id (`flow.host`), EAP identity = account email.
class Ikev2Backend extends BaseBackend implements TunnelStats {
  Ikev2Backend(
    LogSink log, {
    this.profile,
    this.username,
    this.password,
    Ikev2Native? native,
  }) : _native = native ?? Ikev2Native(),
       super(ProtocolType.ikev2, log);

  final Ikev2Profile? profile;
  final String? username;
  final String? password;
  final Ikev2Native _native;

  StreamSubscription<int>? _stateSub;
  StreamSubscription<Map<String, int>>? _trafficSub;
  Timer? _connectTimeout;
  bool _stopRequested = false;
  bool _handlingError = false;

  int _upBytes = 0;
  int _downBytes = 0;
  int _upSpeed = 0;
  int _downSpeed = 0;
  DateTime? _connectedAt;

  @override
  int get uploadBytes => _upBytes;

  @override
  int get downloadBytes => _downBytes;

  @override
  String get unimplementedReason =>
      profile == null ? '未获取到该节点的 IKEv2 配置' : 'IKEv2 尚未连接';

  @override
  Future<void> connect() async {
    _stopRequested = false;
    _handlingError = false;
    _connectTimeout?.cancel();
    final p = profile;
    if (p == null) {
      _fail('未获取到该节点的 IKEv2 配置（ss.php），请重新选择节点后重试');
      return;
    }
    final user = (p.eapId ?? username ?? '').trim();
    final pass = password ?? '';
    if (user.isEmpty) {
      _fail('登录信息已失效，请重新登录');
      return;
    }
    if (pass.isEmpty) {
      _fail('尚未获取连接密码，请先完成一次验证');
      return;
    }
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.connecting,
        message: '正在准备 IKEv2…',
        protocol: type.label,
      ),
    );
    if (!await _native.isSupported()) {
      _fail('本机未加载 IKEv2 引擎（strongSwan），请安装完整版 APK');
      return;
    }
    final granted = await _native.isPrepared() || await _native.prepare();
    if (!granted) {
      _fail('已取消系统 VPN 授权');
      return;
    }
    await _stateSub?.cancel();
    await _trafficSub?.cancel();
    _stateSub = _native.states.listen(_onState);
    _trafficSub = _native.traffic.listen(_onTraffic);
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.connecting,
        message: '正在与 ${p.gateway} 协商 IKEv2…',
      ),
    );
    log(
      LogLevel.info,
      type.label,
      'IKEv2-EAP ${p.gateway} · 身份 ${p.serverIdentity} · EAP $user',
    );
    final result = await _native.start(
      server: p.gateway,
      username: user,
      password: pass,
      remoteId: p.serverIdentity,
      localId: p.localId,
      name: p.name,
      suppressCertReqs: !p.certReq,
      disableCrl: p.disableCrl,
      disableOcsp: p.disableOcsp,
      strictRevocation: p.strictRevocation,
      ikeProposal: p.ikeProposal,
      espProposal: p.espProposal,
      mtu: p.mtu,
      port: p.port,
      natKeepAlive: p.natKeepAlive ?? 20,
    );
    if (result != 'ok') {
      await _stateSub?.cancel();
      await _trafficSub?.cancel();
      _stateSub = null;
      _trafficSub = null;
      _fail(result == 'denied' ? '已取消系统 VPN 授权' : 'IKEv2 启动失败：$result');
      return;
    }
    _connectTimeout = Timer(const Duration(seconds: 45), () {
      if (_stopRequested || snapshot.status == ConnectionStatus.connected) {
        return;
      }
      log(LogLevel.warning, type.label, 'IKEv2 协商超时（45 秒）');
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.error,
          message: 'IKEv2 协商超时，请更换节点或协议后重试',
        ),
      );
      _native.stop();
    });
  }

  void _onState(int state) {
    switch (state) {
      case 0: // DISABLED
        _connectTimeout?.cancel();
        if (_stopRequested || snapshot.status == ConnectionStatus.disconnecting) {
          emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
        } else if (snapshot.status == ConnectionStatus.connected) {
          unawaited(_reportUnexpectedDrop());
        }
      case 1: // CONNECTING
        emit(
          snapshot.copyWith(
            status: ConnectionStatus.connecting,
            message: '正在协商 IKEv2…',
            protocol: type.label,
          ),
        );
      case 2: // CONNECTED
        _connectTimeout?.cancel();
        _handlingError = false;
        _connectedAt = DateTime.now();
        emit(
          snapshot.copyWith(
            status: ConnectionStatus.connected,
            message: '已连接 · ${profile?.gateway ?? ''}',
            protocol: type.label,
            duration: Duration.zero,
          ),
        );
        log(LogLevel.info, type.label, 'IKEv2 隧道已建立');
      case 3: // DISCONNECTING
        emit(
          snapshot.copyWith(
            status: ConnectionStatus.disconnecting,
            message: '正在断开…',
          ),
        );
      case 4: // error
        _connectTimeout?.cancel();
        if (_handlingError || _stopRequested) return;
        _handlingError = true;
        unawaited(_reportError());
    }
  }

  Future<void> _appendCharonLogTail() async {
    final tail = await _native.charonLog();
    if (tail.isNotEmpty) {
      for (final line in tail.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isNotEmpty) {
          log(LogLevel.debug, type.label, 'charon: $trimmed');
        }
      }
    }
  }

  Future<void> _reportUnexpectedDrop() async {
    log(LogLevel.warning, type.label, 'IKEv2 连接意外中断');
    await _appendCharonLogTail();
    if (_stopRequested) return;
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.error,
        message: 'IKEv2 连接意外中断，请重试或查看日志',
        protocol: type.label,
      ),
    );
  }

  Future<void> _reportError() async {
    final code = await _native.charonError();
    final message = switch (code) {
      1 => '账号或密码被服务器拒绝',
      2 => 'IKEv2 服务器证书校验未通过，请查看日志中的详细原因',
      3 => '无法解析服务器地址',
      4 => '服务器不可达，请更换节点',
      6 => '缺少连接密码，请重新验证账号',
      7 => '服务器证书不可用',
      _ => 'IKEv2 连接失败，请查看日志',
    };
    log(LogLevel.error, type.label, 'IKEv2 错误 ${code ?? '?'}：$message');
    await _appendCharonLogTail();
    unawaited(_native.stop());
    if (_stopRequested) return;
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.error,
        message: message,
        protocol: type.label,
      ),
    );
  }

  void _onTraffic(Map<String, int> data) {
    _upSpeed = data['uploadSpeed'] ?? 0;
    _downSpeed = data['downloadSpeed'] ?? 0;
    final up = data['totalUpload'] ?? 0;
    final down = data['totalDownload'] ?? 0;
    if (up > _upBytes) _upBytes = up;
    if (down > _downBytes) _downBytes = down;
    if (snapshot.status != ConnectionStatus.connected) return;
    emit(
      snapshot.copyWith(
        uploadBytesPerSec: _upSpeed,
        downloadBytesPerSec: _downSpeed,
        totalUploadBytes: _upBytes,
        totalDownloadBytes: _downBytes,
        duration: _connectedAt == null
            ? snapshot.duration
            : DateTime.now().difference(_connectedAt!),
      ),
    );
  }

  void _fail(String message) {
    log(LogLevel.error, type.label, message);
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.error,
        message: message,
        protocol: type.label,
      ),
    );
  }

  @override
  Future<void> disconnect() async {
    _stopRequested = true;
    _connectTimeout?.cancel();
    _connectTimeout = null;
    log(LogLevel.info, type.label, '断开 IKEv2');
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.disconnecting,
        message: '正在断开…',
      ),
    );
    await _native.stop();
    await _stateSub?.cancel();
    await _trafficSub?.cancel();
    _stateSub = null;
    _trafficSub = null;
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }

  @override
  Future<void> dispose() async {
    _connectTimeout?.cancel();
    _connectTimeout = null;
    await _stateSub?.cancel();
    await _trafficSub?.cancel();
    await super.dispose();
  }
}

class TlsHttpsBackend extends BaseBackend implements TunnelStats {
  TlsHttpsBackend(
    LogSink log, {
    this.host,
    this.port = 443,
    this.trustAll = true,
    this.username,
    this.password,
    this.sniHost,
    this.bypassPackages = const <String>[],
    this.innerFactory,
  }) : super(ProtocolType.tlsHttps, log);

  final String? host;
  final int port;
  final bool trustAll;
  final String? username;
  final String? password;
  final String? sniHost;
  final List<String> bypassPackages;
  final InnerVpnFactory? innerFactory;
  TlsTunnelProxy? _tunnel;
  TunnelBackend? _vpn;
  StreamSubscription<ConnectionSnapshot>? _vpnSub;

  @override
  int get uploadBytes => _tunnel?.uploadBytes ?? 0;

  @override
  int get downloadBytes => _tunnel?.downloadBytes ?? 0;

  @override
  String get unimplementedReason => '未配置 TLS 隧道服务器';

  @override
  Future<void> connect() => _connectTls(
    ProtocolType.tlsHttps,
    TlsTunnelMode.httpConnect,
    'TLS HTTPS',
  );

  Future<void> _connectTls(
    ProtocolType type,
    TlsTunnelMode mode,
    String label,
  ) async {
    if (host == null || host!.isEmpty) {
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '未配置服务器地址，外层 $label 隧道未建立，未验证',
        ),
      );
      return;
    }
    log(LogLevel.info, label, '建立外层 $label 隧道 → $host:$port');
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.connecting,
        message: '正在建立外层 $label 隧道…',
        protocol: label,
      ),
    );
    final established = Completer<bool>();
    final proxy = TlsTunnelProxy(
      host: host!,
      port: port,
      mode: mode,
      trustAll: trustAll,
      onState: (s) {
        if (s == 'TLS_TUNNEL_ESTABLISHED' && !established.isCompleted) {
          established.complete(true);
        }
      },
    );
    Socket? probe;
    try {
      await proxy.start();
      probe = await Socket.connect(
        InternetAddress.loopbackIPv4,
        proxy.localPort,
        timeout: const Duration(seconds: 5),
      );
      var ok = false;
      try {
        ok = await established.future.timeout(const Duration(seconds: 10));
      } catch (_) {
        ok = false;
      }
      if (!ok) throw Exception('外层 TLS 握手失败');
      _tunnel = proxy;
      log(LogLevel.info, label, '外层 $label 隧道已建立（$host:$port），启动 OpenVPN');
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.connecting,
          message: '外层隧道已建立，正在启动 OpenVPN…',
        ),
      );
      final vpn =
          innerFactory?.call() ??
          OpenVPNBackend(
            log,
            host: host,
            connectHost: InternetAddress.loopbackIPv4.address,
            connectPort: proxy.localPort,
            username: username,
            password: password,
            bypassPackages: mergeBypassPackages(bypassPackages),
          );
      _vpn = vpn;
      _vpnSub = vpn.changes.listen((s) => emit(s.copyWith(protocol: label)));
      await vpn.connect();
      if (vpn.snapshot.status == ConnectionStatus.error ||
          vpn.snapshot.status == ConnectionStatus.unverified) {
        await _vpnSub?.cancel();
        _vpnSub = null;
        _vpn = null;
        await vpn.dispose();
        await proxy.close();
        _tunnel = null;
      }
    } catch (e) {
      await proxy.close();
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.error,
          message: '$label 隧道建立失败：$e',
        ),
      );
      log(LogLevel.error, label, '$label 隧道建立失败：$e');
    } finally {
      try {
        probe?.destroy();
      } catch (_) {}
    }
  }

  @override
  Future<void> disconnect() async {
    await _vpnSub?.cancel();
    _vpnSub = null;
    final vpn = _vpn;
    _vpn = null;
    try {
      await vpn?.dispose();
    } catch (_) {}
    await _tunnel?.close();
    _tunnel = null;
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }
}

class TlsSmtpBackend extends BaseBackend implements TunnelStats {
  TlsSmtpBackend(
    LogSink log, {
    this.host,
    this.port = 465,
    this.trustAll = true,
    this.username,
    this.password,
    this.sniHost,
    this.bypassPackages = const <String>[],
    this.innerFactory,
  }) : super(ProtocolType.tlsSmtp, log);

  final String? host;
  final int port;
  final bool trustAll;
  final String? username;
  final String? password;
  final String? sniHost;
  final List<String> bypassPackages;
  final InnerVpnFactory? innerFactory;
  TlsTunnelProxy? _tunnel;
  TunnelBackend? _vpn;
  StreamSubscription<ConnectionSnapshot>? _vpnSub;

  @override
  int get uploadBytes => _tunnel?.uploadBytes ?? 0;

  @override
  int get downloadBytes => _tunnel?.downloadBytes ?? 0;

  @override
  String get unimplementedReason => '未配置 TLS 隧道服务器';

  @override
  Future<void> connect() async {
    if (host == null || host!.isEmpty) {
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '未配置服务器地址，外层 TLS SMTP 隧道未建立，未验证',
        ),
      );
      return;
    }
    log(LogLevel.info, type.label, '建立外层 TLS SMTP 隧道 → $host:$port');
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.connecting,
        message: '正在建立外层 TLS SMTP 隧道…',
        protocol: type.label,
      ),
    );
    final established = Completer<bool>();
    final proxy = TlsTunnelProxy(
      host: host!,
      port: port,
      mode: TlsTunnelMode.smtp,
      trustAll: trustAll,
      onState: (s) {
        if (s == 'TLS_TUNNEL_ESTABLISHED' && !established.isCompleted) {
          established.complete(true);
        }
      },
    );
    Socket? probe;
    try {
      await proxy.start();
      probe = await Socket.connect(
        InternetAddress.loopbackIPv4,
        proxy.localPort,
        timeout: const Duration(seconds: 5),
      );
      var ok = false;
      try {
        ok = await established.future.timeout(const Duration(seconds: 10));
      } catch (_) {
        ok = false;
      }
      if (!ok) throw Exception('外层 TLS/伪 SMTP 握手失败');
      _tunnel = proxy;
      log(
        LogLevel.info,
        type.label,
        '外层 TLS SMTP 隧道已建立（$host:$port），启动 OpenVPN',
      );
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.connecting,
          message: '外层隧道已建立，正在启动 OpenVPN…',
        ),
      );
      final vpn =
          innerFactory?.call() ??
          OpenVPNBackend(
            log,
            host: host,
            connectHost: InternetAddress.loopbackIPv4.address,
            connectPort: proxy.localPort,
            username: username,
            password: password,
            bypassPackages: mergeBypassPackages(bypassPackages),
          );
      _vpn = vpn;
      _vpnSub = vpn.changes.listen(
        (s) => emit(s.copyWith(protocol: type.label)),
      );
      await vpn.connect();
      if (vpn.snapshot.status == ConnectionStatus.error ||
          vpn.snapshot.status == ConnectionStatus.unverified) {
        await _vpnSub?.cancel();
        _vpnSub = null;
        _vpn = null;
        await vpn.dispose();
        await proxy.close();
        _tunnel = null;
      }
    } catch (e) {
      await proxy.close();
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.error,
          message: 'TLS SMTP 隧道建立失败：$e',
        ),
      );
      log(LogLevel.error, type.label, 'TLS SMTP 隧道建立失败：$e');
    } finally {
      try {
        probe?.destroy();
      } catch (_) {}
    }
  }

  @override
  Future<void> disconnect() async {
    await _vpnSub?.cancel();
    _vpnSub = null;
    final vpn = _vpn;
    _vpn = null;
    try {
      await vpn?.dispose();
    } catch (_) {}
    await _tunnel?.close();
    _tunnel = null;
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }
}

class SshSocksTunBackend extends BaseBackend {
  SshSocksTunBackend(
    LogSink log, {
    this.host,
    this.port = 2222,
    this.username,
    this.password,
    this.vpnPassword,
    this.targetPort = 1194,
    this.bypassPackages = const <String>[],
    this.innerFactory,
  }) : super(ProtocolType.ssh, log);

  final String? host;
  final int port;
  final String? username;
  final String? password;
  final String? vpnPassword;
  final int targetPort;
  final List<String> bypassPackages;
  final InnerVpnFactory? innerFactory;
  SshTunnelProxy? _tunnel;
  TunnelBackend? _vpn;
  StreamSubscription<ConnectionSnapshot>? _vpnSub;

  @override
  String get unimplementedReason => '未配置 SSH 服务器';

  @override
  Future<void> connect() async {
    if (host == null || host!.isEmpty) {
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '未配置服务器地址，SSH 隧道未建立，未验证',
        ),
      );
      return;
    }
    if (username == null || username!.isEmpty) {
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '缺少 SSH 用户名（请在设置中填写账号），SSH 隧道未建立，未验证',
        ),
      );
      return;
    }
    log(LogLevel.info, type.label, 'SSH 登录 → $host:$port as $username');
    emit(
      snapshot.copyWith(
        status: ConnectionStatus.connecting,
        message: 'SSH 登录中…',
        protocol: type.label,
      ),
    );
    final proxy = SshTunnelProxy(
      host: host!,
      port: port,
      username: username!,
      password: password ?? '',
      targetPort: targetPort,
      onState: (s) => log(LogLevel.debug, type.label, s),
    );
    try {
      final lp = await proxy.start();
      _tunnel = proxy;
      log(
        LogLevel.info,
        type.label,
        'SSH 隧道已建立（本地 $lp → $host:$port），启动 OpenVPN',
      );
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.connecting,
          message: 'SSH 已登录，正在启动 OpenVPN…',
        ),
      );
      final vpn =
          innerFactory?.call() ??
          OpenVPNBackend(
            log,
            host: host,
            connectHost: InternetAddress.loopbackIPv4.address,
            connectPort: lp,
            username: username,
            password: vpnPassword,
            bypassPackages: mergeBypassPackages(bypassPackages),
          );
      _vpn = vpn;
      _vpnSub = vpn.changes.listen(
        (s) => emit(s.copyWith(protocol: type.label)),
      );
      await vpn.connect();
      if (vpn.snapshot.status == ConnectionStatus.error ||
          vpn.snapshot.status == ConnectionStatus.unverified) {
        await _vpnSub?.cancel();
        _vpnSub = null;
        _vpn = null;
        await vpn.dispose();
        await proxy.close();
        _tunnel = null;
      }
    } catch (e) {
      await proxy.close();
      emit(
        snapshot.copyWith(
          status: ConnectionStatus.error,
          message: 'SSH 隧道建立失败：$e',
        ),
      );
      log(LogLevel.error, type.label, 'SSH 隧道建立失败：$e');
    }
  }

  @override
  Future<void> disconnect() async {
    await _vpnSub?.cancel();
    _vpnSub = null;
    final vpn = _vpn;
    _vpn = null;
    try {
      await vpn?.dispose();
    } catch (_) {}
    await _tunnel?.close();
    _tunnel = null;
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }
}

/// Always keeps [OpenVPNBackend.appPackageId] first in the bypass list so
/// outer TLS/SSH sockets never loop back into the VPN tunnel.
List<String> mergeBypassPackages(Iterable<String> extra) {
  final out = <String>[OpenVPNBackend.appPackageId];
  final seen = <String>{OpenVPNBackend.appPackageId};
  for (final raw in extra) {
    final pkg = raw.trim();
    if (pkg.isEmpty || !seen.add(pkg)) continue;
    out.add(pkg);
  }
  return out;
}

TunnelBackend createBackend(
  ProtocolType type,
  LogSink log, {
  String? host,
  String? username,
  String? password,
  String? vpnPassword,
  WireGuardConfig? wireGuard,
  OpenVpnConfig? openVpn,
  Ikev2Profile? ikev2,
  String? tlsHost,
  String? tlsSni,
  int? sshPort,
  int? sshTargetPort,
  List<String> bypassPackages = const <String>[],
}) {
  final effectiveTlsHost = (tlsHost != null && tlsHost.trim().isNotEmpty)
      ? tlsHost.trim()
      : host;
  switch (type) {
    case ProtocolType.wireguard:
      return WireGuardBackend(log, config: wireGuard);
    case ProtocolType.openvpn:
      return OpenVPNBackend(
        log,
        config: openVpn,
        host: host,
        username: username,
        password: (vpnPassword != null && vpnPassword.isNotEmpty)
            ? vpnPassword
            : (openVpn?.raw != null ? password : null),
        bypassPackages: mergeBypassPackages(bypassPackages),
      );
    case ProtocolType.ikev2:
      return Ikev2Backend(
        log,
        profile: ikev2,
        username: username,
        password: (vpnPassword != null && vpnPassword.isNotEmpty)
            ? vpnPassword
            : password,
      );
    case ProtocolType.tlsHttps:
      return TlsHttpsBackend(
        log,
        host: effectiveTlsHost,
        username: username,
        password: vpnPassword,
        sniHost: tlsSni,
        bypassPackages: bypassPackages,
      );
    case ProtocolType.tlsSmtp:
      return TlsSmtpBackend(
        log,
        host: effectiveTlsHost,
        username: username,
        password: vpnPassword,
        sniHost: tlsSni,
        bypassPackages: bypassPackages,
      );
    case ProtocolType.ssh:
      return SshSocksTunBackend(
        log,
        host: host,
        port: sshPort ?? 2222,
        username: username,
        password: password,
        vpnPassword: vpnPassword,
        targetPort: sshTargetPort ?? 1194,
        bypassPackages: bypassPackages,
      );
  }
}
