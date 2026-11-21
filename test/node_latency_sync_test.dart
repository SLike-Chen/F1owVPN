import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f1ow/models/node.dart';
import 'package:f1ow/providers/app_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  setUp(() {
    final store = <String, String>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = (call.arguments as Map?) ?? const {};
          switch (call.method) {
            case 'write':
              store[args['key'] as String] = args['value'] as String;
              return null;
            case 'read':
              return store[args['key']];
            case 'containsKey':
              return store.containsKey(args['key']);
            case 'delete':
              store.remove(args['key']);
              return null;
            case 'readAll':
              return Map<String, String>.from(store);
            case 'deleteAll':
              store.clear();
              return null;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('VpnNode.bucket treats null and negative latencies as unknown', () {
    VpnNode makeNode(int? latencyMs) => VpnNode(
      name: 'Test',
      host: 'test.flow.host',
      country: 'Japan',
      countryCode: 'JP',
      latencyMs: latencyMs,
    );

    expect(makeNode(null).bucket, DelayBucket.unknown);
    expect(makeNode(-1).bucket, DelayBucket.unknown);
    expect(makeNode(50).bucket, DelayBucket.low);
    expect(makeNode(180).bucket, DelayBucket.medium);
    expect(makeNode(300).bucket, DelayBucket.high);
  });

  test('updateLatency and replace keep selectedNode and activeNode in sync', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    const n1 = VpnNode(
      name: 'Japan 21',
      host: 'jp21.flow.host',
      country: 'Japan',
      countryCode: 'JP',
    );
    const n2 = VpnNode(
      name: 'Singapore 1',
      host: 'sg1.flow.host',
      country: 'Singapore',
      countryCode: 'SG',
    );

    container.read(selectedNodeProvider.notifier).select(n1);
    container.read(activeNodeProvider.notifier).set(n1);
    container.read(nodesProvider.notifier).replace(const [n1, n2]);

    container.read(nodesProvider.notifier).updateLatency(n1.host, 88);
    expect(container.read(nodesProvider).first.latencyMs, 88);
    expect(container.read(selectedNodeProvider)?.latencyMs, 88);
    expect(container.read(activeNodeProvider)?.latencyMs, 88);

    // Replacing with a fresh list that lacks latencies preserves measured values.
    container.read(nodesProvider.notifier).replace(const [
      VpnNode(
        name: 'Japan 21',
        host: 'jp21.flow.host',
        country: 'Japan',
        countryCode: 'JP',
      ),
      VpnNode(
        name: 'Singapore 1',
        host: 'sg1.flow.host',
        country: 'Singapore',
        countryCode: 'SG',
      ),
    ]);
    expect(container.read(nodesProvider).first.latencyMs, 88);
    expect(container.read(selectedNodeProvider)?.latencyMs, 88);
    expect(container.read(activeNodeProvider)?.latencyMs, 88);
  });
}
