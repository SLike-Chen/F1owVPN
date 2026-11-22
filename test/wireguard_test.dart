import 'package:flutter_test/flutter_test.dart';
import 'package:f1ow/backends/protocol_backends.dart';
import 'package:f1ow/backends/tunnel_backend.dart';
import 'package:f1ow/models/connection_state.dart';
import 'package:f1ow/services/config_parsers.dart';
import 'package:f1ow/services/flow_portal.dart';
import 'package:f1ow/services/wireguard_codec.dart';
import 'package:f1ow/services/wireguard_native.dart';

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

    test('toConf appends ExcludedApplications when specified', () {
      final c = ConfigParsers.parseWireGuard(_wg).value!;
      final conf = WireGuardCodec.toConf(
        c,
        excludePackage: 'com.f1ow.slike.app',
      );
      expect(conf, contains('ExcludedApplications = com.f1ow.slike.app'));
    });
  });

  group('FlowPortalClient WireGuard portal sync', () {
    test('extracts key and IP from portal HTML and optional sample conf', () {
      const html = '''
<div class="server">
  <a href="/vpn/client/downloadWireguard.php?pub=DUMMYPUB%3D&amp;priv=dGVzdHByaXZhdGVrZXkxMjM0NTY3ODkwMTIzNDU2Nzg%3D&amp;ip=10.211.222.99&amp;wgHost=dc21.jp.flow.host">Wireguard</a>
</div>
''';
      final fromHtml = FlowPortalClient.parseWireGuardFromPortalHtml(html);
      expect(fromHtml, isNotNull);
      expect(
        fromHtml!.privateKey,
        'dGVzdHByaXZhdGVrZXkxMjM0NTY3ODkwMTIzNDU2Nzg=',
      );
      expect(fromHtml.address, '10.211.222.99');
      expect(fromHtml.addressCidr, '10.211.222.99/32');
      expect(fromHtml.endpointPort, 443);

      const sample = '''
[Interface]
PrivateKey = samplePrivKey00000000000000000000000000000000=
Address = 10.211.222.88/32
DNS = 9.9.9.9

[Peer]
PublicKey = samplePeerPub0000000000000000000000000000000=
AllowedIPs = 0.0.0.0/0
Endpoint = dc1.hk.flow.host:8443
PersistentKeepalive = 15
''';
      final fromSample = FlowPortalClient.parseWireGuardFromPortalHtml(
        html,
        sampleConf: sample,
      );
      expect(fromSample, isNotNull);
      expect(
        fromSample!.privateKey,
        'samplePrivKey00000000000000000000000000000000=',
      );
      expect(fromSample.address, '10.211.222.88');
      expect(
        fromSample.peerPublicKey,
        'samplePeerPub0000000000000000000000000000000=',
      );
      expect(fromSample.dns, '9.9.9.9');
      expect(fromSample.endpointPort, 8443);
      expect(fromSample.persistentKeepalive, 15);

      final nodeCfg = fromSample.toNodeConfig('dc21.jp.flow.host');
      expect(nodeCfg.primaryEndpoint, 'dc21.jp.flow.host:8443');
      expect(nodeCfg.addresses, ['10.211.222.88/32']);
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
      expect(await wg.up(name: 'f1ow0', uapi: 'private_key=k'), 'ok');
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

    test('mocked android GoBackend connects, exposes stats, and disconnects', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var downCalled = false;
      String? passedConf;
      messenger.setMockMethodCallHandler(WireGuardNative.channel, (call) async {
        switch (call.method) {
          case 'isSupported':
            return true;
          case 'isPrepared':
            return true;
          case 'up':
            passedConf = (call.arguments as Map)['config'] as String?;
            return 'ok';
          case 'stats':
            return <String, int>{'rxBytes': 2048, 'txBytes': 512};
          case 'down':
            downCalled = true;
            return true;
        }
        return null;
      });

      final cfg = ConfigParsers.parseWireGuard(_wg).value!;
      final b = WireGuardBackend(
        (l, s, m) {},
        config: cfg,
        native: WireGuardNative(isAndroid: true),
      );
      expect(b, isA<TunnelStats>());
      await b.connect();
      expect(b.snapshot.status, ConnectionStatus.connected);
      expect(passedConf, contains('ExcludedApplications = com.f1ow.slike.app'));
      await b.disconnect();
      expect(downCalled, isTrue);
      expect(b.snapshot.status, ConnectionStatus.disconnected);
      await b.dispose();
      messenger.setMockMethodCallHandler(WireGuardNative.channel, null);
    });
  });
}
