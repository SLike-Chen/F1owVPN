import 'dart:io';

/// Real TCP latency probe, mirroring the official ServerLatencyProbe:
/// try a TCP connect to host:port with a short timeout and measure elapsed ms.
/// Returns null when unreachable (UI must then show `--`, never invent a value).
Future<int?> probeTcpLatency(
  String host, {
  int port = 443,
  Duration timeout = const Duration(milliseconds: 1800),
}) async {
  if (host.trim().isEmpty) return null;
  final sw = Stopwatch()..start();
  Socket? socket;
  try {
    socket = await Socket.connect(host, port, timeout: timeout);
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
