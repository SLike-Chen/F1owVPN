import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../models/connection_state.dart';
import '../../models/log_entry.dart';
import '../../models/node.dart';
import '../../models/node_localization.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../providers/credential_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/traffic_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/connect_button.dart';
import '../../widgets/country_flag.dart';
import '../../widgets/delay_indicator.dart';
import '../../widgets/speed_stat_card.dart';
import '../onboarding/vpn_unlock_sheet.dart';
import '../settings/settings_pages.dart';

class DashboardView extends ConsumerWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(connectionProvider);
    final protocol = ref.watch(protocolProvider);
    final node = ref.watch(selectedNodeProvider);
    final session = ref.watch(sessionProvider);
    final credential = ref.watch(vpnCredentialProvider);
    final traffic = ref.watch(trafficHistoryProvider);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            _Header(
              email: session.email,
              usingCache: session.usingCache,
              onSettings: () => ref.read(tabIndexProvider.notifier).set(2),
            ),
            if (!credential.loading && !credential.hasPassword) ...[
              const SizedBox(height: 12),
              _UnlockBanner(onTap: () => showVpnUnlockSheet(context)),
            ],
            const SizedBox(height: 16),
            _ConnectionHero(
              snapshot: snapshot,
              node: node,
              protocol: protocol,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 148,
              child: Row(
                children: [
                  Expanded(
                    child: SpeedStatCard(
                      label: '上传',
                      icon: Icons.arrow_upward_rounded,
                      color: AppColors.info,
                      bytesPerSec: snapshot.uploadBytesPerSec,
                      totalBytes: traffic.totalUploadBytes,
                      history: traffic.upload,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SpeedStatCard(
                      label: '下载',
                      icon: Icons.arrow_downward_rounded,
                      color: AppColors.connected,
                      bytesPerSec: snapshot.downloadBytesPerSec,
                      totalBytes: traffic.totalDownloadBytes,
                      history: traffic.download,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const _RecentActivity(),
            const SizedBox(height: 16),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 12,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      session.usingCache
                          ? '显示本地缓存节点，联网后会自动刷新'
                          : '节点由 FlowVPN 账号实时下发',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentActivity extends ConsumerWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final logs = ref.watch(logProvider);
    final recent = logs.reversed
        .where((entry) => !_isManagementNoise(entry.message))
        .take(3)
        .toList(growable: false);
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LogsPage()),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCardHeader(
            icon: Icons.history_rounded,
            title: '最近活动',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '全部',
                  style: TextStyle(fontSize: 10.5, color: scheme.outline),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: scheme.outline,
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          if (recent.isEmpty)
            Text(
              '暂无活动。连接后会在这里显示隧道日志。',
              style: TextStyle(
                fontSize: 11,
                color: scheme.outline,
                height: 1.4,
              ),
            )
          else
            for (var i = 0; i < recent.length; i++) ...[
              if (i > 0) const SizedBox(height: 7),
              _ActivityRow(entry: recent[i]),
            ],
        ],
      ),
    );
  }

  /// Raw management chatter belongs in the log tab, not on the dashboard.
  static bool _isManagementNoise(String message) {
    return message.startsWith('MANAGEMENT:') ||
        message.startsWith('Debug state info') ||
        message.startsWith('Protocol options:') ||
        message.startsWith('Timers:');
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.entry});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (entry.level) {
      LogLevel.debug => const Color(0xFF90A4AE),
      LogLevel.info => AppColors.info,
      LogLevel.warning => AppColors.warning,
      LogLevel.error => AppColors.danger,
    };
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 58,
          child: Text(
            entry.timeText,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9.5,
              color: scheme.outline,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Expanded(
          child: Text(
            '${entry.source} · ${entry.message}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: scheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.email,
    required this.usingCache,
    required this.onSettings,
  });

  final String email;
  final bool usingCache;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brand = strongAccent(context);
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(brand, Colors.white, 0.16)!,
                brand,
                Color.lerp(brand, Colors.black, 0.22)!,
              ],
            ),
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.waves_rounded, color: Colors.white, size: 23),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'F1ow',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                          height: 1.1,
                        ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      AppInfo.version,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              if (email.isNotEmpty)
                Text(
                  usingCache ? '$email · 离线' : email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.3,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        _HeaderAction(
          icon: Icons.settings_outlined,
          tooltip: '设置',
          onTap: onSettings,
        ),
      ],
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        pressedScale: 0.92,
        child: Material(
          color: appToneColor(context),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, size: 20, color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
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
      duration: AppMotion.slow,
      curve: AppMotion.enter,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - value)),
          child: child,
        ),
      ),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
        gradient: LinearGradient(
          colors: [
            scheme.primary.withValues(alpha: 0.12),
            scheme.tertiary.withValues(alpha: 0.05),
          ],
        ),
        border: BorderSide(color: scheme.primary.withValues(alpha: 0.18)),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: 0.14),
              ),
              child: Icon(Icons.key_rounded, color: scheme.primary, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '最后一步：完成一次验证',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '选一张图片即可获取连接密码',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: scheme.primary, size: 20),
          ],
        ),
      ),
    );
  }
}

