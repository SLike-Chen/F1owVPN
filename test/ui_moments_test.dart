import 'package:f1ow/widgets/ui_moments.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('InkSwitch toggles value on tap', (tester) async {
    var value = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => InkSwitch(
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(InkSwitch));
    await tester.pumpAndSettle();
    expect(value, isTrue);

    await tester.tap(find.byType(InkSwitch));
    await tester.pumpAndSettle();
    expect(value, isFalse);
  });

  testWidgets('OdometerText renders and animates updated digits', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OdometerText(text: '12.3', style: TextStyle(fontSize: 24)),
        ),
      ),
    );
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('.'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OdometerText(text: '45.6', style: TextStyle(fontSize: 24)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('4'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
  });

  testWidgets('LevelBars and SignalReturnLoader render without error', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              LevelBars(active: false, level: 0),
              LevelBars(active: true, level: 0.7),
              SignalReturnLoader(width: 24, height: 10),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(LevelBars), findsNWidgets(2));
    expect(find.byType(SignalReturnLoader), findsOneWidget);
  });

  testWidgets('InlineCopyButton switches to copied label cleanly', (
    tester,
  ) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>?;
          copiedText = args?['text']?.toString();
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InlineCopyButton(
            textToCopy: '1.2.3.4',
            label: '复制',
            copiedLabel: '已复制',
          ),
        ),
      ),
    );
    expect(find.text('复制'), findsOneWidget);
    await tester.tap(find.byType(InlineCopyButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(copiedText, '1.2.3.4');
    expect(find.text('已复制'), findsOneWidget);
    // Advance past reset timer so no pending timer remains.
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('复制'), findsOneWidget);
  });

  testWidgets('HoldToConfirmButton triggers only after full hold', (
    tester,
  ) async {
    var confirmed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HoldToConfirmButton(
            label: '长按确认',
            holdDuration: const Duration(milliseconds: 300),
            onConfirmed: () => confirmed = true,
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(HoldToConfirmButton)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 250));
    expect(confirmed, isFalse);

    final fullGesture = await tester.startGesture(
      tester.getCenter(find.byType(HoldToConfirmButton)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await fullGesture.up();
    expect(confirmed, isTrue);
  });

  testWidgets('SwipeToConfirmBar requires dragging near end', (tester) async {
    var confirmed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: SwipeToConfirmBar(
              label: '向右滑动',
              onConfirmed: () => confirmed = true,
            ),
          ),
        ),
      ),
    );

    final thumb = find.byIcon(Icons.arrow_forward_rounded);
    await tester.drag(thumb, const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 250));
    expect(confirmed, isFalse);

    await tester.drag(thumb, const Offset(700, 0));
    await tester.pump(const Duration(milliseconds: 250));
    expect(confirmed, isTrue);
  });

  testWidgets('PlanPickerCard displays check badge only when selected', (
    tester,
  ) async {
    var selected = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PlanPickerCard(
              selected: selected,
              onTap: () => setState(() => selected = !selected),
              child: const Text('TLS HTTPS'),
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    await tester.tap(find.text('TLS HTTPS'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('NodeNameLabel replaces trailing 🆕 emoji with NEW badge', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NodeNameLabel('香港 2 🆕'),
        ),
      ),
    );
    expect(find.text('香港 2'), findsOneWidget);
    expect(find.text('NEW'), findsOneWidget);
    expect(find.textContaining('🆕'), findsNothing);
  });
}
