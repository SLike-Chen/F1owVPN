import '../models/tunnel_config.dart';

/// Real, dependency-free parsers for the two config formats the project imports.
/// A Clash/Mihomo YAML subscription is intentionally NOT treated as a connectable
/// config (this project has no Clash core), matching the brief.

class ConfigParsers {
  /// Parse a WireGuard `.conf` ([Interface] + one or more [Peer]).
  static ConfigParseResult<WireGuardConfig> parseWireGuard(String raw) {
    final errors = <String>[];
    String section = '';
    String? privateKey;
    final addresses = <String>[];
    final dns = <String>[];

    final peersRaw = <Map<String, String>>[];
    Map<String, String>? currentPeer;

    for (final line0 in raw.split(RegExp(r'\r?\n'))) {
      final line = line0.trim();
      if (line.isEmpty || line.startsWith('#') || line.startsWith(';')) continue;
      final sec = RegExp(r'^\[(.+)\]$').firstMatch(line);
      if (sec != null) {
        section = sec.group(1)!.toLowerCase();
        if (section == 'peer') {
          currentPeer = <String, String>{};
          peersRaw.add(currentPeer);
        }
        continue;
      }
      final eq = line.indexOf('=');
      if (eq < 0) continue;
      final key = line.substring(0, eq).trim().toLowerCase();
      final value = line.substring(eq + 1).trim();
      if (section == 'interface') {
        switch (key) {
          case 'privatekey':
            privateKey = value;
            break;
          case 'address':
            addresses.addAll(value.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty));
            break;
          case 'dns':
            dns.addAll(value.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty));
            break;
        }
      } else if (section == 'peer' && currentPeer != null) {
        currentPeer[key] = value;
      }
    }

    final peers = <WireGuardPeer>[];
    for (final p in peersRaw) {
      final pub = p['publickey'];
      final endpoint = p['endpoint'];
      if (pub == null || pub.isEmpty) {
        errors.add('Peer 缺少 PublicKey');
        continue;
      }
      if (endpoint == null || endpoint.isEmpty) {
        errors.add('Peer 缺少 Endpoint');
        continue;
      }
      final hostPort = _splitHostPort(endpoint, defaultPort: 51820);
      if (hostPort == null) {
        errors.add('Peer Endpoint 非法: $endpoint');
        continue;
      }
      peers.add(WireGuardPeer(
        publicKey: pub,
        presharedKey: p['presharedkey'],
        endpointHost: hostPort.$1,
        endpointPort: hostPort.$2,
        allowedIPs: (p['allowedips'] ?? '')
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        persistentKeepalive: int.tryParse(p['persistentkeepalive'] ?? ''),
      ));
    }

    if (privateKey == null || privateKey.isEmpty) errors.add('[Interface] 缺少 PrivateKey');
    if (peers.isEmpty) errors.add('至少需要一个有效的 [Peer]');

    if (errors.isNotEmpty) return ConfigParseResult<WireGuardConfig>(null, errors);
    return ConfigParseResult<WireGuardConfig>(
      WireGuardConfig(privateKey: privateKey!, addresses: addresses, dns: dns, peers: peers),
      const [],
    );
  }

  /// Parse an OpenVPN `.ovpn` file (enough to validate and describe it).
  static ConfigParseResult<OpenVpnConfig> parseOpenVpn(String raw) {
    final errors = <String>[];
    final remotes = <OpenVpnRemote>[];
    String dev = 'tun';
    String proto = 'udp';
    bool authUserPass = false;
    bool hasCa = false, hasCert = false, hasKey = false;
    String? cipher;
    String? block;

    for (final line0 in raw.split(RegExp(r'\r?\n'))) {
      final line = line0.trim();
      if (line.isEmpty) continue;
      // track inline blocks
      final open = RegExp(r'^<(\w+)>$').firstMatch(line);
      if (open != null) {
        block = open.group(1)!.toLowerCase();
        if (block == 'ca') hasCa = true;
        if (block == 'cert') hasCert = true;
        if (block == 'key') hasKey = true;
        continue;
      }
      if (RegExp(r'^</\w+>$').hasMatch(line)) {
        block = null;
        continue;
      }
      if (block != null) continue;
      if (line.startsWith('#') || line.startsWith(';')) continue;

      final parts = line.split(RegExp(r'\s+'));
      switch (parts.first.toLowerCase()) {
        case 'remote':
          if (parts.length >= 2) {
            final host = parts[1];
            final port = parts.length >= 3 ? (int.tryParse(parts[2]) ?? 1194) : 1194;
            final rproto = parts.length >= 4 ? parts[3] : proto;
            remotes.add(OpenVpnRemote(host, port, rproto));
          }
          break;
        case 'dev':
          if (parts.length >= 2) dev = parts[1];
          break;
        case 'proto':
          if (parts.length >= 2) proto = parts[1];
          break;
        case 'auth-user-pass':
          authUserPass = true;
          break;
        case 'cipher':
          if (parts.length >= 2) cipher = parts[1];
          break;
      }
    }

    if (remotes.isEmpty) errors.add('缺少 remote 服务器');
    if (!hasCa) errors.add('缺少 CA 证书（<ca> 内联或外部引用需另行解析）');

    if (errors.isNotEmpty) return ConfigParseResult<OpenVpnConfig>(null, errors);
    return ConfigParseResult<OpenVpnConfig>(
      OpenVpnConfig(
        remotes: remotes,
        dev: dev,
        proto: proto,
        authUserPass: authUserPass,
        hasInlineCa: hasCa,
        hasInlineCert: hasCert,
        hasInlineKey: hasKey,
        cipher: cipher,
        raw: raw,
      ),
      const [],
    );
  }

  static (String, int)? _splitHostPort(String endpoint, {int defaultPort = 0}) {
    // IPv6 in brackets: [::1]:51820
    final v6 = RegExp(r'^\[([^\]]+)\]:(\d+)$').firstMatch(endpoint);
    if (v6 != null) return (v6.group(1)!, int.parse(v6.group(2)!));
    final idx = endpoint.lastIndexOf(':');
    if (idx <= 0) {
      return defaultPort > 0 ? (endpoint, defaultPort) : null;
    }
    final host = endpoint.substring(0, idx);
    final port = int.tryParse(endpoint.substring(idx + 1));
    if (port == null) return defaultPort > 0 ? (host, defaultPort) : null;
    return (host, port);
  }
}
