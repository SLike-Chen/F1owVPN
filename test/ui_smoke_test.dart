import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flowvpn/navigation/root_scaffold.dart';
import 'package:flowvpn/widgets/protocol_readiness.dart';

void main() {
  testWidgets('root scaffold renders dashboard and switches tabs', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: RootScaffold())));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('FlowVPN'), findsWidgets);
    expect(find.text('仪表盘'), findsWidgets);

    final nav = find.byType(NavigationBar);

    // switch to 节点
    await tester.tap(find.descendant(of: nav, matching: find.text('节点')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('搜索节点 / 国家 / 主机'), findsWidgets);

    // switch to 配置
    await tester.tap(find.descendant(of: nav, matching: find.text('配置')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('暂无配置'), findsWidgets);

    // switch to 日志
    await tester.tap(find.descendant(of: nav, matching: find.text('日志')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('暂无日志'), findsWidgets);
  });

  testWidgets('protocol readiness shows honest stages', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ProtocolReadiness())));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('实现阶段'), findsOneWidget);
    expect(find.textContaining('传输已实现'), findsWidgets);
    expect(find.textContaining('内核待接入'), findsWidgets);
  });
}

