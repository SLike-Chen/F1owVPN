import 'package:flutter_test/flutter_test.dart';
import 'package:f1ow/backends/protocol_backends.dart';
import 'package:f1ow/models/connection_state.dart';
import 'package:f1ow/services/ikev2_native.dart';
import 'package:f1ow/services/ikev2_profile_parser.dart';

const _json = '''
{
  "name": "香港 DC1",
  "type": "ikev2-eap",
  "remote": {"addr": "dc1.hk.flow.host", "port": 500, "id": "flow.host"},
  "local": {"eap_id": "user@example.com"},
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
    expect(m['identity'], 'flow.host');
    expect(m['username'], 'user@example.com');
    expect(m['password'], 'pw');
    expect((m['dnsServers'] as List).first, '1.1.1.1');
  });

  test('Ikev2ProfileParser parses revocation and certreq flags', () {
    const ssPhpSample = '''
{
  "type": "ikev2-eap",
  "remote": {
    "addr": "jp21.flow.host",
    "id": "flow.host",
    "revocation": {"crl": false, "ocsp": false, "strict": false}
  },
  "local": {"eap_id": "user@example.com"}
}
''';
    final p1 = Ikev2ProfileParser.parse(ssPhpSample);
    expect(p1.certReq, isTrue);
    expect(p1.disableCrl, isTrue);
    expect(p1.disableOcsp, isTrue);
    expect(p1.strictRevocation, isFalse);
    final c1 = p1.toCharonSettings(username: 'user@example.com', password: 'pw');
    expect(c1['connection.certreq'], 'true');
    expect(c1['global.crl'], 'false');
    expect(c1['global.ocsp'], 'false');
    expect(c1['connection.strict_revocation'], 'false');

    const explicitSample = '''
{
  "type": "ikev2-eap",
  "remote": {
    "addr": "node.example.com",
    "id": "example.com",
    "certreq": false,
    "revocation": {"crl": true, "ocsp": true, "strict": true}
  },
  "local": {"eap_id": "user@example.com"}
}
''';
    final p2 = Ikev2ProfileParser.parse(explicitSample);
    expect(p2.certReq, isFalse);
    expect(p2.disableCrl, isFalse);
    expect(p2.disableOcsp, isFalse);
    expect(p2.strictRevocation, isTrue);
  });

  test('Ikev2Native non-android unsupported', () async {
    final n = Ikev2Native(isAndroid: false);
    expect(await n.isSupported(), isFalse);
    expect(await n.start(server: 'x', username: 'u', password: 'p'), 'unsupported');
  });

  test('Ikev2Native android channel plumbing (mocked)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Ikev2Native.channel, (call) async {
      switch (call.method) {
        case 'getCurrentState':
          return 0;
        case 'connect':
          return true;
        case 'disconnect':
          return true;
      }
      return null;
    });
    final n = Ikev2Native(isAndroid: true);
    expect(await n.isSupported(), isTrue);
    expect(await n.start(server: 'x', username: 'u', password: 'p'), 'ok');
    messenger.setMockMethodCallHandler(Ikev2Native.channel, null);
  });

  group('Ikev2Backend', () {
    test('without profile reports a clear error', () async {
      final b = Ikev2Backend((l, s, m) {});
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.error);
      expect(b.snapshot.message, contains('未获取'));
      await b.dispose();
    });

    test('with profile but no engine reports an error', () async {
      final p = Ikev2ProfileParser.parse(_json);
      final b = Ikev2Backend((l, s, m) {},
          profile: p,
          password: 'pw',
          native: Ikev2Native(isAndroid: false));
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.error);
      expect(b.snapshot.message, contains('IKEv2 引擎'));
      await b.dispose();
    });

    test('mocked native connects and reports the strongSwan state', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Map<Object?, Object?>? connectArgs;
      messenger.setMockMethodCallHandler(Ikev2Native.channel, (call) async {
        switch (call.method) {
          case 'getCurrentState':
            return 0;
          case 'prepared':
            return true;
          case 'connect':
            connectArgs = call.arguments as Map<Object?, Object?>;
            return true;
          case 'getCharonErrorState':
            return 0;
          case 'disconnect':
            return true;
        }
        return null;
      });
      final p = Ikev2ProfileParser.parse(_json);
      final b = Ikev2Backend((l, s, m) {},
          profile: p, username: 'u', password: 'pw', native: Ikev2Native(isAndroid: true));
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.connecting);
      expect(connectArgs?['Server'], 'dc1.hk.flow.host');
      expect(connectArgs?['RemoteId'], 'flow.host');
      expect(connectArgs?.containsKey('LocalId'), isFalse);
      expect(connectArgs?['SuppressCertReqs'], false);
      expect(connectArgs?['DisableCrl'], true);
      expect(connectArgs?['DisableOcsp'], true);
      expect(connectArgs?['StrictRevocation'], false);
      expect(connectArgs?['IkeProposal'], 'aes256-sha256-modp2048');
      expect(connectArgs?['EspProposal'], 'aes256-sha256');
      expect(connectArgs?['Port'], 500);
      await b.dispose();
      messenger.setMockMethodCallHandler(Ikev2Native.channel, null);
    });
  });
}
