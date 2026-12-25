import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';
import '../providers/app_providers.dart';
import '../views/dashboard/dashboard_view.dart';
import '../views/nodes/nodes_view.dart';
import '../views/settings/settings_view.dart';
import '../widgets/app_card.dart';
import '../widgets/app_icons.dart';
import '../widgets/fade_indexed_stack.dart';

/// Three destinations: dashboard, nodes and settings. Configuration import and
/// the live log now live inside settings as pushed pages.
class RootScaffold extends ConsumerStatefulWidget {
  const RootScaffold({super.key});

  static const _items = <_NavItemData>[
    _NavItemData('仪表盘', AppIconName.home),
    _NavItemData('节点', AppIconName.nodesNav),
    _NavItemData('设置', AppIconName.settings),
  ];

  @override
  ConsumerState<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends ConsumerState<RootScaffold>
    with WidgetsBindingObserver {
  static const MethodChannel _tileChannel = MethodChannel(
    'com.f1ow.slike.app/tile',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tileChannel.setMethodCallHandler(_handleTileCall);
    _consumePendingTileToggle();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestNotificationPermissionOnce();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tileChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    ref.read(appInForegroundProvider.notifier).set(foreground);
    ref.read(connectionProvider.notifier).setForeground(foreground);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      PaintingBinding.instance.imageCache.clearLiveImages();
    }
  }

  Future<void> _requestNotificationPermissionOnce() async {
    try {
      await _tileChannel.invokeMethod<bool>('requestNotificationPermission');
    } catch (_) {}
  }

  Future<dynamic> _handleTileCall(MethodCall call) async {
    if (!mounted) return null;
    switch (call.method) {
      case 'toggleVpn':
        await ref.read(connectionProvider.notifier).toggle();
      case 'networkChanged':
        ref.read(connectionProvider.notifier).handleNetworkChanged();
    }
    return null;
  }

  Future<void> _consumePendingTileToggle() async {
    try {
      final pending = await _tileChannel.invokeMethod<bool>(
        'consumePendingToggle',
      );
      if (pending == true && mounted) {
        await ref.read(connectionProvider.notifier).toggle();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      tabIndexProvider,
      (_, _) => FocusManager.instance.primaryFocus?.unfocus(),
    );
    final index = ref.watch(tabIndexProvider);
    const pages = <Widget>[DashboardView(), NodesView(), SettingsView()];
    return Scaffold(
      extendBody: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: AppGradients.page(context)),
        child: SafeArea(
          bottom: false,
          child: FadeIndexedStack(index: index, children: pages),
        ),
      ),
      bottomNavigationBar: _BottomBar(
        index: index,
        onSelect: (i) {
          if (i == index) return;
          FocusManager.instance.primaryFocus?.unfocus();
          HapticFeedback.selectionClick();
          ref.read(tabIndexProvider.notifier).set(i);
        },
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData(this.label, this.icon);

  final String label;
  final AppIconName icon;
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final scrimColor = dark ? AppColors.pageDarkBottom : AppColors.pageLightBottom;
    final barBg = dark
        ? AppColors.cardDark.withValues(alpha: 0.84)
        : AppColors.cardLight.withValues(alpha: 0.85);
    final barBorder = dark
        ? AppColors.separatorDark.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.92);
    final activePillBg = dark ? AppColors.toneDark : AppColors.cardLight;
    final activePillBorder = dark
        ? AppColors.separatorDark.withValues(alpha: 0.14)
        : AppColors.separatorLight.withValues(alpha: 0.06);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.42, 1.0],
          colors: [
            scrimColor.withValues(alpha: 0.0),
            scrimColor.withValues(alpha: 0.78),
            scrimColor,
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 14, 20, 10),
        child: SizedBox(
          height: 62,
          child: AppGlassSurface(
            radius: 22,
            color: barBg,
            border: BorderSide(color: barBorder, width: 1),
            shadows: AppShadows.floating(context),
            frosted: true,
            blurSigma: dark ? 22 : 20,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / 3;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: AppMotion.normal,
                      curve: AppMotion.enter,
                      left: itemWidth * index + 6,
                      width: itemWidth - 12,
                      top: 6,
                      height: 50,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: activePillBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: activePillBorder, width: 1),
                          boxShadow: AppShadows.pill(context),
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
                  child: AppIcon(
                    item.icon,
                    size: 24,
                    selected: selected,
                    muted: !selected,
                    color: selected ? null : foreground,
                    strokeWidth: 1.75,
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
