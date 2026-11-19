import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/log_entry.dart';
import '../../providers/app_providers.dart';

class LogsView extends ConsumerWidget {
  const LogsView({super.key});

  Color _levelColor(LogLevel l) => switch (l) {
        LogLevel.debug => const Color(0xFF90A4AE),
        LogLevel.info => const Color(0xFF42A5F5),
        LogLevel.warning => const Color(0xFFFFB300),
        LogLevel.error => const Color(0xFFE53935),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(logProvider);
    final scheme = Theme.of(context).colorScheme;
    final reversed = logs.reversed.toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: [
              Text('日志', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Text('${logs.length}', style: TextStyle(color: scheme.outline)),
              const Spacer(),
              IconButton(
                tooltip: '复制',
                onPressed: () {
                  final text = logs
                      .map((e) => '${e.timeText} [${e.levelTag}] ${e.source}: ${e.message}')
                      .join('\n');
                  Clipboard.setData(ClipboardData(text: text));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('日志已复制')),
                  );
                },
                icon: const Icon(Icons.copy_all_outlined),
              ),
              IconButton(
                tooltip: '清空',
                onPressed: () => ref.read(logProvider.notifier).clear(),
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
            ],
          ),
        ),
        Expanded(
          child: reversed.isEmpty
              ? Center(child: Text('暂无日志', style: TextStyle(color: scheme.outline)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  itemCount: reversed.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.25),
                  ),
                  itemBuilder: (context, i) {
                    final e = reversed[i];
                    final color = _levelColor(e.level);
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.timeText,
                              style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  color: scheme.outline)),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(e.levelTag,
                                style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: DefaultTextStyle.of(context).style.copyWith(fontSize: 12.5),
                                children: [
                                  TextSpan(
                                      text: '${e.source}  ',
                                      style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600)),
                                  TextSpan(text: e.message),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
