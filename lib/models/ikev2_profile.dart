/// IKEv2/strongSwan profile parsed from the `ss.php` JSON that the official
/// app downloads (see docs/protocol-notes.md §4.3). Kept as a plain model so the
/// native layer can translate it into an android.net.vpn.Ikev2VpnProfile or a
/// strongSwan settings string.
class Ikev2Profile {
  final String name;
  final String gateway; // remote.addr
  final String? remoteId; // remote.id
  final String type; // ikev2-eap / ikev2-cert / ...
  final int? port;
  final String? localId; // local.id
  final String? eapId; // local.eap_id
  final String? ikeProposal;
  final String? espProposal;
  final List<String> dnsServers;
  final int? mtu;
  final int? natKeepAlive;
  final List<String> includedSubnets;
  final List<String> excludedSubnets;
  final bool certReq;
  final bool disableCrl;
  final bool disableOcsp;
  final bool strictRevocation;

  const Ikev2Profile({
    required this.name,
    required this.gateway,
    required this.type,
    this.remoteId,
    this.port,
    this.localId,
    this.eapId,
    this.ikeProposal,
    this.espProposal,
    this.dnsServers = const [],
    this.mtu,
    this.natKeepAlive,
    this.includedSubnets = const [],
    this.excludedSubnets = const [],
    this.certReq = true,
    this.disableCrl = true,
    this.disableOcsp = true,
    this.strictRevocation = false,
  });

  /// Server identity for strongSwan / Android's Ikev2VpnProfile. `ss.php`
  /// consistently returns `remote.id = flow.host`; fall back to the gateway
  /// only when the server omits it.
  String get serverIdentity =>
      (remoteId != null && remoteId!.isNotEmpty) ? remoteId! : gateway;

  /// Produce the strongSwan `connection.*` / `global.*` settings map the same
  /// way CharonVpnService does when it serialises a profile.
  Map<String, String> toCharonSettings({required String username, required String password}) {
    final m = <String, String>{
      'connection.type': type,
      'connection.server': gateway,
      'connection.username': eapId ?? username,
      'connection.password': password,
      'connection.server_identity': serverIdentity,
      'connection.certreq': '$certReq',
      'global.crl': '${!disableCrl}',
      'global.ocsp': '${!disableOcsp}',
      'connection.strict_revocation': '$strictRevocation',
    };
    if (port != null) m['connection.port'] = '$port';
    if (remoteId != null && remoteId!.isNotEmpty) m['connection.remote_id'] = remoteId!;
    if (localId != null && localId!.isNotEmpty) m['connection.local_id'] = localId!;
    if (ikeProposal != null && ikeProposal!.isNotEmpty) m['connection.ike_proposal'] = ikeProposal!;
    if (espProposal != null && espProposal!.isNotEmpty) m['connection.esp_proposal'] = espProposal!;
    if (mtu != null) m['global.mtu'] = '$mtu';
    if (natKeepAlive != null) m['global.nat_keepalive'] = '$natKeepAlive';
    return m;
  }

  /// Parameters for an Android `Ikev2VpnProfile.Builder(serverAddr, identity)`
  /// plus `setAuthUsernamePassword`. Sent over the native MethodChannel so the
  /// Kotlin side can build the system profile on API 30+.
  Map<String, dynamic> toSystemProfileMap({required String username, required String password}) {
    return {
      'server': gateway,
      'identity': serverIdentity,
      'username': eapId ?? username,
      'password': password,
      'dnsServers': dnsServers,
      'mtu': mtu,
      'ikeProposal': ikeProposal,
      'espProposal': espProposal,
    };
  }
}
