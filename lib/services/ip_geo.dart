import 'dart:convert';
import 'dart:io';

/// What kind of address the tunnel currently presents to the internet.
///
/// The official dashboard surfaces this distinction ("移动网络 / 机房 /
/// 住宅"), and it is the single most useful signal for a FlowVPN user: the
/// product sells residential exits, so seeing "机房" is actionable.
enum EndpointKind {
  mobile,
  datacenter,
  residential,
  unknown;

  String get labelZh => switch (this) {
    EndpointKind.mobile => '移动网络',
    EndpointKind.datacenter => '机房',
    EndpointKind.residential => '住宅',
    EndpointKind.unknown => '未知',
  };
}

/// Link quality buckets, derived from a real TCP handshake through the node.
enum LinkQuality {
  excellent,
  good,
  fair,
  poor,
  unknown;

  String get labelZh => switch (this) {
    LinkQuality.excellent => '优',
    LinkQuality.good => '良',
    LinkQuality.fair => '普通',
    LinkQuality.poor => '差',
    LinkQuality.unknown => '—',
  };

  static LinkQuality fromLatency(int? ms) {
    if (ms == null) return LinkQuality.unknown;
    if (ms < 100) return LinkQuality.excellent;
    if (ms < 200) return LinkQuality.good;
    if (ms < 420) return LinkQuality.fair;
    return LinkQuality.poor;
  }
}

/// Result of the address lookup shown at the top of the dashboard.
class IpEndpoint {
  const IpEndpoint({
    required this.ip,
    required this.countryCode,
    required this.country,
    required this.city,
    required this.org,
    required this.asn,
    required this.kind,
    required this.latencyMs,
  });

  final String ip;
  final String countryCode;
  final String country;
  final String city;
  final String org;
  final String asn;
  final EndpointKind kind;
  final int? latencyMs;

  LinkQuality get quality => LinkQuality.fromLatency(latencyMs);

  /// "ByteVirtJP" style short organisation label; falls back to the ASN.
  String get shortOrg {
    final value = org.trim().isNotEmpty ? org.trim() : asn.trim();
    if (value.isEmpty) return '—';
    return value.length > 28 ? '${value.substring(0, 27)}…' : value;
  }

  IpEndpoint withLatency(int? ms) => IpEndpoint(
    ip: ip,
    countryCode: countryCode,
    country: country,
    city: city,
    org: org,
    asn: asn,
    kind: kind,
    latencyMs: ms,
  );
}

const _datacenterKeywords = <String>[
  'bytevirt',
  'vultr',
  'digitalocean',
  'linode',
  'akamai',
  'hetzner',
  'ovh',
  'contabo',
  'm247',
  'leaseweb',
  'colocrossing',
  'choopa',
  'amazon',
  'aws',
  'google cloud',
  'microsoft',
  'azure',
  'oracle',
  'alibaba',
  'aliyun',
  'tencent',
  'huawei cloud',
  'cloud',
  'hosting',
  'host',
  'server',
  'servers',
  'datacenter',
  'data center',
  'vps',
  'dedicated',
  'colocation',
  'cdn',
  'edgecast',
  'fastly',
  'cloudflare',
  'idc',
  'network limited',
  'transit',
  'backbone',
  'telecom limited',
];

const _mobileKeywords = <String>[
  'mobile',
  'cellular',
  'wireless',
  'cmcc',
  'china mobile',
  'china unicom',
  'china telecom',
  'unicom',
  't-mobile',
  'vodafone',
  'orange',
  'telefonica',
  'kddi',
  'softbank',
  'docomo',
  '4g',
  '5g',
  'lte',
];

/// Returns true if organization/ISP/AS metadata matches known datacenter or IDC terms.
bool looksLikeDatacenterText(String text) {
  final lower = text.toLowerCase();
  if (lower.trim().isEmpty) return false;
  return _datacenterKeywords.any(lower.contains);
}

