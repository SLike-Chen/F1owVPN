import 'package:material_ui/material_ui.dart';

import '../models/node.dart';

class DelayIndicator extends StatelessWidget {
  final VpnNode node;
  const DelayIndicator({super.key, required this.node});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Color color;
    switch (node.bucket) {
      case DelayBucket.low:
        color = const Color(0xFF4CAF50);
        break;
      case DelayBucket.medium:
        color = const Color(0xFFFFB300);
        break;
      case DelayBucket.high:
        color = const Color(0xFFE53935);
        break;
      case DelayBucket.unknown:
        color = scheme.outline;
        break;
    }
    final l = node.latencyMs;
    final text = (l == null || l < 0) ? '--' : '$l ms';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
