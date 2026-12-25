import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'flow_portal.dart';

/// Secure storage for FlowVPN credentials and sensitive materials.
/// Account/PSK/private keys are NEVER hard-coded and never logged.
class StorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  static const _kUser = 'flow.username';
  static const _kPass = 'flow.password';
  static const _kVpnPass = 'flow.vpnPassword';
  static const _kServers = 'flow.serversCsv';
  static const _kWgPrivateKey = 'flow.wgPrivateKey';
  static const _kWgAddress = 'flow.wgAddress';
  static const _kWgPeerPublicKey = 'flow.wgPeerPublicKey';
  static const _kWgDns = 'flow.wgDns';
  static const _kWgPort = 'flow.wgPort';
  static const _kWgKeepalive = 'flow.wgKeepalive';

  // Tunnel-parameter preference keys (optional overrides for TLS/SSH modes).
  static const kTlsTunnelHost = 'pref.tlsTunnelHost';
  static const kTlsTunnelSni = 'pref.tlsTunnelSni';
  static const kSshPort = 'pref.sshPort';
  static const kSshTargetPort = 'pref.sshTargetPort';
  static const kSelectedNodeHost = 'pref.selectedNodeHost';
  static const kThemeMode = 'pref.themeMode';
  static const kFavorites = 'pref.favorites';
  static const kNodeOrder = 'pref.nodeOrder';
  static const kProbeScope = 'pref.probeScope';
  static const kAvatarPath = 'pref.avatarPath';
  static const kDefaultProtocol = 'pref.defaultProtocol';
  static const kBypassPackages = 'pref.bypassPackages';
  static const kConfirmDisconnect = 'pref.confirmDisconnect';

  Future<void> saveCredentials(String username, String password) async {
    await _storage.write(key: _kUser, value: username);
    await _storage.write(key: _kPass, value: password);
  }

  Future<String?> readUsername() => _storage.read(key: _kUser);

  Future<String?> readPassword() => _storage.read(key: _kPass);

  /// The VPN password returned by login.php (`pe`); it is not the account
  /// password and is only used by the tunnel.
  Future<void> saveVpnPassword(String password) =>
      _storage.write(key: _kVpnPass, value: password);

  Future<String?> readVpnPassword() => _storage.read(key: _kVpnPass);

  Future<void> clearVpnPassword() => _storage.delete(key: _kVpnPass);

  Future<void> saveWireGuardAccount(WireGuardAccountConfig config) async {
    await _storage.write(key: _kWgPrivateKey, value: config.privateKey);
    await _storage.write(
      key: _kWgAddress,
      value: WireGuardAccountConfig.normalizeAddress(config.address),
    );
    await _storage.write(key: _kWgPeerPublicKey, value: config.peerPublicKey);
    await _storage.write(key: _kWgDns, value: config.dns);
    await _storage.write(key: _kWgPort, value: '${config.endpointPort}');
    await _storage.write(
      key: _kWgKeepalive,
      value: '${config.persistentKeepalive}',
    );
  }

  Future<WireGuardAccountConfig?> readWireGuardAccount() async {
    final priv = await _storage.read(key: _kWgPrivateKey);
    final addr = await _storage.read(key: _kWgAddress);
    if (priv == null || priv.isEmpty || addr == null || addr.isEmpty) {
      return null;
    }
    final peerPub = await _storage.read(key: _kWgPeerPublicKey);
    final dns = await _storage.read(key: _kWgDns);
    final port = int.tryParse(await _storage.read(key: _kWgPort) ?? '');
    final keepalive = int.tryParse(
      await _storage.read(key: _kWgKeepalive) ?? '',
    );
    return WireGuardAccountConfig(
      privateKey: priv,
      address: WireGuardAccountConfig.normalizeAddress(addr),
      peerPublicKey: (peerPub != null && peerPub.isNotEmpty)
          ? peerPub
          : WireGuardAccountConfig.defaultPeerPublicKey,
      dns: (dns != null && dns.isNotEmpty)
          ? dns
          : WireGuardAccountConfig.defaultDns,
      endpointPort: (port != null && port > 0)
          ? port
          : WireGuardAccountConfig.defaultEndpointPort,
      persistentKeepalive: (keepalive != null && keepalive > 0)
          ? keepalive
          : WireGuardAccountConfig.defaultPersistentKeepalive,
    );
  }

  Future<void> clearWireGuardAccount() async {
    await _storage.delete(key: _kWgPrivateKey);
    await _storage.delete(key: _kWgAddress);
    await _storage.delete(key: _kWgPeerPublicKey);
    await _storage.delete(key: _kWgDns);
    await _storage.delete(key: _kWgPort);
    await _storage.delete(key: _kWgKeepalive);
  }

  Future<void> clearCredentials() async {
    await _storage.delete(key: _kUser);
    await _storage.delete(key: _kPass);
    await _storage.delete(key: _kVpnPass);
    await clearWireGuardAccount();
  }

  Future<void> saveServersCsv(String csv) =>
      _storage.write(key: _kServers, value: csv);

  Future<String?> readServersCsv() => _storage.read(key: _kServers);

  Future<void> clearSession() async {
    await _storage.delete(key: _kUser);
    await _storage.delete(key: _kPass);
    await _storage.delete(key: _kVpnPass);
    await clearWireGuardAccount();
    await _storage.delete(key: _kServers);
  }

  Future<void> savePref(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<String?> readPref(String key) => _storage.read(key: key);

  Future<void> deletePref(String key) => _storage.delete(key: key);

}