/// Returns true if organization/ISP metadata matches known mobile carrier terms.
bool looksLikeMobileText(String text) {
  final lower = text.toLowerCase();
  if (lower.trim().isEmpty) return false;
  return _mobileKeywords.any(lower.contains);
}

/// Heuristic that mirrors what commercial IP-intelligence screens show. It is
/// deliberately conservative: unknown stays unknown rather than claiming a
/// residential exit we cannot prove.
///
/// [hosted] is set when the address belongs to a FlowVPN node: those exits run
/// on rented servers, so a generic business ISP (the ASN is often leased and
/// reads as e.g. "AT&T Enterprises") still means a datacenter, not a home line.
EndpointKind classifyEndpoint(String org, String isp, {bool hosted = false}) {
  final haystack = '${org.toLowerCase()} ${isp.toLowerCase()}';
  if (haystack.trim().isEmpty) return EndpointKind.unknown;
  if (_datacenterKeywords.any(haystack.contains)) {
    return EndpointKind.datacenter;
  }
  if (_mobileKeywords.any(haystack.contains)) return EndpointKind.mobile;
  if (hosted) return EndpointKind.datacenter;
  return EndpointKind.residential;
}

/// Looks up the public address of [host] (a node) or of this device when
/// [host] is null/empty.
///
/// The request leaves the device on the physical network on purpose: with the
/// tunnel up our own traffic is excluded from the VPN (otherwise the outer
/// transport would loop back into itself), so asking "what is my IP" from the
/// app would always answer with the local address. Resolving the node's own
/// address is the honest equivalent for a datacenter exit, and it is exactly
/// what the node presents to the internet for the protocols FlowVPN ships.
Future<IpEndpoint?> lookupIpEndpoint(
  String? host, {
  Duration timeout = const Duration(seconds: 7),
}) async {
  var target = (host ?? '').trim();
  if (target.isNotEmpty && !_isIpLiteral(target)) {
    // The geo providers expect an address, not a node's DNS name.
    final resolved = await _resolve(target, timeout);
    if (resolved != null) target = resolved;
  }
  const ipApiFields =
      'status,country,countryCode,city,isp,org,as,asname,mobile,proxy,hosting,query';
  final queries = <String>[
    target.isEmpty
        ? 'http://ip-api.com/json/?fields=$ipApiFields'
        : 'http://ip-api.com/json/${Uri.encodeComponent(target)}?fields=$ipApiFields',
    target.isEmpty
        ? 'https://ipwho.is/'
        : 'https://ipwho.is/${Uri.encodeComponent(target)}',
    target.isEmpty
        ? 'https://api.ip.sb/geoip'
        : 'https://api.ip.sb/geoip/${Uri.encodeComponent(target)}',
    target.isEmpty
        ? 'https://ipapi.co/json/'
        : 'https://ipapi.co/${Uri.encodeComponent(target)}/json/',
  ];

  for (final url in queries) {
    try {
      final json = await _getJson(url, timeout);
      if (json == null) continue;
      final endpoint = _parse(json, hosted: target.isNotEmpty);
      if (endpoint != null && endpoint.ip.isNotEmpty) return endpoint;
    } catch (_) {
      // try the next provider
    }
  }
  return null;
}

bool _isIpLiteral(String value) => InternetAddress.tryParse(value) != null;

Future<String?> _resolve(String host, Duration timeout) async {
  try {
    final addresses = await InternetAddress.lookup(host).timeout(timeout);
    if (addresses.isEmpty) return null;
    final v4 = addresses.firstWhere(
      (a) => a.type == InternetAddressType.IPv4,
      orElse: () => addresses.first,
    );
    return v4.address;
  } catch (_) {
    return null;
  }
}

Future<Map<String, dynamic>?> _getJson(String url, Duration timeout) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final request = await client.getUrl(Uri.parse(url)).timeout(timeout);
    request.headers.set(HttpHeaders.userAgentHeader, 'F1ow/1.2.0 (Android)');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close().timeout(timeout);
    if (response.statusCode != 200) return null;
    final body = await utf8.decoder.bind(response).join().timeout(timeout);
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : null;
  } finally {
    client.close(force: true);
  }
}

