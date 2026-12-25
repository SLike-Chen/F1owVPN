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
import '../../widgets/ui_moments.dart';

class NodesView extends ConsumerStatefulWidget {
  const NodesView({super.key});

  @override
  ConsumerState<NodesView> createState() => _NodesViewState();
}

class _NodesViewState extends ConsumerState<NodesView> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';
  bool _probing = false;
  bool _sortByLatency = false;
  final Set<String> _probingHosts = {};

  void _unfocusSearch() {
    if (_searchFocus.hasFocus) {
      _searchFocus.unfocus();
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(tabIndexProvider, (previous, next) {
      if (next != 1) _unfocusSearch();
    });
    final nodes = ref.watch(nodesProvider);
    final selectedHost = ref.watch(
      selectedNodeProvider.select((n) => n?.host),
    );
    final usingCache = ref.watch(
      sessionProvider.select((s) => s.usingCache),
    );
    final sessionError = ref.watch(sessionProvider.select((s) => s.error));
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
    } else {
      final order = ref.watch(nodeOrderProvider);
      if (order.isNotEmpty) {
        final rank = {for (var i = 0; i < order.length; i++) order[i]: i};
        int byUser(VpnNode a, VpnNode b) =>
            (rank[a.host] ?? 1 << 20).compareTo(rank[b.host] ?? 1 << 20);
        // List.sort is not stable; decorate with the server index first.
        final base = {for (var i = 0; i < nodes.length; i++) nodes[i].host: i};
        int cmp(VpnNode a, VpnNode b) {
          final r = byUser(a, b);
          return r != 0 ? r : base[a.host]!.compareTo(base[b.host]!);
        }

        pinned.sort(cmp);
        others.sort(cmp);
      }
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
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: appSurfaceColor(context),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: appCardBorder(context),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      '${filtered.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const Spacer(),
                  _RoundIconButton(
                    tooltip: _probing ? '正在测速' : '测试节点延迟',
                    onPressed: _probing ? null : _probeAll,
                    icon: _probing
                        ? const SignalReturnLoader(width: 20, height: 10)
                        : const AppIcon(AppIconName.speed, size: 19),
                  ),
                  const SizedBox(width: 8),
                  _RoundIconButton(
                    tooltip: '刷新节点',
                    onPressed: _refresh,
                    icon: const AppIcon(AppIconName.refresh, size: 19),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      favoriteCount > 0
                          ? '已收藏 $favoriteCount 个节点 · 点击延迟测速，长按排序'
                          : '点击延迟测速 · 长按节点排序 · 长按国旗收藏地区',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (usingCache) ...[
                    const SizedBox(width: 8),
                    Text(
                      '离线缓存',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.warning,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: TextField(
                controller: _search,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) => _unfocusSearch(),
                onTapOutside: (_) => _unfocusSearch(),
                decoration: InputDecoration(
                  hintText: '搜索节点',
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  prefixIcon: Center(
                    widthFactor: 1.0,
                    child: AppIcon(
                      AppIconName.search,
                      size: 17,
                      color: scheme.onSurfaceVariant,
                      muted: true,
                    ),
                  ),
                  isDense: true,
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清除',
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                            _unfocusSearch();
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
                      _unfocusSearch();
                      HapticFeedback.selectionClick();
                      setState(() => _sortByLatency = !_sortByLatency);
                    },
                  ),
                ],
              ),
            ),
            if (sessionError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
                child: _InlineError(
                  message: sessionError,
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
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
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
                    : CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        slivers: [
                          if (pinned.isNotEmpty) ...[
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                              sliver: SliverToBoxAdapter(
                                child: Text(
                                  '收藏 · ${pinned.length}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.1,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              sliver: _reorderableSliver(
                                pinned,
                                selectedHost,
                                true,
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 18),
                            ),
                          ],
                          if (others.isNotEmpty) ...[
                            if (pinned.isNotEmpty)
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  2,
                                  20,
                                  8,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: Text(
                                    '其他节点 · ${others.length}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.1,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              sliver: _reorderableSliver(
                                others,
                                selectedHost,
                                false,
                              ),
                            ),
                          ],
                          const SliverToBoxAdapter(
                            child: SizedBox(height: 118),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Lazily built sliver of grouped rows, long-press-drag to reorder.
  Widget _reorderableSliver(
    List<VpnNode> list,
    String? selectedHost,
    bool favorite,
  ) {
    return SliverReorderableList(
      itemCount: list.length,
      proxyDecorator: (child, index, animation) => Material(
        elevation: 6,
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: child,
      ),
      onReorderStart: (_) {
        _unfocusSearch();
        HapticFeedback.mediumImpact();
      },
      onReorderItem: (oldIndex, newIndex) {
        HapticFeedback.selectionClick();
        ref
            .read(nodeOrderProvider.notifier)
            .move([for (final n in list) n.host], oldIndex, newIndex);
        if (_sortByLatency) setState(() => _sortByLatency = false);
      },
      itemBuilder: (context, i) {
        final node = list[i];
        return ReorderableDelayedDragStartListener(
          key: ValueKey(node.host),
          index: i,
          child: RepaintBoundary(
            child: _NodeRow(
              node: node,
              selected: node.host == selectedHost,
              favorite: favorite,
              probing: _probingHosts.contains(node.host),
              isFirst: i == 0,
              isLast: i == list.length - 1,
              showDivider: i != list.length - 1,
              onTap: () => _select(node),
              onToggleFavorite: () => _toggleNodeFav(node),
              onToggleCountry: () => _toggleCountryFav(node),
              onProbe: () => _probeOne(node),
            ),
          ),
        );
      },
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
    _unfocusSearch();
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
    _unfocusSearch();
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
    _unfocusSearch();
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
    _unfocusSearch();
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
    _unfocusSearch();
    final scope = ref.read(probeScopeProvider);
    Set<String>? only;
    if (scope == ProbeScope.favorites) {
      final favs = ref.read(favoritesProvider);
      only = {
        for (final n in ref.read(nodesProvider))
          if (favs.contains('n:${n.host}') || favs.contains('c:${n.country}'))
            n.host,
      };
      if (only.isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('当前测速范围为“仅收藏节点”，请先收藏节点'),
              duration: Duration(milliseconds: 1800),
            ),
          );
        return;
      }
    }
    setState(() => _probing = true);
    try {
      final port = latencyPortFor(ref.read(protocolProvider)) ?? 1194;
      await ref
          .read(nodesProvider.notifier)
          .probeAll(port: port, onlyHosts: only);
      if (!mounted) return;
      setState(() => _sortByLatency = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              only == null ? '测速完成，已按延迟升序排列' : '收藏节点测速完成，已按延迟升序排列',
            ),
            duration: const Duration(milliseconds: 1400),
          ),
        );
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  Future<void> _probeOne(VpnNode n) async {
    _unfocusSearch();
    if (_probingHosts.contains(n.host)) return;
    HapticFeedback.selectionClick();
    setState(() => _probingHosts.add(n.host));
    try {
      final port = latencyPortFor(ref.read(protocolProvider)) ?? 1194;
      final ms = await probeTcpLatency(n.host, port: port);
      ref.read(nodesProvider.notifier).updateLatency(n.host, ms);
    } finally {
      if (mounted) setState(() => _probingHosts.remove(n.host));
    }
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
        color: appSurfaceColor(context),
        shape: CircleBorder(
          side: BorderSide(color: appCardBorder(context), width: 1),
        ),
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
                    : Theme.of(context).colorScheme.onSurface,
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
    this.probing = false,
    this.isFirst = false,
    this.isLast = false,
    this.showDivider = true,
  });

  final VpnNode node;
  final bool selected;
  final bool favorite;
  final bool probing;
  final bool isFirst;
  final bool isLast;
  final bool showDivider;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleCountry;
  final VoidCallback onProbe;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final selectedBg = dark
        ? AppColors.separatorDark.withValues(alpha: 0.10)
        : const Color(0xFFF1F5F9);
    final radius = BorderRadius.vertical(
      top: isFirst ? const Radius.circular(AppRadius.card) : Radius.zero,
      bottom: isLast ? const Radius.circular(AppRadius.card) : Radius.zero,
    );
    return ClipRRect(
      borderRadius: radius,
      child: CustomPaint(
        foregroundPainter: _GroupCardBorderPainter(
          color: appCardBorder(context),
          radius: AppRadius.card,
          isFirst: isFirst,
          isLast: isLast,
        ),
        child: ColoredBox(
          color: appCardColor(context),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: onTap,
                  highlightColor: scheme.onSurface.withValues(alpha: 0.04),
                  child: Padding(
                    padding: selected
                        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 3)
                        : EdgeInsets.zero,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: selected ? selectedBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: selected
                            ? const EdgeInsets.fromLTRB(8, 7, 6, 7)
                            : const EdgeInsets.fromLTRB(14, 10, 12, 10),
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
                            child: NodeNameLabel(
                              localizedNodeName(node),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                letterSpacing: -0.2,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Tap the latency pill = test this node once.
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onProbe,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                              child: probing
                                  ? const SizedBox(
                                      width: 60,
                                      height: 22,
                                      child: Center(
                                        child: SignalReturnLoader(
                                          width: 26,
                                          height: 10,
                                        ),
                                      ),
                                    )
                                  : DelayIndicator(node: node),
                            ),
                          ),
                          _StarButton(active: favorite, onTap: onToggleFavorite),
                          const SizedBox(width: 2),
                          AnimatedContainer(
                            duration: AppMotion.fast,
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: selected
                                  ? scheme.primary
                                  : Colors.transparent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? scheme.primary
                                    : appStrongBorder(context),
                                width: 1.2,
                              ),
                            ),
                            child: selected
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 12,
                                    color: scheme.onPrimary,
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                  ),
                ),
                if (showDivider)
                  Divider(
                    height: 0.6,
                    thickness: 0.6,
                    indent: 60,
                    endIndent: 16,
                    color: appSeparatorColor(context),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupCardBorderPainter extends CustomPainter {
  const _GroupCardBorderPainter({
    required this.color,
    required this.radius,
    required this.isFirst,
    required this.isLast,
  });

  final Color color;
  final double radius;
  final bool isFirst;
  final bool isLast;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final c = (radius - 0.5).clamp(0.0, size.shortestSide / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = color;

    if (isFirst && isLast) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(c)),
        paint,
      );
      return;
    }

    if (isFirst) {
      final path = Path()
        ..moveTo(rect.left, size.height)
        ..lineTo(rect.left, rect.top + c)
        ..arcToPoint(
          Offset(rect.left + c, rect.top),
          radius: Radius.circular(c),
        )
        ..lineTo(rect.right - c, rect.top)
        ..arcToPoint(
          Offset(rect.right, rect.top + c),
          radius: Radius.circular(c),
        )
        ..lineTo(rect.right, size.height);
      canvas.drawPath(path, paint);
      return;
    }

    if (isLast) {
      final path = Path()
        ..moveTo(rect.left, 0)
        ..lineTo(rect.left, rect.bottom - c)
        ..arcToPoint(
          Offset(rect.left + c, rect.bottom),
          radius: Radius.circular(c),
          clockwise: false,
        )
        ..lineTo(rect.right - c, rect.bottom)
        ..arcToPoint(
          Offset(rect.right, rect.bottom - c),
          radius: Radius.circular(c),
          clockwise: false,
        )
        ..lineTo(rect.right, 0);
      canvas.drawPath(path, paint);
      return;
    }

    canvas.drawLine(Offset(rect.left, 0), Offset(rect.left, size.height), paint);
    canvas.drawLine(
      Offset(rect.right, 0),
      Offset(rect.right, size.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _GroupCardBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.isFirst != isFirst ||
      old.isLast != isLast;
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
              size: 17.5,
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
