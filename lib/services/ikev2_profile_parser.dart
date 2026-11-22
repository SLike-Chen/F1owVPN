import 'dart:convert';

import '../models/ikev2_profile.dart';

/// Parses the `ss.php` IKEv2 profile JSON into an [Ikev2Profile].
/// Throws [FormatException] on malformed input.
class Ikev2ProfileParser {
  static Ikev2Profile parse(String raw) {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('profile is not a JSON object');
    }
    final remote = (decoded['remote'] as Map<String, dynamic>?) ?? const {};
    final revocation =
        (remote['revocation'] as Map<String, dynamic>?) ?? const {};
    final local = (decoded['local'] as Map<String, dynamic>?) ?? const {};
    final split = (decoded['split-tunneling'] as Map<String, dynamic>?) ?? const {};

    final gateway = (remote['addr'] as String?) ?? '';
    if (gateway.isEmpty) throw const FormatException('missing remote.addr');

    final certReq = remote['certreq'] is bool ? remote['certreq'] as bool : true;
    final crl = revocation['crl'] is bool ? revocation['crl'] as bool : false;
    final ocsp =
        revocation['ocsp'] is bool ? revocation['ocsp'] as bool : false;
    final strict =
        revocation['strict'] is bool ? revocation['strict'] as bool : false;

    return Ikev2Profile(
      name: (decoded['name'] as String?) ?? gateway,
      gateway: gateway,
      type: (decoded['type'] as String?) ?? 'ikev2-eap',
      remoteId: remote['id'] as String?,
      port: _asInt(remote['port']),
      localId: local['id'] as String?,
      eapId: local['eap_id'] as String?,
      ikeProposal: decoded['ike-proposal'] as String?,
      espProposal: decoded['esp-proposal'] as String?,
      dnsServers: _stringList(decoded['dns-servers']),
      mtu: _asInt(decoded['mtu']),
      natKeepAlive: _asInt(decoded['nat-keepalive']),
      includedSubnets: _stringList(split['subnets']),
      excludedSubnets: _stringList(split['excluded']),
      certReq: certReq,
      disableCrl: !crl,
      disableOcsp: !ocsp,
      strictRevocation: strict,
    );
  }

  static int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }

  static List<String> _stringList(dynamic v) {
    if (v is List) return v.map((e) => e.toString()).toList();
    return const [];
  }
}
