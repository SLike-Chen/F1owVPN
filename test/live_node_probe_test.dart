import 'dart:io';

import 'package:f1ow/services/flow_api.dart';
import 'package:flutter_test/flutter_test.dart';

/// Manual diagnostic: set FLOW_USER to the account email and run
/// `flutter test test/live_node_probe_test.dart` to see which nodes accept a
/// TCP connection on the OpenVPN port. Skipped when the variable is absent.
void main() {
  final user = Platform.environment['FLOW_USER']?.trim();
  final port = int.tryParse(Platform.environment['FLOW_PORT'] ?? '') ?? 1194;

  test('probe node reachability on port $port', () async {
    if (user == null || user.isEmpty) return;
    final api = FlowApiClient();
    final nodes = await api.fetchServers(username: user);
    // ignore: avoid_print
    print('NODES ${nodes.length}');

    final results = <String>[];
    for (var i = 0; i < nodes.length; i += 8) {
      final batch = nodes.skip(i).take(8).toList();
      final batchResults = await Future.wait(batch.map((n) async {
        final sw = Stopwatch()..start();
        var ok = false;
        try {
          final socket = await Socket.connect(
            n.host,
            port,
            timeout: const Duration(seconds: 4),
          );
          socket.destroy();
          ok = true;
        } catch (_) {}
        return '${ok ? 'OK ' : '-- '}${sw.elapsedMilliseconds.toString().padLeft(5)}ms\t'
            '${n.name}\t${n.host}';
      }));
      results.addAll(batchResults);
    }
    results.sort();
    for (final line in results) {
      // ignore: avoid_print
      print(line);
    }
    final okCount = results.where((r) => r.startsWith('OK')).length;
    // ignore: avoid_print
    print('REACHABLE $okCount/${results.length} on $port');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
