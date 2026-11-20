import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Outer-transport tunnels mirroring the official FlowVPN implementation
/// (docs/protocol-notes.md §7/§8). A local OpenVPN client connects to
/// `remote 127.0.0.1:<localPort> tcp-client` and its bytes are carried over an
/// outer TLS connection (HTTP CONNECT for "TLS HTTPS", fake SMTP for "TLS SMTP").
///
/// Verified locally by test/tls_tunnel_test.dart against a real TLS loopback
/// server (HTTP CONNECT and SMTP handshakes + byte forwarding).
enum TlsTunnelMode { httpConnect, smtp }

class TlsTunnelProxy {
  TlsTunnelProxy({
    required this.host,
    required this.port,
    required this.mode,
    this.sniHost,
    this.trustAll = true,
    this.connectTimeout = const Duration(seconds: 15),
    this.onState,
  });

  final String host;
  final int port;
  final TlsTunnelMode mode;

  /// Requested SNI. dart:io derives SNI from the connect host; a differing SNI
  /// is applied by upgrading a plain TCP socket with [SecureSocket.secure],
  /// which is what the official client does (`tlsTunnelSni`).
  final String? sniHost;
  final bool trustAll;
  final Duration connectTimeout;
  final void Function(String state)? onState;

  ServerSocket? _listener;
  bool _running = false;
  final Set<Socket> _active = <Socket>{};
  int _upBytes = 0;
  int _downBytes = 0;

  /// Total tunneled payload bytes since start (for honest speed stats).
  int get uploadBytes => _upBytes;
  int get downloadBytes => _downBytes;

  int get localPort => _listener?.port ?? 0;

  Future<int> start() async {
    if (_running) return localPort;
    final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _listener = listener;
    _running = true;
    listener.listen(_accept);
    return listener.port;
  }

  Future<void> _accept(Socket client) async {
    _active.add(client);
    Socket? raw;
    SecureSocket? ssl;
    try {
      onState?.call('TLS_TUNNEL_CONNECTING');
      raw = await Socket.connect(host, port, timeout: connectTimeout);
      ssl = await SecureSocket.secure(
        raw,
        host: (sniHost == null || sniHost!.trim().isEmpty) ? host : sniHost!.trim(),
        onBadCertificate: trustAll ? (_) => true : null,
      );
      raw = null;
      _active.add(ssl);
      await _TlsTunnelSession(client, ssl, mode, onState, (n) => _upBytes += n, (n) => _downBytes += n).run();
    } catch (e) {
      onState?.call('TLS_TUNNEL_ERROR');
    } finally {
      try {
        ssl?.destroy();
      } catch (_) {}
      try {
        raw?.destroy();
      } catch (_) {}
      try {
        client.destroy();
      } catch (_) {}
      if (ssl != null) _active.remove(ssl);
      _active.remove(client);
    }
  }

  Future<void> close() async {
    _running = false;
    for (final s in _active.toList()) {
      try {
        s.destroy();
      } catch (_) {}
    }
    _active.clear();
    await _listener?.close();
    _listener = null;
  }
}

/// Drives one local<->TLS connection: performs the mode-specific handshake using
/// a single subscription to the TLS socket, then forwards bytes both ways.
class _TlsTunnelSession {
  _TlsTunnelSession(this.client, this.ssl, this.mode, this.onState, this.onUp, this.onDown);

  final void Function(int)? onUp;
  final void Function(int)? onDown;

  final Socket client;
  final Socket ssl;
  final TlsTunnelMode mode;
  final void Function(String state)? onState;

  final List<int> _inbound = <int>[];
  final List<int> _clientBuffer = <int>[];
  bool _established = false;
  bool _closed = false;
  int _stage = 0; // handshake state

