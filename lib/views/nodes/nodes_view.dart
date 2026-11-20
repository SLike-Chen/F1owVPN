import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../models/node.dart';
import '../../models/node_localization.dart';
import '../../providers/app_providers.dart';
import '../../providers/session_providers.dart';
import '../../services/network_probe.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/country_flag.dart';
import '../../widgets/delay_indicator.dart';

class NodesView extends ConsumerStatefulWidget {
  const NodesView({super.key});

  @override
  ConsumerState<NodesView> createState() => _NodesViewState();
}

class _NodesViewState extends ConsumerState<NodesView> {
  final _search = TextEditingController();
  String _query = '';
  bool _probing = false;
  bool _sortByLatency = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nodes = ref.watch(nodesProvider);
    final selected = ref.watch(selectedNodeProvider);
    final session = ref.watch(sessionProvider);
    final favorites = ref.watch(favoritesProvider);
    final scheme = Theme.of(context).colorScheme;

    bool isFavorite(VpnNode n) =>
        favorites.contains('n:${n.host}') ||
        favorites.contains('c:${n.country}');

    final query = _query.trim().toLowerCase();
    final filtered = nodes
        .where((n) {
          if (query.isEmpty) return true;
          return localizedNodeName(n).toLowerCase().contains(query) ||
              localizedCountry(n).toLowerCase().contains(query) ||
              n.name.toLowerCase().contains(query) ||
              n.country.toLowerCase().contains(query) ||
              n.host.toLowerCase().contains(query);
        })
        .toList(growable: false);

