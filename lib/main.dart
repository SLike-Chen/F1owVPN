import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'providers/app_providers.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Cap decoded image memory so background RSS stays lean on Android.
  PaintingBinding.instance.imageCache.maximumSize = 80;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 24 * 1024 * 1024;
  // Read the saved appearance before the first frame so a dark-mode user does
  // not get a white flash while the app starts.
  var initialMode = ThemeMode.system;
  try {
    final raw = await StorageService().readPref(StorageService.kThemeMode);
    for (final mode in ThemeMode.values) {
      if (mode.name == raw) initialMode = mode;
    }
  } catch (_) {}
  runApp(
    ProviderScope(
      overrides: [initialThemeModeProvider.overrideWithValue(initialMode)],
      child: const F1owApp(),
    ),
  );
}
