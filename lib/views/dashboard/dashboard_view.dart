import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/connection_state.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../widgets/connect_button.dart';
import '../../widgets/current_node_card.dart';
import '../../widgets/protocol_readiness.dart';
import '../../widgets/speed_indicator.dart';
import '../settings/settings_view.dart';

class DashboardView extends ConsumerWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final snapshot = ref.watch(connectionProvider);
    final protocol = ref.watch(protocolProvider);
    final node = ref.watch(selectedNodeProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary]),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.waves_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FlowVPN', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                Text('独立协议内核 · 复刻 FlClash 视觉', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const Spacer(),
            IconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsView()),
              ),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Center(
          child: Column(
            children: [
              Text(
                snapshot.labelZh,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: snapshot.status == ConnectionStatus.unverified
                          ? const Color(0xFFFFB300)
                          : scheme.onSurface,
                    ),
              ),
              if (snapshot.message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 24, right: 24),
                  child: Text(snapshot.message,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Center(child: ConnectButton()),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: SpeedIndicator(
              uploadBytesPerSec: snapshot.uploadBytesPerSec,
              downloadBytesPerSec: snapshot.downloadBytesPerSec,
              duration: snapshot.duration,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _ProtocolCard(protocol: protocol),
        const SizedBox(height: 12),
        CurrentNodeCard(
          node: node,
          protocol: protocol,
          statusLabel: snapshot.labelZh,
          onTap: () => ref.read(tabIndexProvider.notifier).set(1),
        ),
        const SizedBox(height: 12),
        const ProtocolReadiness(),
        const SizedBox(height: 12),
        Text(
          '提示：本构建为协议调查后的工程骨架，原生隧道尚未全部接入，所有协议入口按「未验证」标注，绝不伪造连接成功。',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline),
        ),
      ],
    );
  }
}

class _ProtocolCard extends ConsumerWidget {
  final ProtocolType protocol;
  const _ProtocolCard({required this.protocol});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(kRadius),
        onTap: () => _pick(context, ref),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(protocol.icon, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('连接协议', style: Theme.of(context).textTheme.bodySmall),
                    Text(protocol.label,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (protocol.verified ? const Color(0xFF4CAF50) : const Color(0xFFFFB300))
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(protocol.verified ? '已验证' : '未验证',
                    style: TextStyle(
                        fontSize: 11,
                        color: protocol.verified ? const Color(0xFF4CAF50) : const Color(0xFFFFB300))),
              ),
              const SizedBox(width: 4),
              Icon(Icons.expand_more_rounded, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }

  void _pick(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('选择协议', style: Theme.of(ctx).textTheme.titleMedium),
              ),
              for (final p in ProtocolType.values)
                ListTile(
                  leading: Icon(p.icon),
                  title: Text(p.label),
                  subtitle: Text(p.subtitle),
                  trailing: p == protocol ? const Icon(Icons.check_circle, color: Colors.green) : null,
                  onTap: () {
                    ref.read(protocolProvider.notifier).set(p);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
