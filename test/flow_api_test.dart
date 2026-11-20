import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:f1ow/services/flow_api.dart';
import 'package:f1ow/services/flow_server_parser.dart';
import 'package:f1ow/services/vpn_crypto.dart';
import 'package:f1ow/widgets/country_flag.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _csv =
    'Hong Kong,dc1.hk.01transport.com,Hong Kong,22.3,114.1\n'
    'Japan,jp.01transport.com,Japan,35.6,139.6\n'
    'Hong Kong duplicate,dc1.hk.01transport.com,Hong Kong,22.3,114.1\n';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('login digest matches the official Java implementation', () {
    expect(
      VpnCrypto.loginDigest(
        email: 'test@example.com',
        password: 'secret123',
        salt: 'flow1087',
      ),
      '8r6635q3nq0s4nop7rr3sn7326279772',
    );
    expect(
      VpnCrypto.loginDigest(
        email: 'test@example.com',
        password: 'secret123',
        salt: 'flowflow1087',
      ),
      '6srpr35os08s5p6orno9q3n0483q9573',
    );
  });

  test('RSA encryption uses 1024-bit PKCS#1 output', () {
    final encrypted = VpnCrypto.encryptByPublic('secret123');
    expect(base64.decode(encrypted).length, 128);
  });

  test('server CSV parser dedupes hosts and derives country codes', () {
    final nodes = FlowServerParser.parseCsv(_csv);
    expect(nodes.length, 2);
    expect(nodes.first.host, 'dc1.hk.01transport.com');
    expect(nodes.first.countryCode, 'HK');
    expect(nodes.last.country, 'Japan');
    expect(FlowServerParser.deriveCountryCode('dc1.hk.flow.host'), 'HK');
    expect(FlowServerParser.deriveCountryCode('dc1.uk.flow.host'), 'GB');
    expect(FlowServerParser.deriveCountryCode('uk2.flow.host'), 'GB');
    expect(CountryFlag.emojiFor('UK'), CountryFlag.emojiFor('GB'));
    expect(CountryFlag.emojiFor('UK'), isNotEmpty);
  });

  test('login falls back to getServers when login.php is empty', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('login.php')) {
        return http.Response('', 200);
      }
      return http.Response(jsonEncode({'s': _csv}), 200);
    });
    final api = FlowApiClient(client: client);
    final result = await api.login(
      email: 'user@example.com',
      password: 'pw123456',
    );
    expect(result.credentialsVerified, isFalse);
    expect(result.nodes.length, 2);
  });

  test('login rejects an explicit failure marker', () async {
    final client = MockClient((request) async {
      return http.Response(jsonEncode({'s': '.'}), 200);
    });
    final api = FlowApiClient(client: client);
    expect(
      () => api.login(email: 'user@example.com', password: 'pw123456'),
      throwsA(isA<FlowApiException>()),
    );
  });

  test('getServers fails over to the next API host', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      if (request.url.host == 'ssl3cdn.com') {
        return http.Response('down', 500);
      }
      return http.Response(jsonEncode({'s': _csv}), 200);
    });
    final api = FlowApiClient(client: client);
    final nodes = await api.fetchServers(username: 'user@example.com');
    expect(nodes.length, 2);
    expect(calls, greaterThanOrEqualTo(2));
  });
}
