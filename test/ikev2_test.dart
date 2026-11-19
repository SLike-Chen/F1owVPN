import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/backends/protocol_backends.dart';
import 'package:flowvpn/models/connection_state.dart';
import 'package:flowvpn/services/ikev2_native.dart';
import 'package:flowvpn/services/ikev2_profile_parser.dart';

const _json = '''
{
  "name": "香港 DC1",
  "type": "ikev2-eap",
  "remote": {"addr": "dc1.hk.flow.host", "port": 500, "id": "flow.host"},
  "local": {"eap_id": "270468323@qq.com"},
  "ike-proposal": "aes256-sha256-modp2048",
  "esp-proposal": "aes256-sha256",
  "dns-servers": ["1.1.1.1"]
}
''';

void main() {
  test('toSystemProfileMap maps server/identity/username/dns', () {
    final p = Ikev2ProfileParser.parse(_json);
    final m = p.toSystemProfileMap(username: 'fallback', password: 'pw');
    expect(m['server'], 'dc1.hk.flow.host');
    expect(m['identity'], 'dc1.hk.flow.host');
    expect(m['username'], '270468323@qq.com');
    expect(m['password'], 'pw');
    expect((m['dnsServers'] as List).first, '1.1.1.1');
  });

  test('Ikev2Native non-android unsupported', () async {
    final n = Ikev2Native(isAndroid: false);
    expect(await n.isSupported(), isFalse);
    expect(await n.start({'server': 'x'}), 'unsupported');
  });

  test('Ikev2Native android channel plumbing (mocked)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Ikev2Native.channel, (call) async {
      switch (call.method) {
        case 'isSupported':
          return true;
        case 'start':
          return 'ok';
        case 'stop':
          return true;
      }
      return null;
    });
    final n = Ikev2Native(isAndroid: true);
    expect(await n.isSupported(), isTrue);
    expect(await n.start({'server': 'x'}), 'ok');
    messenger.setMockMethodCallHandler(Ikev2Native.channel, null);
  });

  group('Ikev2Backend', () {
    test('without profile unverified', () async {
      final b = Ikev2Backend((l, s, m) {});
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.unverified);
      expect(b.snapshot.message, contains('未获取'));
      await b.dispose();
    });

    test('with profile but unsupported native -> unverified', () async {
      final p = Ikev2ProfileParser.parse(_json);
      final b = Ikev2Backend((l, s, m) {}, profile: p, native: Ikev2Native(isAndroid: false));
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.unverified);
      expect(b.snapshot.message, contains('未接入'));
      await b.dispose();
    });

    test('with profile + mocked supported native -> started (unverified data plane)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(Ikev2Native.channel, (call) async {
        if (call.method == 'isSupported') return true;
        if (call.method == 'start') return 'ok';
        return null;
      });
      final p = Ikev2ProfileParser.parse(_json);
      final b = Ikev2Backend((l, s, m) {},
          profile: p, username: 'u', password: 'pw', native: Ikev2Native(isAndroid: true));
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.unverified);
      expect(b.snapshot.message, contains('已启动'));
      await b.dispose();
      messenger.setMockMethodCallHandler(Ikev2Native.channel, null);
    });
  });
}
