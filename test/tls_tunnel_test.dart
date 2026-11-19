import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/services/tls_tunnel.dart';

SecurityContext _ctx() => SecurityContext()
  ..useCertificateChain('test/fixtures/test_cert.pem')
  ..usePrivateKey('test/fixtures/test_key.pem');

Future<SecureServerSocket> _server(Future<void> Function(SecureSocket) handler) async {
  final server = await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, _ctx());
  server.listen((s) => handler(s));
  return server;
}

// Fake HTTP-CONNECT proxy: read request headers, reply 200, then echo bytes.
Future<void> _httpHandler(SecureSocket s) async {
  final completer = Completer<void>();
  final buf = <int>[];
  var headerDone = false;
  s.listen((chunk) {
    if (!headerDone) {
      buf.addAll(chunk);
      final text = latin1.decode(buf, allowInvalid: true);
      final idx = text.indexOf('\r\n\r\n');
      if (idx >= 0) {
        headerDone = true;
        s.add(ascii.encode('HTTP/1.1 200 OK\r\n\r\n'));
        s.flush();
        final extra = buf.sublist(idx + 4);
        if (extra.isNotEmpty) s.add(extra);
      }
    } else {
      s.add(chunk);
    }
  }, onDone: () {
    if (!completer.isCompleted) completer.complete();
  }, onError: (_) {
    if (!completer.isCompleted) completer.complete();
  });
  await completer.future;
}

// Fake SMTP server: 220 -> EHLO/250 -> DATA/354 -> echo.
Future<void> _smtpHandler(SecureSocket s) async {
  final completer = Completer<void>();
  s.add(ascii.encode('220 test ESMTP\r\n'));
  s.flush();
  final pending = <int>[];
  var stage = 0; // 0 greet sent, 1 ehlo seen, 2 data seen -> echo
  s.listen((chunk) {
    if (stage >= 2) {
      s.add(chunk);
      return;
    }
    pending.addAll(chunk);
    while (true) {
      final text = latin1.decode(pending, allowInvalid: true);
      final idx = text.indexOf('\r\n');
      if (idx < 0) break;
      final line = text.substring(0, idx);
      pending.removeRange(0, idx + 2);
      if (stage == 0 && line.startsWith('EHLO')) {
        s.add(ascii.encode('250 OK\r\n'));
        stage = 1;
      } else if (stage == 1 && line == 'DATA') {
        s.add(ascii.encode('354 End data\r\n'));
        stage = 2;
        if (pending.isNotEmpty) {
          s.add(pending);
          pending.clear();
        }
        break;
      }
    }
  }, onDone: () {
    if (!completer.isCompleted) completer.complete();
  }, onError: (_) {
    if (!completer.isCompleted) completer.complete();
  });
  await completer.future;
}

Future<void> _runEcho(TlsTunnelMode mode, Future<void> Function(SecureSocket) handler) async {
  final server = await _server(handler);
  final proxy = TlsTunnelProxy(
    host: '127.0.0.1',
    port: server.port,
    mode: mode,
    trustAll: true,
  );
  final localPort = await proxy.start();
  final client = await Socket.connect('127.0.0.1', localPort);
  final received = <int>[];
  final done = Completer<void>();
  client.listen((d) {
    received.addAll(d);
    if (utf8.decode(received, allowMalformed: true).contains('PING_VPN_PAYLOAD') &&
        !done.isCompleted) {
      done.complete();
    }
  }, onError: (_) {}, onDone: () {
    if (!done.isCompleted) done.complete();
  });

  await Future<void>.delayed(const Duration(milliseconds: 400));
  client.add(utf8.encode('PING_VPN_PAYLOAD'));
  await client.flush();
  await done.future.timeout(const Duration(seconds: 10));
  expect(utf8.decode(received, allowMalformed: true), contains('PING_VPN_PAYLOAD'));
  // honest byte counters (payload both directions)
  expect(proxy.uploadBytes, greaterThan(0));
  expect(proxy.downloadBytes, greaterThan(0));

  await client.close();
  await proxy.close();
  await server.close();
}

void main() {
  test('TLS HTTPS (HTTP CONNECT) tunnel establishes and forwards bytes', () async {
    await _runEcho(TlsTunnelMode.httpConnect, _httpHandler);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('TLS SMTP tunnel establishes and forwards bytes', () async {
    await _runEcho(TlsTunnelMode.smtp, _smtpHandler);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
