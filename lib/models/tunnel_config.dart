/// Typed configuration models for the independent client.
/// These are filled by the Dart parsers in `services/config_parsers.dart`.
library;

class WireGuardPeer {
  final String publicKey;
  final String? presharedKey;
  final String endpointHost;
  final int endpointPort;
  final List<String> allowedIPs;
  final int? persistentKeepalive;

  const WireGuardPeer({
    required this.publicKey,
    required this.endpointHost,
    required this.endpointPort,
    required this.allowedIPs,
    this.presharedKey,
    this.persistentKeepalive,
  });
}

class WireGuardConfig {
  final String privateKey;
  final List<String> addresses;
  final List<String> dns;
  final List<WireGuardPeer> peers;

  const WireGuardConfig({
    required this.privateKey,
    required this.addresses,
    required this.dns,
    required this.peers,
  });

  String get primaryEndpoint =>
      peers.isEmpty ? '' : '${peers.first.endpointHost}:${peers.first.endpointPort}';
}

class OpenVpnRemote {
  final String host;
  final int port;
  final String proto; // tcp / udp / tcp-client ...
  const OpenVpnRemote(this.host, this.port, this.proto);

  @override
  String toString() => '$host:$port ($proto)';
}

class OpenVpnConfig {
  final List<OpenVpnRemote> remotes;
  final String dev;
  final String proto;
  final bool authUserPass;
  final bool hasInlineCa;
  final bool hasInlineCert;
  final bool hasInlineKey;
  final String? cipher;
  final String? raw;

  const OpenVpnConfig({
    required this.remotes,
    required this.dev,
    required this.proto,
    required this.authUserPass,
    required this.hasInlineCa,
    required this.hasInlineCert,
    required this.hasInlineKey,
    this.cipher,
    this.raw,
  });

  OpenVpnRemote? get primaryRemote => remotes.isEmpty ? null : remotes.first;
}

class ConfigParseResult<T> {
  final T? value;
  final List<String> errors;
  const ConfigParseResult(this.value, this.errors);

  bool get ok => value != null && errors.isEmpty;
}
