import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:f1ow/navigation/root_scaffold.dart';
import 'package:f1ow/providers/ip_providers.dart';
import 'package:f1ow/widgets/protocol_readiness.dart';

void main() {
  testWidgets('root scaffold renders dashboard and switches tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ipProbeEnabledProvider.overrideWithValue(false)],
        child: const MaterialApp(home: RootScaffold()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('仪表盘'), findsNWidgets(2));
    expect(find.text('IP 纯净度'), findsNothing);
    expect(find.text('首页'), findsNothing);

    // switch to 节点
    await tester.tap(find.text('节点').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('搜索节点'), findsWidgets);
    expect(find.text('节点列表'), findsWidgets);

    // 配置 and 日志 moved into 设置. The page is longer than a phone screen
    // now, so give the test a tall viewport instead of scrolling.
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.tap(find.text('设置').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('账户'), findsWidgets);
    expect(find.text('测速范围'), findsOneWidget);
    expect(find.text('一键测速的检测范围'), findsOneWidget);
    expect(find.text('配置'), findsWidgets);
    expect(find.text('日志'), findsWidgets);
    expect(find.text('主题'), findsWidgets);
  });

  testWidgets('protocol readiness shows implemented and pending engines', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ProtocolReadiness())),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('实现阶段'), findsOneWidget);
    expect(find.textContaining('已接入'), findsWidgets);
    expect(find.textContaining('暂不开放'), findsOneWidget);
  });
}
