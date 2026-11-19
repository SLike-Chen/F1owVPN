import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('StorageService saves/reads credentials and prefs via secure channel', () async {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    final store = <String, String>{};
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final a = (call.arguments as Map?) ?? const {};
      switch (call.method) {
        case 'write':
          store[a['key'] as String] = a['value'] as String;
          return null;
        case 'read':
          return store[a['key']];
        case 'containsKey':
          return store.containsKey(a['key']);
        case 'delete':
          store.remove(a['key']);
          return null;
        case 'readAll':
          return Map<String, String>.from(store);
        case 'deleteAll':
          store.clear();
          return null;
        default:
          return null;
      }
    });

    final s = StorageService();
    await s.saveCredentials('user@example.com', 'secret');
    expect(await s.readUsername(), 'user@example.com');
    expect(await s.readPassword(), 'secret');

    await s.savePref(StorageService.kSshPort, '2222');
    await s.savePref(StorageService.kTlsTunnelHost, 'ts.example.com');
    expect(await s.readPref(StorageService.kSshPort), '2222');
    expect(await s.readPref(StorageService.kTlsTunnelHost), 'ts.example.com');

    await s.clearCredentials();
    expect(await s.readUsername(), isNull);

    messenger.setMockMethodCallHandler(channel, null);
  });
}
