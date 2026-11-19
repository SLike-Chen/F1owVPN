import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/backends/protocol_backends.dart';
import 'package:flowvpn/models/connection_state.dart';
import 'package:flowvpn/services/config_parsers.dart';
import 'package:flowvpn/services/wireguard_codec.dart';
import 'package:flowvpn/services/wireguard_native.dart';

const _wg = '''
[Interface]
PrivateKey = qJ0mKEYqJ0mKEYqJ0mKEYqJ0mKEYqJ0mKEY=
Address = 10.7.0.2/32, fd00::2/128
DNS = 1.1.1.1

[Peer]
PublicKey = cB1PUBcB1PUBcB1PUBcB1PUBcB1PUBcB1PUB=
Endpoint = nl.vpn.bewhere.co.uk:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
''';

void main() {
  group('WireGuard codec', () {
    test('toConf round-trips through parser', () {
      final c = ConfigParsers.parseWireGuard(_wg).value!;
      final conf = WireGuardCodec.toConf(c, maskPrivateKey: true);
      expect(conf, contains('PrivateKey = ***'));
      final c2 = ConfigParsers.parseWireGuard(conf.replaceAll('***', c.privateKey)).value!;
      expect(c2.peers.first.endpointHost, 'nl.vpn.bewhere.co.uk');
      expect(c2.peers.first.endpointPort, 51820);
    });

    test('toUapi has wg setconf fields', () {
      final c = ConfigParsers.parseWireGuard(_wg).value!;
      final uapi = WireGuardCodec.toUapi(c);
      expect(uapi, contains('private_key='));
      expect(uapi, contains('public_key='));
      expect(uapi, contains('endpoint=nl.vpn.bewhere.co.uk:51820'));
      expect(uapi, contains('allowed_ip=0.0.0.0/0'));
      expect(uapi, contains('persistent_keepalive_interval=25'));
    });
  });

  group('WireGuardNative bridge', () {
    test('non-android reports unsupported without touching channel', () async {
      final wg = WireGuardNative(isAndroid: false);
      expect(await wg.isSupported(), isFalse);
      expect(await wg.up(name: 'x', uapi: 'u'), 'unsupported');
    });

    test('android channel plumbing (mocked)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(WireGuardNative.channel, (call) async {
        switch (call.method) {
          case 'isSupported':
            return true;
          case 'up':
            return 'ok';
          case 'status':
            return 'down';
          case 'down':
            return true;
        }
        return null;
      });

      final wg = WireGuardNative(isAndroid: true);
      expect(await wg.isSupported(), isTrue);
      expect(await wg.up(name: 'flowvpn0', uapi: 'private_key=k'), 'ok');
      expect(await wg.status(), 'down');

      messenger.setMockMethodCallHandler(WireGuardNative.channel, null);
    });
  });

  group('WireGuardBackend', () {
    test('without config stays unverified', () async {
      final b = WireGuardBackend((l, s, m) {});
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.unverified);
      expect(b.snapshot.message, contains('未导入'));
      await b.dispose();
    });

    test('with config but unsupported native stays unverified', () async {
      final cfg = ConfigParsers.parseWireGuard(_wg).value!;
      final b = WireGuardBackend((l, s, m) {}, config: cfg, native: WireGuardNative(isAndroid: false));
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.unverified);
      expect(b.snapshot.message, contains('未接入'));
      await b.dispose();
    });
  });
}