  Future<void> run() {
    final done = Completer<void>();

    ssl.listen((chunk) {
      if (_established) {
        _toClient(chunk);
      } else {
        _inbound.addAll(chunk);
        _processHandshake();
      }
    }, onDone: () => _finish(done), onError: (_) => _finish(done));

    if (mode == TlsTunnelMode.httpConnect) {
      onState?.call('TLS_TUNNEL_HTTP_CONNECT');
      _safeAdd(
        ssl,
        ascii.encode(
          'CONNECT 127.0.0.1:1194 HTTP/1.1\r\nHost: 127.0.0.1:1194\r\nProxy-Connection: keep-alive\r\n\r\n',
        ),
      );
    }

    client.listen((chunk) {
      if (_established) {
        _toSsl(chunk);
      } else {
        _clientBuffer.addAll(chunk);
      }
    }, onDone: () => _finish(done), onError: (_) => _finish(done));

    return done.future.timeout(const Duration(minutes: 30), onTimeout: () {});
  }

  void _finish(Completer<void> done) {
    if (_closed) return;
    _closed = true;
    try {
      ssl.destroy();
    } catch (_) {}
    try {
      client.destroy();
    } catch (_) {}
    if (!done.isCompleted) done.complete();
  }

  void _safeAdd(Socket s, List<int> data) {
    try {
      s.add(data);
    } catch (_) {}
  }

  void _establish() {
    _established = true;
    onState?.call('TLS_TUNNEL_ESTABLISHED');
    if (_clientBuffer.isNotEmpty) {
      _toSsl(_clientBuffer);
      _clientBuffer.clear();
    }
    // any leftover handshake bytes already belong to the tunnel payload
    if (_inbound.isNotEmpty) {
      _toClient(_inbound);
      _inbound.clear();
    }
  }

  void _toClient(List<int> data) {
    if (data.isEmpty) return;
    _safeAdd(client, data);
    onDown?.call(data.length);
  }

  void _toSsl(List<int> data) {
    if (data.isEmpty) return;
    _safeAdd(ssl, data);
    onUp?.call(data.length);
  }

  void _processHandshake() {
    if (mode == TlsTunnelMode.httpConnect) {
      _processHttp();
    } else {
      _processSmtp();
    }
  }

  void _processHttp() {
    final text = latin1.decode(_inbound, allowInvalid: true);
    final idx = text.indexOf('\r\n\r\n');
    if (idx < 0) {
      if (_inbound.length > 65536) _abort();
      return;
    }
    final firstLine = text.substring(0, text.indexOf('\r\n'));
    if (!firstLine.startsWith('HTTP/1.1 200') && !firstLine.startsWith('HTTP/1.0 200')) {
      _abort();
      return;
    }
    final extra = _inbound.sublist(idx + 4);
    _inbound
      ..clear()
      ..addAll(extra);
    onState?.call('TLS_TUNNEL_ESTABLISHED');
    _established = true;
    if (_clientBuffer.isNotEmpty) {
      _toSsl(_clientBuffer);
      _clientBuffer.clear();
    }
    if (_inbound.isNotEmpty) {
      _toClient(_inbound);
      _inbound.clear();
    }
  }

  void _processSmtp() {
    while (true) {
      final text = latin1.decode(_inbound, allowInvalid: true);
      final nl = text.indexOf('\r\n');
      if (nl < 0) {
        if (_inbound.length > 65536) _abort();
        return;
      }
      final line = text.substring(0, nl);
      _inbound.removeRange(0, nl + 2);
      final code = line.length >= 3 ? int.tryParse(line.substring(0, 3)) : null;
      final cont = line.length > 3 && line[3] == '-';

      switch (_stage) {
        case 0: // greeting 220
          if (code == 220 && !cont) {
            onState?.call('TLS_TUNNEL_SMTP_EHLO');
            _safeAdd(ssl, ascii.encode('EHLO localhost\r\n'));
            _stage = 1;
          } else {
            _abort();
            return;
          }
          break;
        case 1: // EHLO reply 250
          if (code == 250 && !cont) {
            onState?.call('TLS_TUNNEL_SMTP_DATA');
            _safeAdd(ssl, ascii.encode('DATA\r\n'));
            _stage = 2;
          } else if (code == 250 && cont) {
            // multiline, keep reading
          } else {
            _abort();
            return;
          }
          break;
        case 2: // DATA reply 354
          if (code == 354) {
            _establish();
            return;
          } else {
            _abort();
            return;
          }
      }
    }
  }

  void _abort() {
    _closed = true;
    try {
      ssl.destroy();
    } catch (_) {}
    try {
      client.destroy();
    } catch (_) {}
  }
}
