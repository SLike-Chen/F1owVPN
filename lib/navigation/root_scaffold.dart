import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';
import '../providers/app_providers.dart';
import '../views/configs/configs_view.dart';
import '../views/dashboard/dashboard_view.dart';
import '../views/logs/logs_view.dart';
import '../views/nodes/nodes_view.dart';
import '../widgets/app_card.dart';
import '../widgets/fade_indexed_stack.dart';

class RootScaffold extends ConsumerWidget {
  const RootScaffold({super.key});

  static const _items = <_NavItemData>[
    _NavItemData('仪表盘', Icons.dashboard_outlined, Icons.dashboard_rounded),
    _NavItemData('节点', Icons.public_outlined, Icons.public_rounded),
    _NavItemData('配置', Icons.tune_outlined, Icons.tune_rounded),
    _NavItemData('日志', Icons.receipt_long_outlined, Icons.receipt_long_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(tabIndexProvider);
    const pages = <Widget>[
      DashboardView(),
      NodesView(),
      ConfigsView(),
      LogsView(),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FadeIndexedStack(index: index, children: pages),
      ),
      bottomNavigationBar: _BottomBar(
        index: index,
        onSelect: (i) {
          if (i == index) return;
          HapticFeedback.selectionClick();
          ref.read(tabIndexProvider.notifier).set(i);
        },
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: appCardColor(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: appCardBorder(context)),
          boxShadow: AppShadows.card(context),
        ),
        child: Row(
          children: [
            for (var i = 0; i < RootScaffold._items.length; i++)
              Expanded(
                child: _NavButton(
                  item: RootScaffold._items[i],
                  selected: i == index,
                  color: scheme.primary,
                  onTap: () => onSelect(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final _NavItemData item;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? color : scheme.onSurfaceVariant;
    return PressableScale(
      pressedScale: 0.94,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: AppMotion.normal,
                curve: AppMotion.enter,
                width: selected ? 44 : 34,
                height: 26,
                decoration: BoxDecoration(
                  color: selected
                      ? color.withValues(alpha: 0.13)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: AnimatedScale(
                  scale: selected ? 1.04 : 1,
                  duration: AppMotion.normal,
                  curve: AppMotion.spring,
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 19,
                    color: foreground,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: AppMotion.normal,
                curve: AppMotion.enter,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 1.2,
                  fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                  color: foreground,
                  letterSpacing: 0.1,
                ),
                child: Text(item.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
