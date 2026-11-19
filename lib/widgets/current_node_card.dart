import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../models/node.dart';
import '../models/protocol_type.dart';
import 'delay_indicator.dart';

class CurrentNodeCard extends StatelessWidget {
  final VpnNode? node;
  final ProtocolType protocol;
  final String statusLabel;
  final VoidCallback? onTap;
  const CurrentNodeCard({
    super.key,
    required this.node,
    required this.protocol,
    required this.statusLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = node;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(kRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _flagBadge(scheme, n),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n?.name ?? '未选择节点',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(n?.host ?? '点击选择节点',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 8),
                    Row(children: [
                      _chip(scheme, Icons.hub_outlined, protocol.label),
                      const SizedBox(width: 8),
                      _chip(scheme, Icons.circle, statusLabel),
                    ]),
                  ],
                ),
              ),
              if (n != null) DelayIndicator(node: n),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }

  Widget _flagBadge(ColorScheme scheme, VpnNode? n) {
    final code = (n?.countryCode ?? '?').toUpperCase();
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [scheme.primaryContainer, scheme.secondaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(code.length > 3 ? code.substring(0, 3) : code,
          style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: scheme.onPrimaryContainer)),
    );
  }

  Widget _chip(ColorScheme scheme, IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: scheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
      ]),
    );
  }
}
