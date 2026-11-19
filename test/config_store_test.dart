import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/models/app_config.dart';
import 'package:flowvpn/models/connection_state.dart';
import 'package:flowvpn/models/protocol_type.dart';
import 'package:flowvpn/providers/app_providers.dart';
import 'package:flowvpn/services/config_parsers.dart';
import 'package:flowvpn/services/ikev2_profile_parser.dart';

const _ikev2Json = '''
{"name":"HK","type":"ikev2-eap","remote":{"addr":"dc1.hk.flow.host","id":"flow.host"},"local":{"eap_id":"u@x"}}
''';

const _wg = '''
[Interface]
PrivateKey = k
Address = 10.7.0.2/32
[Peer]
PublicKey = p
Endpoint = nl.vpn.bewhere.co.uk:51820
AllowedIPs = 0.0.0.0/0
''';

const _ovpn = '''
client
dev tun
remote dc1.hk.flow.host 1194 tcp-client
<ca>
CA
</ca>
''';

void main() {
  test('config store add / firstOkFor / remove', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final n = container.read(configsProvider.notifier);
    final wg = ConfigParsers.parseWireGuard(_wg).value!;
    n.add(AppConfig(
        name: 'wg1', protocol: ProtocolType.wireguard, detail: 'x', ok: true, wireGuard: wg));
    expect(container.read(configsProvider).length, 1);
    expect(n.firstOkFor(ProtocolType.wireguard)?.name, 'wg1');
    expect(n.firstOkFor(ProtocolType.openvpn), isNull);
    n.removeAt(0);
    expect(container.read(configsProvider).isEmpty, isTrue);
  });

  test('OpenVPN config reaches backend and needs credentials before starting', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(protocolProvider.notifier).set(ProtocolType.openvpn);
    final ov = ConfigParsers.parseOpenVpn(_ovpn).value!;
    container.read(configsProvider.notifier).add(
        AppConfig(name: 'o', protocol: ProtocolType.openvpn, detail: 'x', ok: true, openVpn: ov));
    await container.read(connectionProvider.notifier).connect();
    final snap = container.read(connectionProvider);
    expect(snap.status, ConnectionStatus.error);
    expect(snap.message, contains('重新登录'));
  });

  test('WireGuard config flows into backend; unsupported native -> unverified', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(protocolProvider.notifier).set(ProtocolType.wireguard);
    final wg = ConfigParsers.parseWireGuard(_wg).value!;
    container.read(configsProvider.notifier).add(
        AppConfig(name: 'w', protocol: ProtocolType.wireguard, detail: 'x', ok: true, wireGuard: wg));
    await container.read(connectionProvider.notifier).connect();
    final snap = container.read(connectionProvider);
    expect(snap.status, ConnectionStatus.unverified);
    expect(snap.message, contains('未接入'));
  });

  test('IKEv2 json config flows into backend; unsupported native -> unverified', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(protocolProvider.notifier).set(ProtocolType.ikev2);
    final p = Ikev2ProfileParser.parse(_ikev2Json);
    container.read(configsProvider.notifier).add(
        AppConfig(name: 'i', protocol: ProtocolType.ikev2, detail: 'x', ok: true, ikev2: p));
    await container.read(connectionProvider.notifier).connect();
    final snap = container.read(connectionProvider);
    expect(snap.status, ConnectionStatus.unverified);
    expect(snap.message, contains('未接入'));
  });
}
