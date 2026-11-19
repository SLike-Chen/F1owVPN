import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/connection_state.dart';
import '../../models/node.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../providers/credential_providers.dart';
import '../../providers/session_providers.dart';
import '../../widgets/connect_button.dart';
import '../../widgets/current_node_card.dart';
import '../../widgets/speed_indicator.dart';
import '../onboarding/vpn_unlock_sheet.dart';
import '../settings/settings_view.dart';

class DashboardView extends ConsumerWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final snapshot = ref.watch(connectionProvider);
    final protocol = ref.watch(protocolProvider);
    final node = ref.watch(selectedNodeProvider);
    final session = ref.watch(sessionProvider);
    final credential = ref.watch(vpnCredentialProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1040 : 620),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                wide ? 28 : 20,
                18,
                wide ? 28 : 20,
                28,
              ),
              children: [
                _Header(email: session.email, usingCache: session.usingCache),
                if (!credential.loading && !credential.hasPassword) ...[
                  const SizedBox(height: 14),
                  _UnlockBanner(
                    onTap: () => showVpnUnlockSheet(context),
                  ),
                ],
                SizedBox(height: wide ? 26 : 18),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: _HeroColumn(snapshot: snapshot)),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 4,
                        child: _SideColumn(
                          snapshot: snapshot,
                          protocol: protocol,
                          node: node,
                        ),
                      ),
                    ],
                  )
                else ...[
                  _HeroColumn(snapshot: snapshot),
                  const SizedBox(height: 18),
                  _SideColumn(
                    snapshot: snapshot,
                    protocol: protocol,
                    node: node,
                  ),
                ],
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    session.usingCache
                        ? '当前显示本地缓存节点，联网后会自动刷新'
                        : '节点由 FlowVPN 账号实时下发',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.outline,
                        ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UnlockBanner extends StatelessWidget {
  const _UnlockBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - value)),
          child: child,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(kRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(kRadius),
          child: Ink(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kRadius),
              gradient: LinearGradient(
                colors: [
                  scheme.primary.withValues(alpha: 0.16),
                  scheme.tertiary.withValues(alpha: 0.10),
                ],
              ),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.24),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.primary.withValues(alpha: 0.16),
                  ),
                  child: Icon(Icons.key_rounded, color: scheme.primary, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '最后一步：完成一次验证',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '选一张图片即可自动获取连接密码，之后一键连接',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: scheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.email, required this.usingCache});

  final String email;
  final bool usingCache;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = email.trim().isEmpty ? 'F' : email.trim()[0].toUpperCase();
    final showInitial = RegExp('[A-Za-z]').hasMatch(initial);
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary]),
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.waves_rounded, color: Colors.white, size: 25),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FlowVPN',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.2,
                    ),
              ),
              if (email.isNotEmpty)
                Text(
                  usingCache ? '$email · 离线缓存' : email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
            ],
          ),
        ),
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primaryContainer,
          ),
          alignment: Alignment.center,
          child: showInitial
              ? Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: scheme.onPrimaryContainer,
                  ),
                )
              : Icon(Icons.person_rounded, color: scheme.onPrimaryContainer, size: 20),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: '设置',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsView()),
          ),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    );
  }
}

class _HeroColumn extends StatelessWidget {
  const _HeroColumn({required this.snapshot});

  final ConnectionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = switch (snapshot.status) {
      ConnectionStatus.connected => const Color(0xFF43A047),
      ConnectionStatus.error => scheme.error,
      ConnectionStatus.unverified => const Color(0xFFF9A825),
      _ => scheme.onSurface,
    };
    return Column(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.12),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: Text(
            snapshot.labelZh,
            key: ValueKey(snapshot.status),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: statusColor,
                  letterSpacing: 0.5,
                ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: snapshot.message.isEmpty
              ? const SizedBox(height: 10)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  child: Text(
                    snapshot.message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
        ),
        const SizedBox(height: 6),
        const Center(child: ConnectButton()),
        const SizedBox(height: 14),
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
      ],
    );
  }
}

class _SideColumn extends ConsumerWidget {
  const _SideColumn({
    required this.snapshot,
    required this.protocol,
    required this.node,
  });

  final ConnectionSnapshot snapshot;
  final ProtocolType protocol;
  final VpnNode? node;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        _ProtocolCard(protocol: protocol),
        const SizedBox(height: 12),
        CurrentNodeCard(
          node: node,
          protocol: protocol,
          statusLabel: snapshot.labelZh,
          onTap: () => ref.read(tabIndexProvider.notifier).set(1),
        ),
        if (node == null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud_sync_outlined,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '正在等待节点列表，或账号暂时没有可用节点。',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: scheme.primaryContainer,
                ),
                child: Icon(protocol.icon, color: scheme.onPrimaryContainer, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('连接协议', style: Theme.of(context).textTheme.bodySmall),
                    Text(
                      protocol.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.expand_more_rounded, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }

  void _pick(BuildContext context, WidgetRef ref) {
    final available = ProtocolType.values
        .where((p) => p != ProtocolType.wireguard)
        .toList(growable: false);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Row(
                    children: [
                      Text(
                        '选择协议',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const Spacer(),
                      Text(
                        '可随时切换',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: Theme.of(ctx).colorScheme.outline,
                            ),
                      ),
                    ],
                  ),
                ),
                for (final p in available)
                  ListTile(
                    leading: Icon(p.icon),
                    title: Text(p.label),
                    subtitle: Text(p.subtitle),
                    trailing: p == protocol
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: Theme.of(ctx).colorScheme.primary,
                          )
                        : null,
                    onTap: () {
                      ref.read(protocolProvider.notifier).set(p);
                      Navigator.of(ctx).pop();
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }
}
