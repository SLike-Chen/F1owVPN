import 'dart:async';
import 'dart:io';

import '../models/connection_state.dart';
import '../models/log_entry.dart';
import '../models/protocol_type.dart';

typedef LogSink = void Function(LogLevel level, String source, String message);

/// Optional capability: a backend that can report real tunneled byte counts so
/// the UI can show genuine upload/download speeds (never fabricated numbers).
abstract class TunnelStats {
  int get uploadBytes;
  int get downloadBytes;
}

/// Unified lifecycle every protocol backend must implement.
///
/// Mirrors the design required by the project brief:
/// connect / disconnect / status / getStatistics / testLatency / dispose.
abstract class TunnelBackend {
  ProtocolType get type;
  ConnectionSnapshot get snapshot;
  Stream<ConnectionSnapshot> get changes;

  Future<void> connect();
  Future<void> disconnect();
  Future<int?> testLatency(String host, {int port = 443});
  Future<void> dispose();
}

/// Shared plumbing: a broadcast snapshot stream + an honest "unverified" path.
///
/// No backend fakes a connected state. Until the real native tunnel for a
/// protocol is wired and verified on a device, connect() ends in
/// [ConnectionStatus.unverified] with an explicit message, exactly as the
/// project brief requires ("保留入口，标记未验证，禁止伪造连接成功").
abstract class BaseBackend implements TunnelBackend {
  BaseBackend(this.type, this.log);

  @override
  final ProtocolType type;
  final LogSink log;

  final _controller = StreamController<ConnectionSnapshot>.broadcast();
  ConnectionSnapshot _snapshot = ConnectionSnapshot.idle;

  @override
  ConnectionSnapshot get snapshot => _snapshot;

  @override
  Stream<ConnectionSnapshot> get changes => _controller.stream;

  void _emit(ConnectionSnapshot s) {
    _snapshot = s;
    if (!_controller.isClosed) _controller.add(s);
  }

  /// Protected: let a concrete backend publish its own state.
  void emit(ConnectionSnapshot s) => _emit(s);

  /// Why this build cannot yet establish a real tunnel for [type].
  String get unimplementedReason;

  @override
  Future<void> connect() async {
    log(LogLevel.info, type.label, '请求连接 (${type.label})');
    _emit(_snapshot.copyWith(
      status: ConnectionStatus.connecting,
      message: '正在建立 ${type.label} 隧道…',
      protocol: type.label,
    ));
    await Future<void>.delayed(const Duration(milliseconds: 350));
    _emit(_snapshot.copyWith(
      status: ConnectionStatus.unverified,
      message: unimplementedReason,
    ));
    log(LogLevel.warning, type.label, unimplementedReason);
  }

  @override
  Future<void> disconnect() async {
    log(LogLevel.info, type.label, '断开 ${type.label}');
    _emit(_snapshot.copyWith(status: ConnectionStatus.disconnecting));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    _emit(ConnectionSnapshot.idle.copyWith(protocol: type.label));
  }

  @override
  Future<int?> testLatency(String host, {int port = 443}) async {
    if (host.trim().isEmpty) return null;
    final sw = Stopwatch()..start();
    Socket? socket;
    try {
      socket = await Socket.connect(host, port,
          timeout: const Duration(milliseconds: 1800));
      sw.stop();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    } finally {
      try {
        socket?.destroy();
      } catch (_) {}
    }
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
