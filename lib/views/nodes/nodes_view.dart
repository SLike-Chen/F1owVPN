import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/node.dart';
import '../../providers/app_providers.dart';
import '../../providers/session_providers.dart';
import '../../services/network_probe.dart';
import '../../widgets/country_flag.dart';
import '../../widgets/delay_indicator.dart';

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
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  Text(
                    '节点',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${nodes.length}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: _probing ? '测速中' : '测速',
                    onPressed: _probing ? null : _probeAll,
                    icon: _probing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.speed_rounded),
                  ),
                  IconButton(
                    tooltip: '刷新节点',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: '搜索节点 / 国家 / 主机',
                  prefixIcon: const Icon(Icons.search_rounded),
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
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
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

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  CountryFlag(code: first.countryCode, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          country.isEmpty ? first.countryCode : country,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
            duration: const Duration(milliseconds: 220),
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
            duration: const Duration(milliseconds: 180),
            color: selected ? scheme.primary.withValues(alpha: 0.07) : Colors.transparent,
            padding: const EdgeInsets.fromLTRB(16, 11, 14, 11),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: selected
                        ? scheme.primaryContainer
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                  ),
                  child: Icon(
                    Icons.dns_outlined,
                    size: 17,
                    color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        node.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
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
                const SizedBox(width: 10),
                DelayIndicator(node: node),
                const SizedBox(width: 8),
                AnimatedScale(
                  scale: selected ? 1 : 0.8,
                  duration: const Duration(milliseconds: 180),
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
