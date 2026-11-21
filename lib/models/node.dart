/// A selectable VPN node/server. Mirrors the fields the official app derives
/// from getServers.php CSV (name,host,country) plus local latency/state.
class VpnNode {
  final String name;
  final String host;
  final String country;
  final String countryCode;
  final int? latencyMs;
  final bool favorite;

  const VpnNode({
    required this.name,
    required this.host,
    required this.country,
    required this.countryCode,
    this.latencyMs,
    this.favorite = false,
  });

  VpnNode copyWith({int? latencyMs, bool? favorite}) => VpnNode(
        name: name,
        host: host,
        country: country,
        countryCode: countryCode,
        latencyMs: latencyMs ?? this.latencyMs,
        favorite: favorite ?? this.favorite,
      );

  /// Flag asset name follows the official convention: country with spaces -> '-'.
  String get flagAsset => '${country.trim().replaceAll(' ', '-')}.png';

  bool get measured => latencyMs != null;

  /// Delay colour buckets (green / amber / red / grey).
  DelayBucket get bucket {
    final l = latencyMs;
    if (l == null || l < 0) return DelayBucket.unknown;
    if (l < 120) return DelayBucket.low;
    if (l < 260) return DelayBucket.medium;
    return DelayBucket.high;
  }
}

enum DelayBucket { low, medium, high, unknown }
