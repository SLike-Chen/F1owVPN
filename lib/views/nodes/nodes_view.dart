import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/node.dart';
import '../../providers/app_providers.dart';
import '../../services/network_probe.dart';
import '../../widgets/delay_indicator.dart';

class NodesView extends ConsumerStatefulWidget {
  const NodesView({super.key});

  @override
  ConsumerState<NodesView> createState() => _NodesViewState();
}

class _NodesViewState extends ConsumerState<NodesView> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nodes = ref.watch(nodesProvider);
    final selected = ref.watch(selectedNodeProvider);
    final scheme = Theme.of(context).colorScheme;

    final filtered = nodes.where((n) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return n.name.toLowerCase().contains(q) ||
          n.host.toLowerCase().contains(q) ||
          n.country.toLowerCase().contains(q);
    }).toList();

    final groups = <String, List<VpnNode>>{};
    for (final n in filtered) {
      groups.putIfAbsent(n.country, () => []).add(n);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: '搜索节点 / 国家 / Host',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    filled: true,
                    fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: '刷新测速',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(child: Text('没有匹配的节点', style: TextStyle(color: scheme.outline)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    for (final entry in groups.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: ExpansionTile(
                            initiallyExpanded: true,
                            leading: _codeBadge(scheme, entry.value.first.countryCode),
                            title: Text(entry.key,
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${entry.value.length} 个节点'),
                            children: [
                              for (final n in entry.value)
                                ListTile(
                                  leading: const Icon(Icons.dns_outlined, size: 20),
                                  title: Text(n.name),
                                  subtitle: Text(n.host),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      DelayIndicator(node: n),
                                      const SizedBox(width: 6),
                                      selected?.host == n.host
                                          ? const Icon(Icons.check_circle, color: Color(0xFF4CAF50))
                                          : const Icon(Icons.radio_button_unchecked, size: 20),
                                    ],
                                  ),
                                  onTap: () => _select(n),
                                  onLongPress: () => _probeOne(n),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _codeBadge(ColorScheme scheme, String code) {
    final c = code.toUpperCase().padRight(2);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: scheme.primaryContainer,
      ),
      alignment: Alignment.center,
      child: Text(c.substring(0, 2),
          style: TextStyle(fontWeight: FontWeight.w800, color: scheme.onPrimaryContainer, fontSize: 12)),
    );
  }

  void _select(VpnNode n) {
    ref.read(selectedNodeProvider.notifier).select(n);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已选择 ${n.name}')),
    );
  }

  Future<void> _refresh() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('正在测速…')),
    );
    await ref.read(nodesProvider.notifier).probeAll();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('测速完成（无响应显示 --）')),
      );
    }
  }

  Future<void> _probeOne(VpnNode n) async {
    final ms = await probeTcpLatency(n.host, port: 443);
    ref.read(nodesProvider.notifier).updateLatency(n.host, ms);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ms == null ? '${n.name}: 无响应 (--) ' : '${n.name}: $ms ms')),
      );
    }
  }
}
