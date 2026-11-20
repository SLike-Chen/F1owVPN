import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:f1ow/backends/protocol_backends.dart';
import 'package:f1ow/backends/tunnel_backend.dart';
import 'package:f1ow/models/connection_state.dart';
import 'package:f1ow/models/protocol_type.dart';

/// Stand-in for the native OpenVPN engine: reports a connected tunnel so the
/// outer-transport wiring (listen -> forward -> status) can be tested anywhere.
class _FakeInner extends BaseBackend {
  _FakeInner(LogSink log) : super(ProtocolType.openvpn, log);

  bool disposed = false;

  @override
  String get unimplementedReason => '';

  @override
  Future<void> connect() async {
    emit(snapshot.copyWith(
      status: ConnectionStatus.connected,
      message: 'inner tunnel up',
      protocol: type.label,
    ));
  }

  @override
  Future<void> disconnect() async {
    emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await super.dispose();
  }
}

SecurityContext _ctx() => SecurityContext()
  ..useCertificateChain('test/fixtures/test_cert.pem')
  ..usePrivateKey('test/fixtures/test_key.pem');

Future<SecureServerSocket> _server(Future<void> Function(SecureSocket) handler) async {
  final server = await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, _ctx());
  server.listen((s) => handler(s));
  return server;
}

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
        s.add(ascii.encode('HTTP/1.1 200 Connection established\r\n\r\n'));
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

Future<void> _smtpHandler(SecureSocket s) async {
  final completer = Completer<void>();
  s.add(ascii.encode('220 test ESMTP\r\n'));
  s.flush();
  final pending = <int>[];
  var stage = 0;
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

void _noop(Object? a, Object? b, Object? c) {}

void main() {
  test('TlsHttpsBackend establishes outer TLS transport and starts the inner tunnel', () async {
    final server = await _server(_httpHandler);
    final inner = <_FakeInner>[];
    final backend = TlsHttpsBackend(
      _noop,
      host: '127.0.0.1',
      port: server.port,
      innerFactory: () {
        final vpn = _FakeInner(_noop);
        inner.add(vpn);
        return vpn;
      },
    );
    await backend.connect();
    expect(backend.snapshot.status, ConnectionStatus.connected);
    expect(inner, hasLength(1));
    expect(backend.snapshot.protocol, 'TLS HTTPS');
    await backend.disconnect();
    expect(inner.single.disposed, isTrue);
    await backend.dispose();
    await server.close();
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('TlsSmtpBackend establishes outer TLS/SMTP transport', () async {
    final server = await _server(_smtpHandler);
    final backend = TlsSmtpBackend(
      _noop,
      host: '127.0.0.1',
      port: server.port,
      innerFactory: () => _FakeInner(_noop),
    );
    await backend.connect();
    expect(backend.snapshot.status, ConnectionStatus.connected);
    await backend.disconnect();
    await backend.dispose();
    await server.close();
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('SshSocksTunBackend without username stays unverified (no network)', () async {
    final backend = SshSocksTunBackend(_noop, host: '1.2.3.4');
    await backend.connect();
    expect(backend.snapshot.status, ConnectionStatus.unverified);
    expect(backend.snapshot.message, contains('SSH 用户名'));
    await backend.dispose();
  });
}
