import '../models/node.dart';

/// Parses the CSV payload returned in the FlowVPN `s` field.
///
/// Each line is `name,host,country[,latitude,longitude]`. Hosts are unique and
/// the country code is derived from the host exactly like the official app.
class FlowServerParser {
  FlowServerParser._();

  static List<VpnNode> parseCsv(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    final seen = <String>{};
    final nodes = <VpnNode>[];
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    for (final line in normalized.split('\n')) {
      final cols = line.split(',');
      if (cols.length < 2) continue;
      final name = cols[0].trim();
      final host = cols[1].trim();
      if (host.isEmpty || !seen.add(host.toLowerCase())) continue;
      final country = cols.length >= 3 ? cols[2].trim() : '';
      final code = deriveCountryCode(host);
      nodes.add(
        VpnNode(
          name: name.isEmpty ? host : name,
          host: host,
          country: country.isEmpty ? code : country,
          countryCode: code,
        ),
      );
    }
    return nodes;
  }

  /// Official derivation: >3 dot-separated parts -> second part, else first.
  static String deriveCountryCode(String host) {
    final parts = host.split('.');
    if (parts.isEmpty) return '';
    final derived = (parts.length > 3 ? parts[1] : parts[0]).toUpperCase();
    // Host labels use the everyday "UK" tag, while the flag table and the
    // country-name map are keyed by ISO-3166 "GB".
    if (derived == 'UK' || RegExp(r'^UK\d{1,2}$').hasMatch(derived)) {
      return 'GB';
    }
    return derived;
  }
}