class _ConnectionHero extends ConsumerWidget {
  const _ConnectionHero({
    required this.snapshot,
    required this.node,
    required this.protocol,
  });

  final ConnectionSnapshot snapshot;
  final VpnNode? node;
  final ProtocolType protocol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = switch (snapshot.status) {
      ConnectionStatus.connected => AppColors.connected,
      ConnectionStatus.error => AppColors.danger,
      ConnectionStatus.unverified => AppColors.warning,
      ConnectionStatus.connecting ||
      ConnectionStatus.reconnecting =>
        scheme.primary,
      _ => scheme.onSurfaceVariant,
    };
    // Idle keeps the brand colour in the wash; grey is reserved for the dot,
    // which keeps the card from looking disabled.
    final accent = switch (snapshot.status) {
      ConnectionStatus.connected => AppColors.connected,
      ConnectionStatus.error => AppColors.danger,
      ConnectionStatus.unverified => AppColors.warning,
      _ => scheme.primary,
    };
    final live = snapshot.status == ConnectionStatus.connected ||
        snapshot.busy;

    return AppCard(
      padding: EdgeInsets.zero,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          accent.withValues(alpha: 0.05),
          appCardColor(context),
          appCardColor(context),
        ],
        stops: const [0, 0.45, 1],
      ),
      border: BorderSide(color: accent.withValues(alpha: 0.12)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          children: [
            Row(
              children: [
                _StatusPill(
                  label: snapshot.labelZh,
                  color: statusColor,
                  live: live,
                ),
                const Spacer(),
                AppChip(
                  label: protocol.label,
                  icon: protocol.icon,
                  dense: true,
                  onTap: () => _pickProtocol(context, ref, protocol),
                  trailing: Icon(
                    Icons.expand_more_rounded,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            ConnectButton(size: 184),
            AnimatedSize(
              duration: AppMotion.normal,
              curve: AppMotion.enter,
              child: snapshot.message.isEmpty
                  ? const SizedBox(height: 4)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
                      child: AnimatedSwitcher(
                        duration: AppMotion.normal,
                        child: Text(
                          snapshot.message,
                          key: ValueKey(snapshot.message),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 10),
            _NodeTile(
              node: node,
              onTap: () => ref.read(tabIndexProvider.notifier).set(1),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.live,
  });

  final String label;
  final Color color;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulseDot(color: color, active: live, size: 7),
          const SizedBox(width: 7),
          AnimatedSwitcher(
            duration: AppMotion.normal,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.25),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              label,
              key: ValueKey(label),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NodeTile extends StatelessWidget {
  const _NodeTile({required this.node, required this.onTap});

  final VpnNode? node;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = node;
    return Material(
      color: appToneColor(context),
      borderRadius: BorderRadius.circular(AppRadius.block),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.block),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
          child: Row(
            children: [
              CountryFlag(
                code: n?.countryCode ?? '?',
                size: 38,
                radius: 12,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n == null ? '未选择节点' : localizedNodeName(n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (n == null)
                      Text(
                        '点击选择节点',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (n != null) DelayIndicator(node: n),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, color: scheme.outline, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

void _pickProtocol(
  BuildContext context,
  WidgetRef ref,
  ProtocolType current,
) {
  final available = ProtocolType.values
      .where((p) => p != ProtocolType.wireguard)
      .toList(growable: false);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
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
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '可随时切换',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.outline,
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
                  trailing: p == current
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: scheme.primary,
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
