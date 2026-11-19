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

/// Concrete backends. WireGuard / OpenVPN / IKEv2 need native kernels and TUN,
/// so they honestly report 未验证. TLS HTTPS / TLS SMTP / SSH actually establish
/// their OUTER transport with real network code and report "transport established,
/// data plane not wired" — never faking a full VPN connection.

class WireGuardBackend extends BaseBackend {
  WireGuardBackend(LogSink log, {this.config, WireGuardNative? native})
      : _native = native ?? WireGuardNative(),
        super(ProtocolType.wireguard, log);

  final WireGuardConfig? config;
  final WireGuardNative _native;

  @override
  String get unimplementedReason => '未导入 WireGuard 配置（.conf），未验证。';

  @override
  Future<void> connect() async {
    final cfg = config;
    if (cfg == null) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified, message: '未导入 WireGuard 配置（.conf），未验证'));
      return;
    }
    log(LogLevel.info, type.label, '启动 WireGuard 内核（${cfg.primaryEndpoint}）');
    emit(snapshot.copyWith(
        status: ConnectionStatus.connecting, message: '正在启动 WireGuard 内核…', protocol: type.label));
    final supported = await _native.isSupported();
    if (!supported) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '原生 WireGuard 内核未接入（isSupported=false），未验证'));
      return;
    }
    final r = await _native.up(name: 'f1ow0', uapi: WireGuardCodec.toUapi(cfg));
    if (r == 'ok') {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: 'WireGuard 内核已 up（$r），但 TUN 数据面未验证'));
    } else {
      emit(snapshot.copyWith(status: ConnectionStatus.error, message: 'WireGuard 启动失败：$r'));
      log(LogLevel.error, type.label, 'WireGuard up 失败：$r');
    }
  }

  @override
  Future<void> disconnect() async {
    await _native.down();
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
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
  }) : super(ProtocolType.openvpn, log);

  static const String certAsset = 'assets/ovpn/fort_funston_cert.pem';
  static const String keyAsset = 'assets/ovpn/fort_funston_key.pem';
  static const String caAsset = 'assets/ovpn/fort_funston_ca.pem';

  final OpenVpnConfig? config;
  final String? host;
  final String? username;
  final String? password;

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
    _stageSub = engine.stageStream.listen((stage) => _onStage(stage, stage.name));
    _statusSub = engine.statusStream.listen(_onStatus);
    _logSub = engine.logStream.listen(_onLog);

    log(LogLevel.info, type.label, '连接 $remoteHost:1194/tcp（证书 + 账号认证）');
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

  Future<String> _buildProfile(String remoteHost, String user, String pass) async {
    final raw = config?.raw;
    if (raw != null && raw.trim().isNotEmpty) return raw;
    final ca = await rootBundle.loadString(caAsset);
    final cert = await rootBundle.loadString(certAsset);
    final key = await rootBundle.loadString(keyAsset);
    return OvpnBuilder.build(
      remoteHost: remoteHost,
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
        _emitStatus(ConnectionStatus.connected, '已连接 · ${_effectiveHost() ?? ''}');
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
    emit(snapshot.copyWith(
      duration: duration.isNegative ? Duration.zero : duration,
      uploadBytesPerSec: status.speedOut ?? 0,
      downloadBytesPerSec: status.speedIn ?? 0,
      totalUploadBytes: totalOut,
      totalDownloadBytes: totalIn,
    ));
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
    emit(snapshot.copyWith(
      status: status,
      message: message,
      protocol: type.label,
      uploadBytesPerSec:
          status == ConnectionStatus.connected ? snapshot.uploadBytesPerSec : 0,
      downloadBytesPerSec:
          status == ConnectionStatus.connected ? snapshot.downloadBytesPerSec : 0,
      duration:
          status == ConnectionStatus.connected ? snapshot.duration : Duration.zero,
    ));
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

class Ikev2Backend extends BaseBackend {
  Ikev2Backend(LogSink log,
      {this.profile, this.username, this.password, Ikev2Native? native})
      : _native = native ?? Ikev2Native(),
        super(ProtocolType.ikev2, log);

  final Ikev2Profile? profile;
  final String? username;
  final String? password;
  final Ikev2Native _native;

  @override
  String get unimplementedReason => profile == null
      ? '未获取 IKEv2 配置（ss.php），未验证。'
      : '系统 Ikev2VpnProfile 未接入，未验证。';

  @override
  Future<void> connect() async {
    final p = profile;
    if (p == null) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified, message: '未获取 IKEv2 配置（ss.php），未验证'));
      return;
    }
    emit(snapshot.copyWith(
        status: ConnectionStatus.connecting, message: '准备 IKEv2 系统 Profile…', protocol: type.label));
    final supported = await _native.isSupported();
    if (!supported) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '系统 Ikev2VpnProfile 未接入（isSupported=false / API<30），未验证'));
      return;
    }
    final r = await _native.start(
        p.toSystemProfileMap(username: username ?? '', password: password ?? ''));
    if (r == 'ok') {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: 'IKEv2 系统 Profile 已启动（$r），TUN 数据面未验证'));
    } else {
      emit(snapshot.copyWith(status: ConnectionStatus.error, message: 'IKEv2 启动失败：$r'));
      log(LogLevel.error, type.label, 'IKEv2 启动失败：$r');
    }
  }

  @override
  Future<void> disconnect() async {
    await _native.stop();
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }
}

