import 'dart:convert';
import 'dart:io';

import 'package:f1ow/services/ssh_tunnel.dart';
import 'package:flutter_test/flutter_test.dart';

/// Manual diagnostic for the outer transports used by TLS HTTPS / TLS SMTP /
/// SSH. Set FLOW_USER / FLOW_PASS (and optionally FLOW_HOST) to run.
void main() {
  final host = Platform.environment['FLOW_HOST'] ?? 'dc1.jp.01transport.com';
  final user = Platform.environment['FLOW_USER']?.trim();
  final pass = Platform.environment['FLOW_PASS'];

  test('TLS 443 HTTP CONNECT returns 200', () async {
    if (user == null || user.isEmpty) return;
    final socket = await SecureSocket.connect(
      host,
      443,
      timeout: const Duration(seconds: 12),
      onBadCertificate: (_) => true,
    );
    socket.write(
      'CONNECT 127.0.0.1:1194 HTTP/1.1\r\n'
      'Host: 127.0.0.1:1194\r\n'
      'Proxy-Connection: keep-alive\r\n\r\n',
    );
    await socket.flush();
    final first = await socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .first
        .timeout(const Duration(seconds: 12));
    // ignore: avoid_print
    print('HTTPS-CONNECT: ${first.split('\r\n').first}');
    socket.destroy();
    expect(first, contains('200'));
  });

  test('TLS 465 SMTP greeting returns 220', () async {
    if (user == null || user.isEmpty) return;
    final socket = await SecureSocket.connect(
      host,
      465,
      timeout: const Duration(seconds: 12),
      onBadCertificate: (_) => true,
    );
    final buf = await socket.first.timeout(const Duration(seconds: 12));
    final greeting = utf8.decode(buf, allowMalformed: true);
    // ignore: avoid_print
    print('SMTP-465: ${greeting.split('\r\n').first}');
    socket.destroy();
    expect(greeting, startsWith('220'));
  });

  test('SSH 2222 password auth', () async {
    if (user == null || user.isEmpty || pass == null) return;
    final proxy = SshTunnelProxy(
      host: host,
      port: 2222,
      username: user,
      password: pass,
    );
    try {
      final port = await proxy.start();
      // ignore: avoid_print
      print('SSH-2222: authenticated, local port $port');
      expect(port, greaterThan(0));
    } finally {
      await proxy.close();
    }
  }, timeout: const Timeout(Duration(seconds: 60)));
}
