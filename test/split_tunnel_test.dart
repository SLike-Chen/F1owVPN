import 'package:f1ow/backends/protocol_backends.dart';
import 'package:f1ow/providers/app_providers.dart';
import 'package:f1ow/views/settings/split_tunnel_page.dart';
import 'package:f1ow/widgets/ui_moments.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('mergeBypassPackages always keeps app id first and deduplicates', () {
    final merged = mergeBypassPackages(const <String>[
      'com.example.bank',
      '  ',
      OpenVPNBackend.appPackageId,
      'com.example.bank',
      ' com.example.chat ',
    ]);
    expect(merged, <String>[
      OpenVPNBackend.appPackageId,
      'com.example.bank',
      'com.example.chat',
    ]);
  });

  test('mergeBypassPackages keeps app id when extra is empty', () {
    expect(
      mergeBypassPackages(const <String>[]),
      <String>[OpenVPNBackend.appPackageId],
    );
  });

  test('BypassPackagesController toggles and clears cleanly without binding', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(bypassPackagesProvider.notifier);
    expect(container.read(bypassPackagesProvider), isEmpty);

    notifier.toggle('com.example.a');
    notifier.toggle(' com.example.b ');
    expect(
      container.read(bypassPackagesProvider),
      <String>{'com.example.a', 'com.example.b'},
    );

    notifier.toggle('com.example.a');
    expect(container.read(bypassPackagesProvider), <String>{'com.example.b'});

    notifier.clear();
    expect(container.read(bypassPackagesProvider), isEmpty);
  });

  testWidgets('SplitTunnelPage searches, filters system apps, and toggles', (
    tester,
  ) async {
    const mockApps = <InstalledApp>[
      InstalledApp(
        packageName: 'com.example.bank',
        label: 'Bank App',
        isSystem: false,
      ),
      InstalledApp(
        packageName: 'com.example.maps',
        label: 'Maps',
        isSystem: false,
      ),
      InstalledApp(
        packageName: 'com.android.settings',
        label: 'System Settings',
        isSystem: true,
      ),
    ];

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: SplitTunnelPage(loader: () async => mockApps),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // User apps visible, system app hidden by default.
    expect(find.text('Bank App'), findsOneWidget);
    expect(find.text('Maps'), findsOneWidget);
    expect(find.text('System Settings'), findsNothing);

    // Toggle system apps filter.
    await tester.tap(find.text('显示系统应用'));
    await tester.pumpAndSettle();
    expect(find.text('System Settings'), findsOneWidget);

    // Search filters list.
    await tester.enterText(find.byType(TextField), 'bank');
    await tester.pumpAndSettle();
    expect(find.text('Bank App'), findsOneWidget);
    expect(find.text('Maps'), findsNothing);

    // Toggle switch updates provider.
    await tester.tap(find.byType(InkSwitch).first);
    await tester.pumpAndSettle();
    expect(
      container.read(bypassPackagesProvider),
      <String>{'com.example.bank'},
    );
    expect(find.text('清空'), findsOneWidget);

    // Clear removes all bypass selections.
    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();
    expect(container.read(bypassPackagesProvider), isEmpty);
  });
}
