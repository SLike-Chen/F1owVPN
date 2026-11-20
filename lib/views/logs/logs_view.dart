import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../models/log_entry.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_icons.dart';

class LogsView extends ConsumerWidget {
  const LogsView({super.key});

  Color _levelColor(LogLevel l) => switch (l) {
    LogLevel.debug => const Color(0xFF90A4AE),
    LogLevel.info => AppColors.info,
    LogLevel.warning => AppColors.warning,
    LogLevel.error => AppColors.danger,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(logProvider);
    final scheme = Theme.of(context).colorScheme;
    final reversed = logs.reversed.toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: Row(
            children: [
              Text(
                '日志',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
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
                  '${logs.length}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const Spacer(),
              _LogAction(
                tooltip: '复制',
                icon: AppIconName.copy,
                onPressed: () {
                  final text = logs
                      .map(
                        (e) =>
                            '${e.timeText} [${e.levelTag}] ${e.source}: ${e.message}',
                      )
                      .join('\n');
                  Clipboard.setData(ClipboardData(text: text));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('日志已复制')));
                },
              ),
              const SizedBox(width: 8),
              _LogAction(
                tooltip: '清空',
                icon: AppIconName.trash,
                onPressed: () => ref.read(logProvider.notifier).clear(),
              ),
            ],
          ),
        ),
        Expanded(
          child: reversed.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        AppIconName.logs,
                        size: 44,
                        color: scheme.outline,
                        muted: true,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '暂无日志',
                        style: TextStyle(color: scheme.outline, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '连接节点后会显示隧道日志',
                        style: TextStyle(color: scheme.outline, fontSize: 10.5),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                  itemCount: reversed.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.25),
                  ),
                  itemBuilder: (context, i) {
                    final entry = reversed[i];
                    final color = _levelColor(entry.level);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.timeText,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              color: scheme.outline,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            margin: const EdgeInsets.only(top: 1),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              entry.levelTag,
                              style: TextStyle(
                                fontSize: 8.5,
                                color: color,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: DefaultTextStyle.of(context).style
                                    .copyWith(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: scheme.onSurface,
                                    ),
                                children: [
                                  TextSpan(
                                    text: '${entry.source}  ',
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(text: entry.message),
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

class _LogAction extends StatelessWidget {
  const _LogAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final AppIconName icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: AppIcon(icon, size: 21),
        style: IconButton.styleFrom(
          backgroundColor: appToneColor(context),
          foregroundColor: scheme.onSurfaceVariant,
          minimumSize: const Size.square(38),
          fixedSize: const Size.square(38),
          padding: EdgeInsets.zero,
        ),
      ),
    );
  }
}
