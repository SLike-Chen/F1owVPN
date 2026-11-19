import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';

typedef TunnelStateCallback = void Function(String state);

/// SSH tunnel mirroring the official `de.blinkt.openvpn.core.SshTunnelProxy`:
/// log in with password auth, then for every local connection open a
/// `direct-tcpip` channel to [targetHost]:[targetPort] (default 127.0.0.1:1194,
/// where the OpenVPN server listens) and pump bytes both ways.
///
/// A local OpenVPN client would point `remote 127.0.0.1:<localPort> tcp-client`
/// at the listening port returned by [start].
///
/// NOTE (honesty): dartssh2 does host-key verification only if you supply a
/// verifier; the official app used a Promiscuous verifier. A production build
/// should add TOFU host-key pinning. Full global VPN also needs a TUN layer.
class SshTunnelProxy {
  SshTunnelProxy({
    required this.host,
    required this.port,
    required this.username,
    required this.password,
    this.targetHost = '127.0.0.1',
    this.targetPort = 1194,
    this.onState,
  });

  final String host;
  final int port;
  final String username;
  final String password;
  final String targetHost;
  final int targetPort;
  final TunnelStateCallback? onState;

  SSHClient? _client;
  ServerSocket? _listener;
  bool _running = false;
  final Set<Socket> _active = <Socket>{};

  int get localPort => _listener?.port ?? 0;
  bool get running => _running;

  Future<int> start() async {
    if (_running) return localPort;
    if (host.trim().isEmpty) throw ArgumentError('Invalid SSH endpoint');
    if (username.trim().isEmpty) throw ArgumentError('SSH username is required');
    if (targetPort < 1 || targetPort > 65535) throw ArgumentError('Invalid SSH target port');

    onState?.call('SSH_TUNNEL_CONNECTING');
    final socket = await SSHSocket.connect(host, port, timeout: const Duration(seconds: 15));
    final client = SSHClient(socket, username: username, onPasswordRequest: () => password);
    _client = client;

    onState?.call('SSH_TUNNEL_AUTHENTICATING');
    await client.authenticated.timeout(const Duration(seconds: 15));

    final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _listener = listener;
    _running = true;
    listener.listen(_accept);
    onState?.call('SSH_TUNNEL_ESTABLISHED');
    return listener.port;
  }

  Future<void> _accept(Socket local) async {
    _active.add(local);
    try {
      final client = _client;
      if (client == null) {
        local.destroy();
        return;
      }
      final fwd = await client.forwardLocal(targetHost, targetPort);
      unawaited(fwd.stream.cast<List<int>>().pipe(local).catchError((_) {}));
      unawaited(local.cast<List<int>>().pipe(fwd.sink).catchError((_) {}));
    } catch (_) {
      local.destroy();
      _active.remove(local);
    }
  }

  Future<void> close() async {
    _running = false;
    for (final s in _active) {
      try {
        s.destroy();
      } catch (_) {}
    }
    _active.clear();
    await _listener?.close();
    _listener = null;
    final c = _client;
    _client = null;
    try {
      c?.close();
    } catch (_) {}
  }
}
