/// Unified connection lifecycle shared by every protocol backend.
enum ConnectionStatus {
  disconnected,
  connecting,
  connected,
  disconnecting,
  reconnecting,
  error,
  unverified, // entry exists but tunnel not implemented/verified in this build
}

class ConnectionSnapshot {
  final ConnectionStatus status;
  final String message;
  final int uploadBytesPerSec;
  final int downloadBytesPerSec;
  final int totalUploadBytes;
  final int totalDownloadBytes;
  final Duration duration;
  final String? protocol;

  const ConnectionSnapshot({
    this.status = ConnectionStatus.disconnected,
    this.message = '',
    this.uploadBytesPerSec = 0,
    this.downloadBytesPerSec = 0,
    this.totalUploadBytes = 0,
    this.totalDownloadBytes = 0,
    this.duration = Duration.zero,
    this.protocol,
  });

  static const idle = ConnectionSnapshot();

  bool get busy =>
      status == ConnectionStatus.connecting ||
      status == ConnectionStatus.disconnecting ||
      status == ConnectionStatus.reconnecting;

  bool get connected => status == ConnectionStatus.connected;

  String get labelZh => switch (status) {
        ConnectionStatus.disconnected => '未连接',
        ConnectionStatus.connecting => '正在连接',
        ConnectionStatus.connected => '已连接',
        ConnectionStatus.disconnecting => '正在断开',
        ConnectionStatus.reconnecting => '正在重连',
        ConnectionStatus.error => '连接失败',
        ConnectionStatus.unverified => '未验证',
      };

  ConnectionSnapshot copyWith({
    ConnectionStatus? status,
    String? message,
    int? uploadBytesPerSec,
    int? downloadBytesPerSec,
    int? totalUploadBytes,
    int? totalDownloadBytes,
    Duration? duration,
    String? protocol,
  }) =>
      ConnectionSnapshot(
        status: status ?? this.status,
        message: message ?? this.message,
        uploadBytesPerSec: uploadBytesPerSec ?? this.uploadBytesPerSec,
        downloadBytesPerSec: downloadBytesPerSec ?? this.downloadBytesPerSec,
        totalUploadBytes: totalUploadBytes ?? this.totalUploadBytes,
        totalDownloadBytes: totalDownloadBytes ?? this.totalDownloadBytes,
        duration: duration ?? this.duration,
        protocol: protocol ?? this.protocol,
      );
}
