import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../core/theme/app_theme.dart';
import '../../models/node.dart';
import '../../providers/app_providers.dart';
import '../../providers/session_providers.dart';
import '../../services/network_probe.dart';
import '../../widgets/country_flag.dart';
import '../../widgets/delay_indicator.dart';
import '../../widgets/app_card.dart';

class NodesView extends ConsumerStatefulWidget {
  const NodesView({super.key});

  @override
  ConsumerState<NodesView> createState() => _NodesViewState();
}

class _NodesViewState extends ConsumerState<NodesView> {
  final _search = TextEditingController();
  final Set<String> _collapsed = <String>{};
  String _query = '';
  bool _probing = false;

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
    final scheme = Theme.of(context).colorScheme;

    final filtered = nodes.where((n) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return n.name.toLowerCase().contains(q) ||
          n.host.toLowerCase().contains(q) ||
          n.country.toLowerCase().contains(q);
    }).toList(growable: false);

    final groups = <String, List<VpnNode>>{};
    for (final n in filtered) {
      groups.putIfAbsent(n.country, () => []).add(n);
    }
    final countryCount = {for (final n in nodes) n.country}.length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Row(
                children: [
                  Text(
                    '节点',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          letterSpacing: -0.3,
                        ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${nodes.length}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  _RoundIconButton(
                    tooltip: _probing ? '测速中' : '测速',
                    onPressed: _probing ? null : _probeAll,
                    icon: _probing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.speed_rounded, size: 19),
                  ),
                  const SizedBox(width: 8),
                  _RoundIconButton(
                    tooltip: '刷新节点',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded, size: 19),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(19, 5, 19, 2),
              child: Row(
                children: [
                  Text(
                    '$countryCount 个地区 · ${nodes.length} 个节点',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const Spacer(),
                  if (session.usingCache)
                    Text(
                      '离线缓存',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFF9A825),
                          ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 11, 18, 8),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: '搜索节点 / 国家 / 主机',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  isDense: true,
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清除',
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                ),
              ),
            ),
            if (session.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: _InlineError(
                  message: session.error!,
                  onRetry: () => ref.read(sessionProvider.notifier).refreshNodes(),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: filtered.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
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
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                        children: [
                          for (final entry in groups.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _CountryCard(
                                country: entry.key,
                                nodes: entry.value,
                                selected: selected,
                                expanded: _query.trim().isNotEmpty ||
                                    !_collapsed.contains(entry.key),
                                onToggle: () {
                                  setState(() {
                                    if (!_collapsed.remove(entry.key)) {
                                      _collapsed.add(entry.key);
                                    }
                                  });
                                },
                                onSelect: _select,
                                onProbe: _probeOne,
                              ),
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

  void _select(VpnNode n) {
    HapticFeedback.selectionClick();
    ref.read(selectedNodeProvider.notifier).select(n);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('已选择 ${n.name}'),
          duration: const Duration(milliseconds: 1200),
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
      await ref.read(nodesProvider.notifier).probeAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('测速完成'),
            duration: Duration(milliseconds: 1200),
          ),
        );
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  Future<void> _probeOne(VpnNode n) async {
    final ms = await probeTcpLatency(n.host, port: 443);
    ref.read(nodesProvider.notifier).updateLatency(n.host, ms);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(ms == null ? '${n.name}: 无响应' : '${n.name}: $ms ms'),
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

class _CountryCard extends StatelessWidget {
  const _CountryCard({
    required this.country,
    required this.nodes,
    required this.selected,
    required this.expanded,
    required this.onToggle,
    required this.onSelect,
    required this.onProbe,
  });

  final String country;
  final List<VpnNode> nodes;
  final VpnNode? selected;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<VpnNode> onSelect;
  final ValueChanged<VpnNode> onProbe;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = nodes.first;
    final hasSelected = nodes.any((n) => n.host == selected?.host);
    final label = _countryLabel(nodes, country);

    return AppCard(
      padding: EdgeInsets.zero,
      border: hasSelected
          ? BorderSide(color: scheme.primary.withValues(alpha: 0.30))
          : null,
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(
                children: [
                  CountryFlag(code: first.countryCode, size: 40, radius: 13),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label.isEmpty ? first.countryCode : label,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${nodes.length} 个节点'
                          '${hasSelected ? ' · 已选择' : ''}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: hasSelected
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (hasSelected)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(Icons.check_circle_rounded, size: 18, color: scheme.primary),
                    ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: Icon(Icons.expand_more_rounded, color: scheme.outline),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: AppMotion.normal,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Column(
                    children: [
                      Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                      for (var i = 0; i < nodes.length; i++)
                        _NodeRow(
                          node: nodes[i],
                          selected: nodes[i].host == selected?.host,
                          showDivider: i != nodes.length - 1,
                          onTap: () => onSelect(nodes[i]),
                          onLongPress: () => onProbe(nodes[i]),
                        ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Server rows carry the Chinese node name; the CSV's country column is
/// English. Derive a Chinese heading from the names' common prefix instead of
/// showing two languages on the same card.
String _countryLabel(List<VpnNode> nodes, String fallback) {
  if (nodes.isEmpty) return fallback;
  var prefix = nodes.first.name.trim();
  for (final node in nodes.skip(1)) {
    final name = node.name.trim();
    while (prefix.isNotEmpty && !name.startsWith(prefix)) {
      prefix = prefix.substring(0, prefix.length - 1);
    }
    if (prefix.isEmpty) break;
  }
  prefix = prefix
      .replaceAll(RegExp(r'[\s\d\-_#·]+$'), '')
      .replaceAll(RegExp(r'^[\s\-_#·]+'), '')
      .trim();
  return prefix.length >= 2 ? prefix : fallback;
}

class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.node,
    required this.selected,
    required this.showDivider,
    required this.onTap,
    required this.onLongPress,
  });

  final VpnNode node;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            color: selected ? scheme.primary.withValues(alpha: 0.07) : Colors.transparent,
            padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: AppMotion.fast,
                  width: 3,
                  height: 32,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: selected ? scheme.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                AnimatedContainer(
                  duration: AppMotion.fast,
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    color: selected
                        ? scheme.primaryContainer
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                  ),
                  child: Icon(
                    Icons.dns_outlined,
                    size: 16,
                    color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        node.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        node.host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.outline,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                DelayIndicator(node: node),
                const SizedBox(width: 6),
                AnimatedScale(
                  scale: selected ? 1 : 0.8,
                  duration: AppMotion.normal,
                  curve: AppMotion.spring,
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: selected ? scheme.primary : scheme.outlineVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: 62,
            color: scheme.outlineVariant.withValues(alpha: 0.22),
          ),
      ],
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
            Icon(
              hasNodes ? Icons.search_off_rounded : Icons.cloud_off_rounded,
              size: 54,
              color: scheme.outline,
            ),
            const SizedBox(height: 14),
            Text(
              hasNodes ? '没有匹配的节点' : '暂无节点',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              hasNodes ? '换个关键词试试' : '检查网络后重新拉取，或重新登录账号',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.outline,
                  ),
            ),
            if (!hasNodes) ...[
              const SizedBox(height: 18),
              FilledButton.tonalIcon(
                onPressed: () => onRefresh(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('重新获取节点'),
              ),
            ],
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(kRadius - 8),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 17, color: scheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
