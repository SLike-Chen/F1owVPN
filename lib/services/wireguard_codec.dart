import '../models/tunnel_config.dart';

/// Serialises a parsed [WireGuardConfig] back to:
///  * `.conf` (INI) form — for display/export (private key can be masked by caller)
///  * `wg setconf` / UAPI form — the format the WireGuard GoBackend accepts.
class WireGuardCodec {
  static String toConf(
    WireGuardConfig c, {
    bool maskPrivateKey = false,
    String? excludePackage,
  }) {
    final b = StringBuffer()
      ..writeln('[Interface]')
      ..writeln('PrivateKey = ${maskPrivateKey ? '***' : c.privateKey}');
    if (c.addresses.isNotEmpty) b.writeln('Address = ${c.addresses.join(', ')}');
    if (c.dns.isNotEmpty) b.writeln('DNS = ${c.dns.join(', ')}');
    if (excludePackage != null && excludePackage.trim().isNotEmpty) {
      b.writeln('ExcludedApplications = ${excludePackage.trim()}');
    }
    for (final p in c.peers) {
      b
        ..writeln()
        ..writeln('[Peer]')
        ..writeln('PublicKey = ${p.publicKey}');
      if (p.presharedKey != null && p.presharedKey!.isNotEmpty) {
        b.writeln('PresharedKey = ${p.presharedKey}');
      }
      b.writeln('Endpoint = ${p.endpointHost}:${p.endpointPort}');
      if (p.allowedIPs.isNotEmpty) b.writeln('AllowedIPs = ${p.allowedIPs.join(', ')}');
      if (p.persistentKeepalive != null) {
        b.writeln('PersistentKeepalive = ${p.persistentKeepalive}');
      }
    }
    return b.toString();
  }

  /// WireGuard `wg setconf` / UAPI text (base64 keys, blank line between peers).
  static String toUapi(WireGuardConfig c) {
    final b = StringBuffer()
      ..writeln('private_key=${c.privateKey}')
      ..writeln('replace_peers=true');
    for (final p in c.peers) {
      b.writeln();
      b.writeln('public_key=${p.publicKey}');
      if (p.presharedKey != null && p.presharedKey!.isNotEmpty) {
        b.writeln('preshared_key=${p.presharedKey}');
      }
      b.writeln('endpoint=${p.endpointHost}:${p.endpointPort}');
      if (p.persistentKeepalive != null) {
        b.writeln('persistent_keepalive_interval=${p.persistentKeepalive}');
      }
      for (final ip in p.allowedIPs) {
        b.writeln('allowed_ip=$ip');
      }
      b.writeln('replace_allowed_ips=true');
    }
    return b.toString();
  }
}
