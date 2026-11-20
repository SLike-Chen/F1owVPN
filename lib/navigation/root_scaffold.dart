import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';
import '../providers/app_providers.dart';
import '../views/dashboard/dashboard_view.dart';
import '../views/nodes/nodes_view.dart';
import '../views/settings/settings_view.dart';
import '../widgets/app_card.dart';
import '../widgets/fade_indexed_stack.dart';

/// Three destinations: home, nodes and settings. Configuration import and the
/// live log now live inside settings as pushed pages.
class RootScaffold extends ConsumerWidget {
  const RootScaffold({super.key});

  static const _items = <_NavItemData>[
    _NavItemData('首页', Icons.house_outlined, Icons.house_rounded),
    _NavItemData('节点', Icons.public_outlined, Icons.public_rounded),
    _NavItemData('设置', Icons.settings_outlined, Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(tabIndexProvider);
    const pages = <Widget>[
      DashboardView(),
      NodesView(),
      SettingsView(),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: (dark ? AppColors.cardDark : AppColors.cardLight)
                  .withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: appCardBorder(context)),
              boxShadow: AppShadows.card(context),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / 3;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: AppMotion.normal,
                      curve: AppMotion.enter,
                      left: itemWidth * index + itemWidth * 0.16,
                      width: itemWidth * 0.68,
                      top: 8,
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    Row(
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
                  ],
                );
              },
            ),
          ),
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
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: PressableScale(
        pressedScale: 0.94,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.06 : 1,
                  duration: AppMotion.normal,
                  curve: AppMotion.spring,
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 22,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedDefaultTextStyle(
                  duration: AppMotion.normal,
                  curve: AppMotion.enter,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: foreground,
                    letterSpacing: 0.1,
                  ),
                  child: Text(item.label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
