import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/backends/protocol_backends.dart';
import 'package:flowvpn/models/connection_state.dart';
import 'package:flowvpn/services/config_parsers.dart';
import 'package:flowvpn/services/openvpn_native.dart';

const _ovpn = '''
client
dev tun
remote dc1.hk.flow.host 1194 tcp-client
<ca>
CA
</ca>
''';

void main() {
  test('OpenVPNBackend without config unverified', () async {
    final b = OpenVPNBackend((l, s, m) {});
    await b.connect();
    expect(b.snapshot.status, ConnectionStatus.unverified);
    expect(b.snapshot.message, contains('未导入'));
    await b.dispose();
  });

  test('OpenVPNBackend parses config, native unsupported -> unverified', () async {
    final cfg = ConfigParsers.parseOpenVpn(_ovpn).value!;
    final b = OpenVPNBackend((l, s, m) {}, config: cfg, native: OpenVpnNative(isAndroid: false));
    await b.connect();
    expect(b.snapshot.status, ConnectionStatus.unverified);
    expect(b.snapshot.message, contains('未接入'));
    await b.dispose();
  });

  test('OpenVPNBackend with mocked supported native -> ready (unverified data plane)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(OpenVpnNative.channel, (call) async {
      if (call.method == 'isSupported') return true;
      return null;
    });
    final cfg = ConfigParsers.parseOpenVpn(_ovpn).value!;
    final b = OpenVPNBackend((l, s, m) {}, config: cfg, native: OpenVpnNative(isAndroid: true));
    await b.connect();
    expect(b.snapshot.status, ConnectionStatus.unverified);
    expect(b.snapshot.message, contains('已就绪'));
    await b.dispose();
    messenger.setMockMethodCallHandler(OpenVpnNative.channel, null);
  });
}
