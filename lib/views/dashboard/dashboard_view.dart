import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../models/connection_state.dart';
import '../../models/node.dart';
import '../../models/node_localization.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../providers/credential_providers.dart';
import '../../providers/ip_providers.dart';
import '../../providers/session_history_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/traffic_providers.dart';
import '../../services/ip_geo.dart';
import '../../services/network_probe.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/connect_button.dart';
import '../../widgets/country_flag.dart';
import '../../widgets/delay_indicator.dart';
import '../../widgets/speed_stat_card.dart';
import '../../widgets/ui_moments.dart';
import '../../widgets/user_avatar.dart';
import '../onboarding/vpn_unlock_sheet.dart';

class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key});

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The idle card previews the selected node, so the user can inspect its
      // address and network type before deciding whether to connect.
      final host = ref.read(selectedNodeProvider)?.host;
      ref
          .read(exitProbeProvider.notifier)
          .refresh(host: host, latencyHost: host);
    });
  }

  void _syncProbe(ConnectionSnapshot next) {
    final probe = ref.read(exitProbeProvider.notifier);
    final node = next.status == ConnectionStatus.connected
        ? (ref.read(activeNodeProvider) ?? ref.read(selectedNodeProvider))
        : ref.read(selectedNodeProvider);
    switch (next.status) {
      case ConnectionStatus.connected:
        unawaited(
          probe.refresh(host: node?.host, latencyHost: node?.host, force: true),
        );
      case ConnectionStatus.disconnected:
      case ConnectionStatus.error:
        unawaited(
          probe.refresh(host: node?.host, latencyHost: node?.host, force: true),
        );
      case ConnectionStatus.connecting:
      case ConnectionStatus.disconnecting:
      case ConnectionStatus.reconnecting:
      case ConnectionStatus.unverified:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(connectionProvider);
    final protocol = ref.watch(protocolProvider);
    final node = ref.watch(selectedNodeProvider);
    final activeNode = ref.watch(activeNodeProvider);
    final session = ref.watch(sessionProvider);
    final credential = ref.watch(vpnCredentialProvider);
    final traffic = ref.watch(trafficHistoryProvider);
    final avatarPath = ref.watch(avatarPathProvider);

    ref.listen<ConnectionSnapshot>(connectionProvider, (previous, next) {
      if (previous?.status == next.status) return;
      _syncProbe(next);
    });
    ref.listen<VpnNode?>(selectedNodeProvider, (previous, next) {
      if (previous?.host == next?.host) return;
      if (ref.read(connectionProvider).status == ConnectionStatus.connected) {
        return;
      }
      unawaited(
        ref
            .read(exitProbeProvider.notifier)
            .refresh(host: next?.host, latencyHost: next?.host, force: true),
      );
    });

    final exitNode = snapshot.connected ? (activeNode ?? node) : node;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 118),
          children: [
            _Header(
              email: session.email,
              avatarPath: avatarPath,
              usingCache: session.usingCache,
              onSettings: () => ref.read(tabIndexProvider.notifier).set(2),
            ),
            if (!credential.loading && !credential.hasPassword) ...[
              const SizedBox(height: 14),
              _UnlockBanner(onTap: () => showVpnUnlockSheet(context)),
            ],
            const SizedBox(height: 18),
            StatusHero(snapshot: snapshot, node: exitNode),
            const SizedBox(height: 12),
            _SpeedSection(
              uploadBytesPerSec: snapshot.uploadBytesPerSec,
              downloadBytesPerSec: snapshot.downloadBytesPerSec,
              totalUploadBytes: traffic.totalUploadBytes,
              totalDownloadBytes: traffic.totalDownloadBytes,
              uploadHistory: traffic.upload,
              downloadHistory: traffic.download,
            ),
            const SizedBox(height: 12),
            _NodeCard(node: node, protocol: protocol),
            const SizedBox(height: 12),
            _ProtocolCard(
              selected: protocol,
              onSelected: (next) {
                if (next == protocol) return;
                ref.read(protocolProvider.notifier).set(next);
              },
            ),
            const SizedBox(height: 12),
            const _RecentActivity(),
            const SizedBox(height: 16),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    AppIconName.security,
                    size: 14,
                    muted: true,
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

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------
class _Header extends StatelessWidget {
  const _Header({
    required this.email,
    required this.avatarPath,
    required this.usingCache,
    required this.onSettings,
  });

  final String email;
  final String? avatarPath;
  final bool usingCache;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '仪表盘',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  height: 1.15,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                email.isEmpty
                    ? 'F1ow ${AppInfo.version}'
                    : (usingCache
                          ? '$email · 离线'
                          : '$email · F1ow ${AppInfo.version}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.3,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        UserAvatar(
          email: email,
          avatarPath: avatarPath,
          size: 42,
          tooltip: '设置',
          onTap: onSettings,
        ),
      ],
    );
  }
}

