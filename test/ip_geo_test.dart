import 'package:f1ow/services/ip_geo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('classifyEndpoint', () {
    test('detects hosting providers as datacenter', () {
      expect(classifyEndpoint('ByteVirtJP', ''), EndpointKind.datacenter);
      expect(classifyEndpoint('Vultr Holdings', ''), EndpointKind.datacenter);
      expect(classifyEndpoint('', 'M247 Europe'), EndpointKind.datacenter);
    });

    test('detects carriers as mobile', () {
      expect(
        classifyEndpoint('China Mobile Communications', ''),
        EndpointKind.mobile,
      );
      expect(classifyEndpoint('', 'China Unicom'), EndpointKind.mobile);
      expect(classifyEndpoint('Vodafone GmbH', ''), EndpointKind.mobile);
    });

    test('leaves broadband and blank data as residential / unknown', () {
      expect(classifyEndpoint('Comcast Cable', ''), EndpointKind.residential);
      expect(classifyEndpoint('', ''), EndpointKind.unknown);
    });

    test('a VPN node defaults to datacenter when the ASN is leased', () {
      expect(
        classifyEndpoint(
          'AT&T Enterprises, LLC',
          'Toko Communications Co., Ltd.',
          hosted: true,
        ),
        EndpointKind.datacenter,
      );
      expect(
        looksLikeDatacenterText('AS138968 rainbow network limited RAINBOWIDC-AS-AP'),
        isTrue,
      );
    });
  });

  group('LinkQuality', () {
    test('buckets handshake latency', () {
      expect(LinkQuality.fromLatency(null), LinkQuality.unknown);
      expect(LinkQuality.fromLatency(40), LinkQuality.excellent);
      expect(LinkQuality.fromLatency(120), LinkQuality.good);
      expect(LinkQuality.fromLatency(240), LinkQuality.fair);
      expect(LinkQuality.fromLatency(900), LinkQuality.poor);
    });
  });

  test('shortOrg trims long organisation names', () {
    const short = IpEndpoint(
      ip: '1.1.1.1',
      countryCode: 'JP',
      country: 'Japan',
      city: 'Tokyo',
      org: 'ByteVirtJP',
      asn: 'AS123',
      kind: EndpointKind.datacenter,
      latencyMs: 42,
    );
    expect(short.shortOrg, 'ByteVirtJP');
    expect(short.quality, LinkQuality.excellent);

    final long = IpEndpoint(
      ip: short.ip,
      countryCode: short.countryCode,
      country: short.country,
      city: short.city,
      org: 'A very long hosting organisation name that will not fit in a card',
      asn: short.asn,
      kind: short.kind,
      latencyMs: null,
    );
    expect(long.shortOrg.length, 28);
    expect(long.shortOrg.endsWith('…'), isTrue);
  });
}
