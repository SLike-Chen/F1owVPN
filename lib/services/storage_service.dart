import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure storage for FlowVPN credentials and sensitive materials.
/// Account/PSK/private keys are NEVER hard-coded and never logged.
class StorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  static const _kUser = 'flow.username';
  static const _kPass = 'flow.password';
  static const _kThemeMode = 'pref.themeMode';
  static const _kThemePreset = 'pref.themePreset';
  static const _kDynamic = 'pref.dynamicColor';

  // Tunnel-parameter preference keys (optional overrides for TLS/SSH modes).
  static const kTlsTunnelHost = 'pref.tlsTunnelHost';
  static const kTlsTunnelSni = 'pref.tlsTunnelSni';
  static const kSshPort = 'pref.sshPort';
  static const kSshTargetPort = 'pref.sshTargetPort';

  Future<void> saveCredentials(String username, String password) async {
    await _storage.write(key: _kUser, value: username);
    await _storage.write(key: _kPass, value: password);
  }

  Future<String?> readUsername() => _storage.read(key: _kUser);

  Future<String?> readPassword() => _storage.read(key: _kPass);

  Future<void> clearCredentials() async {
    await _storage.delete(key: _kUser);
    await _storage.delete(key: _kPass);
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