IpEndpoint? _parse(Map<String, dynamic> json, {bool hosted = false}) {
  // ip-api.com (provides real hosting/proxy/mobile + AS name signals)
  if ('${json['status'] ?? ''}'.toLowerCase() == 'success' &&
      json.containsKey('query')) {
    final org = '${json['org'] ?? ''}'.trim();
    final isp = '${json['isp'] ?? ''}'.trim();
    final asRaw = '${json['as'] ?? ''}'.trim();
    final asname = '${json['asname'] ?? ''}'.trim();
    final asnMatch = RegExp(r'^(AS\d+)', caseSensitive: false).firstMatch(asRaw);
    final asn = asnMatch?.group(1)?.toUpperCase() ?? '';
    final hosting = json['hosting'] == true;
    final proxy = json['proxy'] == true;
    final mobile = json['mobile'] == true;
    final meta = '$org $isp $asRaw $asname';

    final EndpointKind kind;
    if (hosting || proxy || looksLikeDatacenterText(meta)) {
      kind = EndpointKind.datacenter;
    } else if (mobile || looksLikeMobileText(meta)) {
      kind = EndpointKind.mobile;
    } else if (hosted) {
      kind = EndpointKind.datacenter;
    } else {
      kind = meta.trim().isEmpty
          ? EndpointKind.unknown
          : EndpointKind.residential;
    }

    return IpEndpoint(
      ip: '${json['query'] ?? ''}',
      countryCode: '${json['countryCode'] ?? ''}',
      country: '${json['country'] ?? ''}',
      city: '${json['city'] ?? ''}',
      org: org.isNotEmpty ? org : isp,
      asn: asn,
      kind: kind,
      latencyMs: null,
    );
  }
  // ipwho.is
  if (json['success'] == true || json.containsKey('connection')) {
    final connection = json['connection'];
    final org = connection is Map ? '${connection['org'] ?? ''}' : '';
    final isp = connection is Map ? '${connection['isp'] ?? ''}' : '';
    final asn = connection is Map ? '${connection['asn'] ?? ''}' : '';
    return IpEndpoint(
      ip: '${json['ip'] ?? ''}',
      countryCode: '${json['country_code'] ?? ''}',
      country: '${json['country'] ?? ''}',
      city: '${json['city'] ?? ''}',
      org: org.isNotEmpty ? org : isp,
      asn: asn.isEmpty ? '' : 'AS$asn',
      kind: classifyEndpoint(org, isp, hosted: hosted),
      latencyMs: null,
    );
  }
  // api.ip.sb
  if (json.containsKey('organization') || json.containsKey('isp')) {
    final org = '${json['organization'] ?? ''}';
    final isp = '${json['isp'] ?? ''}';
    final asn = '${json['asn'] ?? ''}';
    return IpEndpoint(
      ip: '${json['ip'] ?? ''}',
      countryCode: '${json['country_code'] ?? ''}',
      country: '${json['country'] ?? ''}',
      city: '${json['city'] ?? ''}',
      org: org.isNotEmpty ? org : isp,
      asn: asn.isEmpty
          ? ''
          : (asn.toUpperCase().startsWith('AS') ? asn : 'AS$asn'),
      kind: classifyEndpoint(org, isp, hosted: hosted),
      latencyMs: null,
    );
  }
  // ipapi.co
  if (json.containsKey('ip') && json.containsKey('country_code')) {
    final org = '${json['org'] ?? ''}';
    final asn = '${json['asn'] ?? ''}';
    return IpEndpoint(
      ip: '${json['ip'] ?? ''}',
      countryCode: '${json['country_code'] ?? ''}',
      country: '${json['country_name'] ?? ''}',
      city: '${json['city'] ?? ''}',
      org: org,
      asn: asn,
      kind: classifyEndpoint(org, '', hosted: hosted),
      latencyMs: null,
    );
  }
  return null;
}
