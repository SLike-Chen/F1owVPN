import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flowvpn/navigation/root_scaffold.dart';
import 'package:flowvpn/widgets/protocol_readiness.dart';

void main() {
  testWidgets('root scaffold renders dashboard and switches tabs', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: RootScaffold())));
    await tester.pumpAndSettle();

    expect(find.text('FlowVPN'), findsWidgets);
    expect(find.text('仪表盘'), findsWidgets);

    // switch to 节点
    await tester.tap(find.text('节点'));
    await tester.pumpAndSettle();
    expect(find.text('搜索节点 / 国家 / Host'), findsWidgets);

    // switch to 配置
    await tester.tap(find.text('配置'));
    await tester.pumpAndSettle();
    expect(find.text('暂无配置'), findsWidgets);

    // switch to 日志
    await tester.tap(find.text('日志'));
    await tester.pumpAndSettle();
    expect(find.text('暂无日志'), findsWidgets);
  });

  testWidgets('protocol readiness shows honest stages', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ProtocolReadiness())));
    await tester.pumpAndSettle();
    expect(find.textContaining('实现阶段'), findsOneWidget);
    expect(find.textContaining('传输已实现'), findsWidgets);
    expect(find.textContaining('内核待接入'), findsWidgets);
  });
}