class _ProtocolCard extends StatelessWidget {
  const _ProtocolCard({required this.selected, required this.onSelected});

  final ProtocolType selected;
  final ValueChanged<ProtocolType> onSelected;

  static const _available = <ProtocolType>[
    ProtocolType.ikev2,
    ProtocolType.openvpn,
    ProtocolType.tlsHttps,
    ProtocolType.tlsSmtp,
    ProtocolType.ssh,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconBadge(
                icon: AppIconName.protocol,
                size: 28,
                radius: 8,
                iconSize: 16,
              ),
              const SizedBox(width: 9),
              Text(
                '协议',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  selected.shortSummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 10, color: scheme.outline),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: _ProtocolPill(
                    protocol: _available[i],
                    selected: _available[i] == selected,
                    onTap: () => onSelected(_available[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              for (var i = 3; i < _available.length; i++) ...[
                if (i > 3) const SizedBox(width: 7),
                Expanded(
                  child: _ProtocolPill(
                    protocol: _available[i],
                    selected: _available[i] == selected,
                    onTap: () => onSelected(_available[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ProtocolPill extends StatelessWidget {
  const _ProtocolPill({
    required this.protocol,
    required this.selected,
    required this.onTap,
  });

  final ProtocolType protocol;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return PlanPickerCard(
      selected: selected,
      filled: true,
      onTap: onTap,
      radius: 11,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.max,
        children: [
          AppIcon(
            protocol.icon,
            size: 15,
            muted: !selected,
            color: foreground,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              protocol.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hero: status + address + primary action
// ---------------------------------------------------------------------------
class _HeroLook {
  const _HeroLook({
    required this.label,
    required this.color,
    required this.live,
  });

  final String label;
  final Color color;
  final bool live;
}

_HeroLook _lookFor(BuildContext context, ConnectionStatus status) {
  final scheme = Theme.of(context).colorScheme;
  return switch (status) {
    ConnectionStatus.connected => const _HeroLook(
      label: '运行中',
      color: AppColors.connected,
      live: true,
    ),
    ConnectionStatus.connecting || ConnectionStatus.reconnecting => _HeroLook(
      label: '连接中',
      color: scheme.primary,
      live: true,
    ),
    ConnectionStatus.disconnecting => _HeroLook(
      label: '断开中',
      color: scheme.onSurfaceVariant,
      live: true,
    ),
    ConnectionStatus.error => const _HeroLook(
      label: '连接失败',
      color: AppColors.danger,
      live: false,
    ),
    ConnectionStatus.unverified => const _HeroLook(
      label: '需验证',
      color: AppColors.warning,
      live: false,
    ),
    ConnectionStatus.disconnected => _HeroLook(
      label: '未运行',
      color: scheme.onSurfaceVariant,
      live: false,
    ),
  };
}

class StatusHero extends ConsumerWidget {
  const StatusHero({super.key, required this.snapshot, required this.node});

  final ConnectionSnapshot snapshot;
  final VpnNode? node;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final look = _lookFor(context, snapshot.status);
    final probe = ref.watch(exitProbeProvider);
    final endpoint = probe.endpoint;
    final connected = snapshot.status == ConnectionStatus.connected;
    final failed = probe.failed || snapshot.status == ConnectionStatus.error;
    final busy = snapshot.busy;

    final tint = switch (snapshot.status) {
      ConnectionStatus.connected => AppColors.connected,
      ConnectionStatus.error => AppColors.danger,
      ConnectionStatus.unverified => AppColors.warning,
      ConnectionStatus.connecting ||
      ConnectionStatus.reconnecting ||
      ConnectionStatus.disconnecting => scheme.onSurface,
      _ => scheme.onSurfaceVariant,
    };

    final countryCode = (endpoint?.countryCode.isNotEmpty ?? false)
        ? endpoint!.countryCode
        : (node?.countryCode ?? '');

    final subtitle = failed
        ? null
        : probe.loading && endpoint == null
        ? '正在获取出口信息…'
        : _locationLine(endpoint);

    return AppCard(
      padding: EdgeInsets.zero,
      gradient: AppGradients.hero(context, connected: connected),
      shadows: AppShadows.hero(context, connected: connected),
      border: BorderSide(
        color: connected
            ? AppColors.connected.withValues(alpha: dark ? 0.30 : 0.28)
            : appCardBorder(context),
        width: 1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top header bar: status badge + inline copy IP pinned cleanly top-right.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
            child: Row(
              children: [
                AppIconBadge(
                  icon: AppIconName.status,
                  size: 28,
                  radius: 8,
                  iconSize: 16,
                  color: tint,
                  backgroundColor: connected
                      ? AppColors.connected.withValues(alpha: dark ? 0.16 : 0.12)
                      : null,
                  borderColor: connected
                      ? AppColors.connected.withValues(alpha: 0.22)
                      : null,
                ),
                const SizedBox(width: 9),
                Text(
                  '状态',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(width: 10),
                _StateChip(look: look, busy: busy),
                const Spacer(),
                if (!failed && endpoint != null && endpoint.ip.isNotEmpty)
                  InlineCopyButton(
                    textToCopy: endpoint.ip,
                    label: '复制 IP',
                    copiedLabel: '已复制',
                    compact: true,
                  ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: appSeparatorColor(context)),
          // Middle stage: clean separation between endpoint info and tactile orb.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _CountryBlob(code: countryCode, connected: connected),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => ref
                        .read(exitProbeProvider.notifier)
                        .refresh(
                          host: node?.host,
                          latencyHost: node?.host,
                          force: true,
                        ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 28,
                          child: AnimatedSwitcher(
                            duration: AppMotion.normal,
                            child: Align(
                              key: ValueKey(
                                '${endpoint?.ip}-${probe.failed}',
                              ),
                              alignment: Alignment.centerLeft,
                              child: failed
                                  ? Text(
                                      '检测失败',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                        color: scheme.error,
                                      ),
                                    )
                                  : FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        endpoint?.ip ?? '— — —',
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.4,
                                          height: 1.1,
                                          color: scheme.onSurface,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          failed ? '点击地址重试' : (subtitle ?? ' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: failed
                                ? scheme.error.withValues(alpha: 0.85)
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _InfoChip(
                              label: endpoint?.kind.labelZh ?? '未知',
                              emphasized:
                                  endpoint?.kind == EndpointKind.residential,
                            ),
                            _QualityChip(quality: endpoint?.quality),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                const ConnectButton(size: 86, compact: true),
              ],
            ),
          ),
          // Bottom L2 recessed capsule bar for duration + organization.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: appSurfaceColor(context),
                borderRadius: BorderRadius.circular(AppRadius.block),
                border: Border.all(
                  color: appRecessedBorder(context),
                  width: 1,
                ),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 82,
                      child: _Metric(
                        label: '运行时长',
                        value: connected
                            ? _formatDuration(snapshot.duration)
                            : (snapshot.busy ? '连接中…' : '—'),
                      ),
                    ),
                    VerticalDivider(
                      width: 24,
                      thickness: 1,
                      indent: 2,
                      endIndent: 2,
                      color: appSeparatorColor(context),
                    ),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: (endpoint?.shortOrg ?? '').isEmpty
                            ? null
                            : () {
                                final detail = [
                                  if (endpoint!.asn.isNotEmpty) endpoint.asn,
                                  endpoint.shortOrg,
                                ].join(' · ');
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text('出口组织：$detail'),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                              },
                        child: _Metric(
                          label: '组织',
                          value: endpoint?.shortOrg ?? '—',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String? _locationLine(IpEndpoint? endpoint) {
    if (endpoint == null) return null;
    final parts = [
      if (endpoint.country.isNotEmpty) endpoint.country,
      if (endpoint.city.isNotEmpty) endpoint.city,
    ];
    if (parts.isNotEmpty) return parts.join(' · ');
    return endpoint.asn.isNotEmpty ? endpoint.asn : null;
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({required this.look, required this.busy});

  final _HeroLook look;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.normal,
      curve: AppMotion.enter,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: look.color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: look.color.withValues(alpha: 0.22),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy)
            SignalReturnLoader(
              width: 16,
              height: 8,
              color: look.color,
            )
          else
            PulseDot(color: look.color, active: look.live, size: 6),
          const SizedBox(width: 5),
          AnimatedSwitcher(
            duration: AppMotion.normal,
            child: Text(
              look.label,
              key: ValueKey(look.label),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: look.color,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountryBlob extends StatelessWidget {
  const _CountryBlob({required this.code, required this.connected});

  final String code;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final normalized = code.trim().toUpperCase();
    final emoji = CountryFlag.emojiFor(normalized);
    return AnimatedContainer(
      duration: AppMotion.normal,
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: appSurfaceColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: connected
              ? AppColors.connected.withValues(alpha: 0.45)
              : appCardBorder(context),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: emoji.isEmpty
          ? const AppIcon(AppIconName.nodesNav, size: 24)
          : Text(emoji, style: const TextStyle(fontSize: 23)),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, this.emphasized = false});

  final String label;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = emphasized ? AppColors.connected : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: emphasized
            ? color.withValues(alpha: 0.12)
            : appSurfaceColor(context),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: emphasized
              ? color.withValues(alpha: 0.30)
              : appCardBorder(context),
          width: 1,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _QualityChip extends StatelessWidget {
  const _QualityChip({required this.quality});

  final LinkQuality? quality;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resolved = quality ?? LinkQuality.unknown;
    final color = switch (resolved) {
      LinkQuality.excellent => AppColors.connected,
      LinkQuality.good => scheme.onSurface,
      LinkQuality.fair => AppColors.warning,
      LinkQuality.poor => AppColors.danger,
      LinkQuality.unknown => scheme.onSurfaceVariant,
    };
    return AnimatedContainer(
      duration: AppMotion.normal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: resolved == LinkQuality.good
            ? appSurfaceColor(context)
            : color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: resolved == LinkQuality.good
              ? appCardBorder(context)
              : color.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Text(
        resolved == LinkQuality.unknown ? '质量 —' : '质量 ${resolved.labelZh}',
        maxLines: 1,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: scheme.outline,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            height: 1.2,
            color: scheme.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Animated aura behind the status card. Each connection phase gets its own
/// motion language: calm contours when idle, expanding rings while connecting,
/// and a slow orbital breath once the tunnel is live.
// ---------------------------------------------------------------------------
// Speed
// ---------------------------------------------------------------------------
class _SpeedSection extends StatelessWidget {
  const _SpeedSection({
    required this.uploadBytesPerSec,
    required this.downloadBytesPerSec,
    required this.totalUploadBytes,
    required this.totalDownloadBytes,
    required this.uploadHistory,
    required this.downloadHistory,
  });

  final int uploadBytesPerSec;
  final int downloadBytesPerSec;
  final int totalUploadBytes;
  final int totalDownloadBytes;
  final List<int> uploadHistory;
  final List<int> downloadHistory;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppCardHeader(icon: AppIconName.speed, title: '网络速度'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SpeedTile(
                  label: '上传',
                  icon: AppIconName.upload,
                  color: scheme.onSurface,
                  bytesPerSec: uploadBytesPerSec,
                  totalBytes: totalUploadBytes,
                  history: uploadHistory,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SpeedTile(
                  label: '下载',
                  icon: AppIconName.download,
                  color: AppColors.connected,
                  bytesPerSec: downloadBytesPerSec,
                  totalBytes: totalDownloadBytes,
                  history: downloadHistory,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpeedTile extends StatelessWidget {
  const _SpeedTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.bytesPerSec,
    required this.totalBytes,
    required this.history,
  });

  final String label;
  final AppIconName icon;
  final Color color;
  final int bytesPerSec;
  final int totalBytes;
  final List<int> history;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: appSurfaceColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: appRecessedBorder(context), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              LevelBars(
                active: bytesPerSec > 0,
                level: (bytesPerSec / (512 * 1024)).clamp(0.0, 1.0),
                height: 11,
                color: color,
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSpeedFigure(
            bytesPerSec: bytesPerSec,
            color: color,
            numberSize: 23,
            unitSize: 10,
          ),
          const SizedBox(height: 2),
          Text(
            '累计 ${formatTotalBytes(totalBytes)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              color: scheme.outline,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 34,
              width: double.infinity,
              child: SpeedSparkline(values: history, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Node
// ---------------------------------------------------------------------------
class _NodeCard extends ConsumerStatefulWidget {
  const _NodeCard({required this.node, required this.protocol});

  final VpnNode? node;
  final ProtocolType protocol;

  @override
  ConsumerState<_NodeCard> createState() => _NodeCardState();
}

class _NodeCardState extends ConsumerState<_NodeCard> {
  String? _probingHost;

  Future<void> _probeNode(VpnNode n) async {
    if (_probingHost == n.host) return;
    final host = n.host;
    setState(() => _probingHost = host);
    try {
      final port = latencyPortFor(widget.protocol) ?? 1194;
      final ms = await probeTcpLatency(host, port: port);
      ref.read(nodesProvider.notifier).updateLatency(host, ms);
    } finally {
      if (mounted && _probingHost == host) {
        setState(() => _probingHost = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = widget.node;
    final probing = n != null && _probingHost == n.host;
    return AppCard(
      onTap: () => ref.read(tabIndexProvider.notifier).set(1),
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconBadge(
                icon: AppIconName.node,
                size: 28,
                radius: 8,
                iconSize: 16,
              ),
              const SizedBox(width: 9),
              Text(
                '节点',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const Spacer(),
              Text(
                '切换',
                style: TextStyle(fontSize: 11, color: scheme.outline),
              ),
              const SizedBox(width: 2),
              AppIcon(
                AppIconName.chevronRight,
                size: 14,
                color: scheme.outline,
                muted: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              CountryFlag(code: n?.countryCode ?? '?', size: 34, radius: 11),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NodeNameLabel(
                      n == null ? '未选择节点' : localizedNodeName(n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      n == null ? '点击前往节点列表选择' : n.host,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (n != null)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _probeNode(n),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: probing
                        ? const SizedBox(
                            width: 52,
                            height: 22,
                            child: Center(
                              child: SignalReturnLoader(width: 24, height: 10),
                            ),
                          )
                        : DelayIndicator(node: n),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Activity
// ---------------------------------------------------------------------------
class _RecentActivity extends ConsumerWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final records = ref
        .watch(sessionHistoryProvider)
        .records
        .take(5)
        .toList(growable: false);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCardHeader(
            icon: AppIconName.recent,
            title: '最近活动',
            trailing: Text(
              '最近 5 次',
              style: TextStyle(fontSize: 10.5, color: scheme.outline),
            ),
          ),
          const SizedBox(height: 9),
          if (records.isEmpty)
            Text(
              '暂无连接记录。成功连接后，这里会显示节点、时长和流量。',
              style: TextStyle(
                fontSize: 11,
                color: scheme.outline,
                height: 1.4,
              ),
            )
          else
            for (var i = 0; i < records.length; i++) ...[
              if (i > 0) const SizedBox(height: 9),
              _ActivityRow(record: records[i]),
            ],
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.record});

  final ConnectionActivity record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = record.failed
        ? AppColors.danger
        : record.active
        ? AppColors.connected
        : scheme.outline;
    final status = record.failed
        ? '连接失败'
        : '${record.active ? '已连接' : '连接'} '
              '${formatActivityDuration(record.duration)}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 40,
          child: Text(
            '${record.startedAt.hour.toString().padLeft(2, '0')}:'
            '${record.startedAt.minute.toString().padLeft(2, '0')}',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              color: scheme.outline,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Expanded(
          child: NodeNameLabel(
            record.nodeName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              record.failed ? '—' : formatActivityBytes(record.totalBytes),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: record.failed ? scheme.outline : scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 1),
            Text(
              status,
              style: TextStyle(
                fontSize: 9.5,
                color: record.failed ? color : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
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
        color: appSurfaceColor(context),
        border: BorderSide(color: appStrongBorder(context), width: 1),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: appCardColor(context),
                border: Border.all(color: appCardBorder(context), width: 1),
              ),
              child: const Center(child: AppIcon(AppIconName.key, size: 18)),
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
            AppIcon(
              AppIconName.chevronRight,
              size: 17,
              color: scheme.primary,
              muted: true,
              strokeWidth: 2.0,
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDuration(Duration d) {
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}