class TlsHttpsBackend extends BaseBackend implements TunnelStats {
  TlsHttpsBackend(LogSink log, {this.host, this.port = 443, this.trustAll = true})
      : super(ProtocolType.tlsHttps, log);

  final String? host;
  final int port;
  final bool trustAll;
  TlsTunnelProxy? _tunnel;

  @override
  int get uploadBytes => _tunnel?.uploadBytes ?? 0;

  @override
  int get downloadBytes => _tunnel?.downloadBytes ?? 0;

  @override
  String get unimplementedReason => '未配置 TLS 隧道服务器';

  @override
  Future<void> connect() => _connectTls(ProtocolType.tlsHttps, TlsTunnelMode.httpConnect, 'TLS HTTPS');

  Future<void> _connectTls(ProtocolType type, TlsTunnelMode mode, String label) async {
    if (host == null || host!.isEmpty) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '未配置服务器地址，外层 $label 隧道未建立，未验证'));
      return;
    }
    log(LogLevel.info, label, '建立外层 $label 隧道 → $host:$port');
    emit(snapshot.copyWith(
        status: ConnectionStatus.connecting, message: '正在建立外层 $label 隧道…', protocol: label));
    final established = Completer<bool>();
    final proxy = TlsTunnelProxy(
      host: host!,
      port: port,
      mode: mode,
      trustAll: trustAll,
      onState: (s) {
        if (s == 'TLS_TUNNEL_ESTABLISHED' && !established.isCompleted) established.complete(true);
      },
    );
    Socket? probe;
    try {
      await proxy.start();
      probe = await Socket.connect(InternetAddress.loopbackIPv4, proxy.localPort,
          timeout: const Duration(seconds: 5));
      var ok = false;
      try {
        ok = await established.future.timeout(const Duration(seconds: 10));
      } catch (_) {
        ok = false;
      }
      if (!ok) throw Exception('外层 TLS 握手失败');
      _tunnel = proxy;
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '外层 $label 隧道已建立（$host:$port），但 OpenVPN/TUN 数据面未接入，未验证'));
      log(LogLevel.warning, label, '外层 $label 隧道已建立；数据面未接入，未验证');
    } catch (e) {
      await proxy.close();
      emit(snapshot.copyWith(status: ConnectionStatus.error, message: '$label 隧道建立失败：$e'));
      log(LogLevel.error, label, '$label 隧道建立失败：$e');
    } finally {
      try {
        probe?.destroy();
      } catch (_) {}
    }
  }

  @override
  Future<void> disconnect() async {
    await _tunnel?.close();
    _tunnel = null;
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }
}

class TlsSmtpBackend extends BaseBackend implements TunnelStats {
  TlsSmtpBackend(LogSink log, {this.host, this.port = 465, this.trustAll = true})
      : super(ProtocolType.tlsSmtp, log);

  final String? host;
  final int port;
  final bool trustAll;
  TlsTunnelProxy? _tunnel;

  @override
  int get uploadBytes => _tunnel?.uploadBytes ?? 0;

  @override
  int get downloadBytes => _tunnel?.downloadBytes ?? 0;

  @override
  String get unimplementedReason => '未配置 TLS 隧道服务器';

