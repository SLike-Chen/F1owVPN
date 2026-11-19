import 'dart:async';
import 'dart:io';

import '../models/connection_state.dart';
import '../models/ikev2_profile.dart';
import '../models/log_entry.dart';
import '../models/protocol_type.dart';
import '../models/tunnel_config.dart';
import '../services/ikev2_native.dart';
import '../services/openvpn_native.dart';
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
    final r = await _native.up(name: 'flowvpn0', uapi: WireGuardCodec.toUapi(cfg));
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

class OpenVPNBackend extends BaseBackend {
  OpenVPNBackend(LogSink log, {this.config, OpenVpnNative? native})
      : _native = native ?? OpenVpnNative(),
        super(ProtocolType.openvpn, log);

  final OpenVpnConfig? config;
  final OpenVpnNative _native;

  @override
  String get unimplementedReason => config == null
      ? '未导入 OpenVPN 配置（.ovpn），未验证。'
      : 'OpenVPN 原生内核（openvpn_flutter / ics-openvpn）未接入，未验证。';

  @override
  Future<void> connect() async {
    final c = config;
    if (c == null) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified, message: '未导入 OpenVPN 配置（.ovpn），未验证'));
      return;
    }
    emit(snapshot.copyWith(
        status: ConnectionStatus.connecting, message: '准备 OpenVPN 配置…', protocol: type.label));
    final supported = await _native.isSupported();
    if (!supported) {
      emit(snapshot.copyWith(
          status: ConnectionStatus.unverified,
          message: 'OpenVPN 配置已解析（remote ${c.primaryRemote}），原生内核未接入（isSupported=false），未验证'));
      return;
    }
    emit(snapshot.copyWith(
        status: ConnectionStatus.unverified,
        message: 'OpenVPN 配置已解析（remote ${c.primaryRemote}），原生内核已就绪（证书/数据面待接入），未验证'));
    log(LogLevel.warning, type.label, 'OpenVPN 原生内核就绪（占位）；证书/数据面待接入，未验证');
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
      return OpenVPNBackend(log, config: openVpn);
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