    final pinned = filtered.where(isFavorite).toList();
    final others = filtered.where((n) => !isFavorite(n)).toList();
    if (_sortByLatency) {
      pinned.sort(_comparator);
      others.sort(_comparator);
    }
    final favoriteCount = nodes.where(isFavorite).length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    '节点',
                    style: TextStyle(
                      fontSize: 30,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${filtered.length}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  _RoundIconButton(
                    tooltip: _probing ? '测速中' : '按当前协议端口测速',
                    onPressed: _probing ? null : _probeAll,
                    icon: _probing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const AppIcon(AppIconName.speed, size: 21),
                  ),
                  const SizedBox(width: 8),
                  _RoundIconButton(
                    tooltip: '刷新节点',
                    onPressed: _refresh,
                    icon: const AppIcon(AppIconName.refresh, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(
                children: [
                  Text(
                    favoriteCount > 0
                        ? '$favoriteCount 个收藏 · 长按节点测速'
                        : '长按节点测速 · 长按国旗收藏地区',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (session.usingCache)
                    Text(
                      '离线缓存',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.warning,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: '搜索节点',
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: AppIcon(AppIconName.search, size: 20, muted: true),
                  ),
                  isDense: true,
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清除',
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                          icon: const AppIcon(
                            AppIconName.close,
                            size: 18,
                            muted: true,
                          ),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 18, 6),
              child: Row(
                children: [
                  Text(
                    '节点列表',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  AppChip(
                    label: _sortByLatency ? '延迟优先' : '默认顺序',
                    icon: AppIconName.sort,
                    color: _sortByLatency ? scheme.primary : null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _sortByLatency = !_sortByLatency);
                    },
                  ),
                ],
              ),
            ),
            if (session.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
                child: _InlineError(
                  message: session.error!,
                  onRetry: () =>
                      ref.read(sessionProvider.notifier).refreshNodes(),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: filtered.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 110),
                        children: [
                          SizedBox(
                            height: 320,
                            child: _EmptyState(
                              hasNodes: nodes.isNotEmpty,
                              onRefresh: _refresh,
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(18, 2, 18, 110),
                        children: [
                          if (pinned.isNotEmpty) ...[
                            AppGroup(
                              header: '收藏',
                              children: [
                                for (final n in pinned)
                                  _NodeRow(
                                    node: n,
                                    selected: n.host == selected?.host,
                                    favorite: true,
                                    onTap: () => _select(n),
                                    onToggleFavorite: () => _toggleNodeFav(n),
                                    onToggleCountry: () => _toggleCountryFav(n),
                                    onProbe: () => _probeOne(n),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 18),
                          ],
                          AppGroup(
                            header: pinned.isEmpty ? null : '其他节点',
                            children: [
                              for (final n in others)
                                _NodeRow(
                                  node: n,
                                  selected: n.host == selected?.host,
                                  favorite: false,
                                  onTap: () => _select(n),
                                  onToggleFavorite: () => _toggleNodeFav(n),
                                  onToggleCountry: () => _toggleCountryFav(n),
                                  onProbe: () => _probeOne(n),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Unmeasured nodes always sink to the bottom; ties keep server order.
  int _comparator(VpnNode a, VpnNode b) {
    if (!_sortByLatency) return 0;
    final la = a.latencyMs ?? -1;
    final lb = b.latencyMs ?? -1;
    final aMissing = la < 0;
    final bMissing = lb < 0;
    if (aMissing != bMissing) return aMissing ? 1 : -1;
    if (aMissing && bMissing) return 0;
    return la.compareTo(lb);
  }

  void _select(VpnNode node) {
    HapticFeedback.selectionClick();
    ref.read(selectedNodeProvider.notifier).select(node);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('已选择 ${localizedNodeName(node)}'),
          duration: const Duration(milliseconds: 1200),
        ),
      );
  }

  void _toggleNodeFav(VpnNode node) {
    HapticFeedback.selectionClick();
    final favorites = ref.read(favoritesProvider);
    final now = favorites.contains('n:${node.host}');
    ref.read(favoritesProvider.notifier).toggleNode(node.host);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(now ? '已取消收藏' : '已收藏 ${localizedNodeName(node)}'),
          duration: const Duration(milliseconds: 1100),
        ),
      );
  }

  void _toggleCountryFav(VpnNode node) {
    HapticFeedback.selectionClick();
    final favorites = ref.read(favoritesProvider);
    final now = favorites.contains('c:${node.country}');
    ref.read(favoritesProvider.notifier).toggleCountry(node.country);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            now
                ? '已取消收藏 ${localizedCountry(node)}'
                : '已收藏 ${localizedCountry(node)} 的全部节点',
          ),
          duration: const Duration(milliseconds: 1300),
        ),
      );
  }

  Future<void> _refresh() async {
    HapticFeedback.selectionClick();
    await ref.read(sessionProvider.notifier).refreshNodes();
    if (!mounted) return;
    final count = ref.read(nodesProvider).length;
    if (count > 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('节点已更新（$count 个）'),
            duration: const Duration(milliseconds: 1400),
          ),
        );
    }
  }

  Future<void> _probeAll() async {
    setState(() => _probing = true);
    try {
      final port = latencyPortFor(ref.read(protocolProvider)) ?? 1194;
      await ref.read(nodesProvider.notifier).probeAll(port: port);
      if (!mounted) return;
      setState(() => _sortByLatency = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('测速完成，已按延迟排序'),
            duration: Duration(milliseconds: 1400),
          ),
        );
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  Future<void> _probeOne(VpnNode n) async {
    final port = latencyPortFor(ref.read(protocolProvider)) ?? 1194;
    final ms = await probeTcpLatency(n.host, port: port);
    ref.read(nodesProvider.notifier).updateLatency(n.host, ms);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ms == null
                ? '${localizedNodeName(n)}: 无响应'
                : '${localizedNodeName(n)}: $ms ms',
          ),
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: appToneColor(context),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 38,
            height: 38,
            child: IconTheme(
              data: IconThemeData(
                color: onPressed == null
                    ? Theme.of(context).colorScheme.outline
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              child: Center(child: icon),
            ),
          ),
        ),
      ),
    );
  }
}

class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.node,
    required this.selected,
    required this.favorite,
    required this.onTap,
    required this.onToggleFavorite,
    required this.onToggleCountry,
    required this.onProbe,
  });

  final VpnNode node;
  final bool selected;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleCountry;
  final VoidCallback onProbe;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        onLongPress: onProbe,
        highlightColor: scheme.onSurface.withValues(alpha: 0.04),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          color: selected
              ? scheme.primary.withValues(alpha: 0.06)
              : Colors.transparent,
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              GestureDetector(
                onLongPress: onToggleCountry,
                child: CountryFlag(
                  code: node.countryCode,
                  size: 34,
                  radius: 10,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  localizedNodeName(node),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    letterSpacing: -0.2,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DelayIndicator(node: node),
              const SizedBox(width: 2),
              _StarButton(active: favorite, onTap: onToggleFavorite),
              AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: AppMotion.fast,
                child: AppIcon(AppIconName.checkCircle, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StarButton extends StatelessWidget {
  const _StarButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: active ? '取消收藏' : '收藏',
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: SizedBox(
          width: 34,
          height: 34,
          child: AnimatedSwitcher(
            duration: AppMotion.fast,
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: Tween<double>(begin: 0.7, end: 1).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: AppIcon(
              active ? AppIconName.starFilled : AppIconName.star,
              key: ValueKey(active),
              size: 20,
              muted: true,
              color: active ? AppColors.favorite : scheme.outline,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasNodes, required this.onRefresh});

  final bool hasNodes;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              hasNodes ? AppIconName.search : AppIconName.wifiOff,
              size: 46,
              color: scheme.outline,
              muted: true,
            ),
            const SizedBox(height: 14),
            Text(
              hasNodes ? '没有匹配的节点' : '暂无节点',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasNodes ? '换个关键词试试' : '检查网络后下拉刷新',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRefresh,
              icon: const AppIcon(AppIconName.refresh, size: 18),
              label: const Text('刷新'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.block),
      ),
      child: Row(
        children: [
          AppIcon(
            AppIconName.wifiOff,
            size: 18,
            color: scheme.error,
            muted: true,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: scheme.error),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