  @override
  Future<void> connect() async {
    if (host == null || host!.isEmpty) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '未配置服务器地址，外层 TLS SMTP 隧道未建立，未验证'));
      return;
    }
    log(LogLevel.info, type.label, '建立外层 TLS SMTP 隧道 → $host:$port');
    emit(snapshot.copyWith(
        status: ConnectionStatus.connecting, message: '正在建立外层 TLS SMTP 隧道…', protocol: type.label));
    final established = Completer<bool>();
    final proxy = TlsTunnelProxy(
      host: host!,
      port: port,
      mode: TlsTunnelMode.smtp,
      trustAll: trustAll,
      onState: (s) {
        if (s == 'TLS_TUNNEL_ESTABLISHED' && !established.isCompleted) established.complete(true);
      },
    );
    Socket? probe;
    try {
      await proxy.start();
      probe = await Socket.connect(InternetAddress.loopbackIPv4, proxy.localPort,
          timeout: const Duration(seconds: 5));
      var ok = false;
      try {
        ok = await established.future.timeout(const Duration(seconds: 10));
      } catch (_) {
        ok = false;
      }
      if (!ok) throw Exception('外层 TLS/伪 SMTP 握手失败');
      _tunnel = proxy;
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '外层 TLS SMTP 隧道已建立（$host:$port），但 OpenVPN/TUN 数据面未接入，未验证'));
      log(LogLevel.warning, type.label, '外层 TLS SMTP 隧道已建立；数据面未接入，未验证');
    } catch (e) {
      await proxy.close();
      emit(snapshot.copyWith(status: ConnectionStatus.error, message: 'TLS SMTP 隧道建立失败：$e'));
      log(LogLevel.error, type.label, 'TLS SMTP 隧道建立失败：$e');
    } finally {
      try {
        probe?.destroy();
      } catch (_) {}
    }
  }

  @override
  Future<void> disconnect() async {
    await _tunnel?.close();
    _tunnel = null;
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }
}

class SshSocksTunBackend extends BaseBackend {
  SshSocksTunBackend(LogSink log,
      {this.host, this.port = 2222, this.username, this.password, this.targetPort = 1194})
      : super(ProtocolType.ssh, log);

  final String? host;
  final int port;
  final String? username;
  final String? password;
  final int targetPort;
  SshTunnelProxy? _tunnel;

  @override
  String get unimplementedReason => '未配置 SSH 服务器';

  @override
  Future<void> connect() async {
    if (host == null || host!.isEmpty) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified, message: '未配置服务器地址，SSH 隧道未建立，未验证'));
      return;
    }
    if (username == null || username!.isEmpty) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: '缺少 SSH 用户名（请在设置中填写账号），SSH 隧道未建立，未验证'));
      return;
    }
    log(LogLevel.info, type.label, 'SSH 登录 → $host:$port as $username');
    emit(snapshot.copyWith(
        status: ConnectionStatus.connecting, message: 'SSH 登录中…', protocol: type.label));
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
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: 'SSH 隧道已建立（本地 127.0.0.1:$lp → $host:$port），但 TUN/OpenVPN 数据面未接入，未验证'));
      log(LogLevel.warning, type.label, 'SSH 隧道已建立；数据面未接入，未验证');
    } catch (e) {
      await proxy.close();
      emit(snapshot.copyWith(status: ConnectionStatus.error, message: 'SSH 隧道建立失败：$e'));
      log(LogLevel.error, type.label, 'SSH 隧道建立失败：$e');
    }
  }

  @override
  Future<void> disconnect() async {
    await _tunnel?.close();
    _tunnel = null;
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }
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
  int? sshPort,
  int? sshTargetPort,
}) {
  final effectiveTlsHost = (tlsHost != null && tlsHost.trim().isNotEmpty) ? tlsHost.trim() : host;
  switch (type) {
    case ProtocolType.wireguard:
      return WireGuardBackend(log, config: wireGuard);
    case ProtocolType.openvpn:
      return OpenVPNBackend(log,
          config: openVpn,
          host: host,
          username: username,
          password: (vpnPassword != null && vpnPassword.isNotEmpty)
              ? vpnPassword
              : (openVpn?.raw != null ? password : null));
    case ProtocolType.ikev2:
      return Ikev2Backend(log, profile: ikev2, username: username, password: password);
    case ProtocolType.tlsHttps:
      return TlsHttpsBackend(log, host: effectiveTlsHost);
    case ProtocolType.tlsSmtp:
      return TlsSmtpBackend(log, host: effectiveTlsHost);
    case ProtocolType.ssh:
      return SshSocksTunBackend(log,
          host: host,
          port: sshPort ?? 2222,
          username: username,
          password: password,
          targetPort: sshTargetPort ?? 1194);
  }
}
