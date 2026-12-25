import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';

import '../models/protocol_type.dart';
import 'app_icons.dart';

/// Honest, at-a-glance implementation status for each protocol entry.
/// "传输已实现" only for the transports verified by real loopback tests;
/// everything else is explicitly pending the native kernel/data plane.
class ProtocolReadiness extends StatelessWidget {
  const ProtocolReadiness({super.key});

  static const Map<ProtocolType, String> status = {
    ProtocolType.wireguard: '暂不开放',
    ProtocolType.openvpn: '已接入',
    ProtocolType.ikev2: '已接入',
    ProtocolType.tlsHttps: '已接入',
    ProtocolType.tlsSmtp: '已接入',
    ProtocolType.ssh: '已接入',
  };

  static bool implemented(ProtocolType p) => p != ProtocolType.wireguard;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppIcon(AppIconName.security, size: 19, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  '实现阶段（诚实标注）',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in ProtocolType.values)
                  _chip(
                    context,
                    p,
                    implemented(p)
                        ? AppColors.connected
                        : AppColors.warning,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, ProtocolType p, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        '${p.label} · ${status[p]}',
        style: TextStyle(fontSize: 11.5, color: color),
      ),
    );
  }
}
