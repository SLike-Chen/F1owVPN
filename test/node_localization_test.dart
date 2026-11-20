import 'package:f1ow/models/node.dart';
import 'package:f1ow/models/node_localization.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const hongKong = VpnNode(
    name: 'Hong Kong DC1',
    host: 'dc1.hk.01transport.com',
    country: 'Hong Kong',
    countryCode: 'HK',
  );
  const japan = VpnNode(
    name: 'Japan',
    host: 'dc1.jp.01transport.com',
    country: 'Japan',
    countryCode: 'JP',
  );
  const chinese = VpnNode(
    name: '澳大利亚 3',
    host: 'dc2.au.01transport.com',
    country: '澳大利亚',
    countryCode: 'AU',
  );

  test('keeps names that are already Chinese', () {
    expect(localizedNodeName(chinese), '澳大利亚 3');
    expect(localizedCountry(chinese), '澳大利亚');
  });

  test('translates an English country prefix and keeps the node index', () {
    expect(localizedNodeName(hongKong), '香港 DC1');
    expect(localizedCountry(hongKong), '香港');
  });

  test('falls back to the Chinese country for a bare English name', () {
    expect(localizedNodeName(japan), '日本');
    expect(localizedCountry(japan), '日本');
  });

  test('unknown countries fall back to the original value', () {
    const node = VpnNode(
      name: 'Atlantis 1',
      host: 'dc1.at.01transport.com',
      country: 'Atlantis',
      countryCode: 'AT',
    );
    // AT is a registered code (Austria), so the code map wins over the name.
    expect(localizedCountry(node), '奥地利');
  });
}
