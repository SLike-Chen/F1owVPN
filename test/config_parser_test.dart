import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/services/config_parsers.dart';
import 'package:flowvpn/services/ssh_tunnel.dart';
import 'package:flowvpn/services/ikev2_profile_parser.dart';
import 'package:flowvpn/services/ovpn_builder.dart';

void main() {
  group('WireGuard parser', () {
    const wg = '''
# sample
[Interface]
PrivateKey = qJ0mEXAMPLEkeyEXAMPLEkeyEXAMPLEkeyEXAMPLE=
Address = 10.7.0.2/32, fd00::2/128
DNS = 1.1.1.1, 8.8.8.8

[Peer]
PublicKey = cB1EXAMPLEpubEXAMPLEpubEXAMPLEpubEXAMPLE=
PresharedKey = pskEXAMPLE=
Endpoint = nl.vpn.bewhere.co.uk:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
''';

    test('parses interface + peer', () {
      final r = ConfigParsers.parseWireGuard(wg);
      expect(r.ok, isTrue);
      final c = r.value!;
      expect(c.privateKey.startsWith('qJ0m'), isTrue);
      expect(c.addresses.length, 2);
      expect(c.dns, ['1.1.1.1', '8.8.8.8']);
      expect(c.peers.length, 1);
      expect(c.peers.first.endpointHost, 'nl.vpn.bewhere.co.uk');
      expect(c.peers.first.endpointPort, 51820);
      expect(c.peers.first.allowedIPs.length, 2);
      expect(c.peers.first.persistentKeepalive, 25);
      expect(c.primaryEndpoint, 'nl.vpn.bewhere.co.uk:51820');
    });

    test('rejects missing key/peer', () {
      final r = ConfigParsers.parseWireGuard('[Interface]\nAddress = 10.0.0.2/32\n');
      expect(r.ok, isFalse);
      expect(r.value, isNull);
      expect(r.errors, isNotEmpty);
    });

    test('supports bracketed IPv6 endpoint', () {
      final r = ConfigParsers.parseWireGuard(
          '[Interface]\nPrivateKey = k\n[Peer]\nPublicKey = p\nEndpoint = [2001:db8::1]:51820\n');
      expect(r.ok, isTrue);
      expect(r.value!.peers.first.endpointHost, '2001:db8::1');
      expect(r.value!.peers.first.endpointPort, 51820);
    });
  });

  group('OpenVPN parser', () {
    const ovpn = '''
client
dev tun
proto tcp
remote dc1.hk.flow.host 1194 tcp-client
auth-user-pass
cipher AES-256-GCM
<ca>
-----BEGIN CERTIFICATE-----
MIIB
-----END CERTIFICATE-----
</ca>
''';

    test('parses remote/dev/proto/inline ca', () {
      final r = ConfigParsers.parseOpenVpn(ovpn);
      expect(r.ok, isTrue);
      final c = r.value!;
      expect(c.remotes.length, 1);
      expect(c.primaryRemote!.host, 'dc1.hk.flow.host');
      expect(c.primaryRemote!.port, 1194);
      expect(c.primaryRemote!.proto, 'tcp-client');
      expect(c.dev, 'tun');
      expect(c.authUserPass, isTrue);
      expect(c.hasInlineCa, isTrue);
      expect(c.cipher, 'AES-256-GCM');
    });

    test('rejects missing remote', () {
      final r = ConfigParsers.parseOpenVpn('client\ndev tun\n<ca>x</ca>\n');
      expect(r.ok, isFalse);
      expect(r.errors, isNotEmpty);
    });

    test('rejects missing CA', () {
      final r = ConfigParsers.parseOpenVpn('client\nremote host 1194 udp\n');
      expect(r.ok, isFalse);
      expect(r.errors.any((e) => e.contains('CA')), isTrue);
    });
  });

  group('SSH tunnel validation', () {
    test('rejects empty host before any network', () {
      final p = SshTunnelProxy(host: '', port: 22, username: 'u', password: 'p');
      expect(p.start(), throwsArgumentError);
    });

    test('rejects empty username before any network', () {
      final p = SshTunnelProxy(host: '1.2.3.4', port: 22, username: '', password: 'p');
      expect(p.start(), throwsArgumentError);
    });
  });

  group('IKEv2 profile parser', () {
    const json = '''
{
  "uuid": "11111111-2222-3333-4444-555555555555",
  "name": "香港 DC1",
  "type": "ikev2-eap",
  "remote": {"addr": "dc1.hk.flow.host", "port": 500, "id": "flow.host", "certreq": true},
  "local": {"id": "", "eap_id": "270468323@qq.com"},
  "ike-proposal": "aes256-sha256-modp2048",
  "esp-proposal": "aes256-sha256",
  "dns-servers": ["1.1.1.1", "8.8.8.8"],
  "mtu": 1400,
  "nat-keepalive": 20
}
''';

    test('parses ss.php schema and builds charon settings', () {
      final p = Ikev2ProfileParser.parse(json);
      expect(p.gateway, 'dc1.hk.flow.host');
      expect(p.type, 'ikev2-eap');
      expect(p.remoteId, 'flow.host');
      expect(p.ikeProposal, 'aes256-sha256-modp2048');
      expect(p.dnsServers.length, 2);
      expect(p.mtu, 1400);

      final s = p.toCharonSettings(username: 'fallback', password: 'secret');
      expect(s['connection.type'], 'ikev2-eap');
      expect(s['connection.server'], 'dc1.hk.flow.host');
      expect(s['connection.server_identity'], 'dc1.hk.flow.host');
      expect(s['connection.remote_id'], 'flow.host');
      expect(s['connection.username'], '270468323@qq.com');
      expect(s['connection.ike_proposal'], 'aes256-sha256-modp2048');
      expect(s['global.mtu'], '1400');
    });

    test('rejects missing remote.addr', () {
      expect(() => Ikev2ProfileParser.parse('{"name":"x"}'), throwsFormatException);
    });
  });

  group('OpenVPN profile builder', () {
    test('builds official-style config with remote + auth block', () {
      final cfg = OvpnBuilder.build(
        remoteHost: 'dc1.hk.flow.host',
        port: 1194,
        username: '270468323@qq.com',
        password: 'pw',
        ca: 'CA_PEM',
        cert: 'CERT_PEM',
        key: 'KEY_PEM',
      );
      expect(cfg, contains('remote dc1.hk.flow.host 1194 tcp-client'));
      expect(cfg, contains('dev tun'));
      expect(cfg, contains('socket-flags TCP_NODELAY'));
      expect(cfg, contains('<auth-user-pass>\n270468323@qq.com\npw\n</auth-user-pass>'));
      expect(cfg, contains('<ca>\nCA_PEM\n</ca>'));
    });
  });
}
