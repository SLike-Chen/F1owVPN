import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
  static const _kThemeMode = 'pref.themeMode';
  static const _kThemePreset = 'pref.themePreset';
  static const _kDynamic = 'pref.dynamicColor';

  // Tunnel-parameter preference keys (optional overrides for TLS/SSH modes).
  static const kTlsTunnelHost = 'pref.tlsTunnelHost';
  static const kTlsTunnelSni = 'pref.tlsTunnelSni';
  static const kSshPort = 'pref.sshPort';
  static const kSshTargetPort = 'pref.sshTargetPort';
  static const kSelectedNodeHost = 'pref.selectedNodeHost';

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

  Future<void> clearCredentials() async {
    await _storage.delete(key: _kUser);
    await _storage.delete(key: _kPass);
    await _storage.delete(key: _kVpnPass);
  }

  Future<void> saveServersCsv(String csv) =>
      _storage.write(key: _kServers, value: csv);

  Future<String?> readServersCsv() => _storage.read(key: _kServers);

  Future<void> clearSession() async {
    await _storage.delete(key: _kUser);
    await _storage.delete(key: _kPass);
    await _storage.delete(key: _kVpnPass);
    await _storage.delete(key: _kServers);
  }

  Future<void> savePref(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<String?> readPref(String key) => _storage.read(key: key);

  // Named helpers for theme prefs (kept simple; not critical to lifecycle).
  Future<void> saveTheme({required int mode, required int preset, required bool dynamic}) async {
    await _storage.write(key: _kThemeMode, value: '$mode');
    await _storage.write(key: _kThemePreset, value: '$preset');
    await _storage.write(key: _kDynamic, value: '$dynamic');
  }

  Future<({int mode, int preset, bool dynamic})> readTheme() async {
    final mode = int.tryParse(await _storage.read(key: _kThemeMode) ?? '0') ?? 0;
    final preset = int.tryParse(await _storage.read(key: _kThemePreset) ?? '0') ?? 0;
    final dynamic = (await _storage.read(key: _kDynamic) ?? 'true') == 'true';
    return (mode: mode, preset: preset, dynamic: dynamic);
  }
}
