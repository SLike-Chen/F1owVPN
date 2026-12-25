import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';
import 'app_icons.dart';

/// Wraps a tap target with a short spring press: down quickly, release with a
/// slight overshoot. Uses [Listener] so it composes with [InkWell] without
/// stealing the gesture arena.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.pressedScale = 0.97,
  });

  final Widget child;
  final bool enabled;
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1,
        duration: _pressed ? AppMotion.fast : AppMotion.normal,
        curve: _pressed ? AppMotion.exit : AppMotion.spring,
        child: widget.child,
      ),
    );
  }
}

/// The single card surface used across F1ow: 24px corners, hairline border,
/// soft ambient shadow, optional tinted gradient.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.onTap,
    this.color,
    this.gradient,
    this.border,
    this.radius = AppRadius.card,
    this.clipBehavior = Clip.antiAlias,
    this.shadows,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final BorderSide? border;
  final double radius;
  final Clip clipBehavior;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);
    final card = AppGlassSurface(
      radius: radius,
      color: color,
      gradient: gradient,
      border: border,
      shadows: shadows,
      clipBehavior: clipBehavior,
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: shape,
                splashColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
                highlightColor: Colors.transparent,
                child: content,
              ),
            ),
    );

    if (onTap == null) return card;
    return PressableScale(child: card);
  }
}

/// Frosted, translucent surface shared by cards, grouped lists and the nav bar.
///
/// Only applies an expensive [BackdropFilter] when [frosted] is true (e.g.
/// the floating navigation bar); scrolling cards skip the blur layer so list
/// scrolling stays smooth.
class AppGlassSurface extends StatelessWidget {
  const AppGlassSurface({
    super.key,
    required this.child,
    this.radius = AppRadius.card,
    this.color,
    this.gradient,
    this.border,
    this.shadows,
    this.clipBehavior = Clip.antiAlias,
    this.frosted = false,
    this.blurSigma = 16,
  });

  final Widget child;
  final double radius;
  final Color? color;
  final Gradient? gradient;
  final BorderSide? border;
  final List<BoxShadow>? shadows;
  final Clip clipBehavior;
  final bool frosted;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final effectiveGradient =
        gradient ??
        ((color == null && !frosted && dark) ? AppGradients.glass(context) : null);
    final baseColor = color ?? appCardColor(context);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: effectiveGradient == null ? baseColor : null,
        gradient: effectiveGradient,
        borderRadius: shape,
        border: Border.fromBorderSide(
          border ?? BorderSide(color: appCardBorder(context), width: 1),
        ),
      ),
      child: child,
    );
    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: shadows ?? AppShadows.card(context),
        ),
        child: ClipRRect(
          borderRadius: shape,
          clipBehavior: clipBehavior,
          child: frosted
              ? BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                  ),
                  child: surface,
                )
              : surface,
        ),
      ),
    );
  }
}

/// Soft rounded icon backdrop unifying card headers (28×28, r8) and settings
/// list rows (32×32, r10).
class AppIconBadge extends StatelessWidget {
  const AppIconBadge({
    super.key,
    required this.icon,
    this.size = 28,
    this.radius = 8,
    this.iconSize = 16,
    this.color,
    this.backgroundColor,
    this.borderColor,
  });

  final AppIconName icon;
  final double size;
  final double radius;
  final double iconSize;
  final Color? color;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? appBadgeColor(context),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? appCardBorder(context),
          width: 1,
        ),
      ),
      child: Center(
        child: AppIcon(icon, size: iconSize, color: color),
      ),
    );
  }
}

/// Title row for a card. Every section header glyph sits inside a soft rounded
/// [AppIconBadge] for consistent visual rhythm.
class AppCardHeader extends StatelessWidget {
  const AppCardHeader({
    super.key,
    required this.title,
    this.icon,
    this.tint,
    this.trailing,
    this.subtitle,
  });

  final String title;
  final AppIconName? icon;
  final Color? tint;
  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = tint ?? scheme.onSurface;
    return Row(
      children: [
        if (icon != null) ...[
          AppIconBadge(
            icon: icon!,
            size: 28,
            radius: 8,
            iconSize: 16,
            color: color,
          ),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                  color: scheme.onSurface,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Small rounded label used for status, protocol, delay and totals.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.background,
    this.onTap,
    this.dense = false,
    this.trailing,
  });

  final String label;
  final AppIconName? icon;
  final Color? color;
  final Color? background;
  final VoidCallback? onTap;
  final bool dense;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = color ?? scheme.onSurfaceVariant;
    final bg = background ?? fg.withValues(alpha: 0.08);
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: fg.withValues(alpha: 0.16), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: dense ? 13 : 15, color: fg, muted: true),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: fg,
              fontSize: dense ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 2), trailing!],
        ],
      ),
    );
    if (onTap == null) return content;
    return PressableScale(
      pressedScale: 0.95,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: content,
        ),
      ),
    );
  }
}

/// Fade + slight scale, the default transition for status glyphs and labels.
class FadeScaleSwitcher extends StatelessWidget {
  const FadeScaleSwitcher({
    super.key,
    required this.child,
    this.duration = AppMotion.normal,
    this.alignment = Alignment.center,
  });

  final Widget child;
  final Duration duration;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.spring,
      switchOutCurve: AppMotion.exit,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// A status dot that breathes while the tunnel is live.
class PulseDot extends StatefulWidget {
  const PulseDot({
    super.key,
    required this.color,
    this.size = 8,
    this.active = true,
  });

  final Color color;
  final double size;
  final bool active;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant PulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            if (widget.active)
              Container(
                width: widget.size * (1.6 + 0.5 * t),
                height: widget.size * (1.6 + 0.5 * t),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(alpha: 0.14 * (1 - t) + 0.06),
                ),
              ),
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// iOS-style inset grouped container: one rounded surface, hairline dividers
/// between rows, optional section caption above and footnote below.
class AppGroup extends StatelessWidget {
  const AppGroup({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.padding = EdgeInsets.zero,
    this.dividerIndent = 58,
  });

  final List<Widget> children;
  final String? header;
  final String? footer;
  final EdgeInsetsGeometry padding;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Divider(
            height: 0.6,
            thickness: 0.6,
            indent: dividerIndent,
            endIndent: 16,
            color: appSeparatorColor(context),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              header!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        AppGlassSurface(
          child: Padding(
            padding: padding,
            child: Column(children: rows),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              footer!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// A single tappable row inside [AppGroup].
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    required this.title,
    this.icon,
    this.iconColor,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = false,
    this.destructive = false,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 14, 12),
  });

  final String title;
  final AppIconName? icon;
  final Color? iconColor;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool destructive;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = destructive ? scheme.error : (iconColor ?? scheme.onSurface);
    final content = Padding(
      padding: padding,
      child: Row(
        children: [
          if (icon != null) ...[
            AppIconBadge(
              icon: icon!,
              size: 32,
              radius: 10,
              iconSize: 18,
              color: tint,
              backgroundColor: destructive
                  ? scheme.error.withValues(alpha: 0.10)
                  : null,
              borderColor: destructive
                  ? scheme.error.withValues(alpha: 0.16)
                  : null,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                    color: destructive ? scheme.error : scheme.onSurface,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          if (showChevron) ...[
            const SizedBox(width: 6),
            AppIcon(
              AppIconName.chevronRight,
              size: 16,
              color: scheme.outline,
              muted: true,
              strokeWidth: 1.9,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        highlightColor: scheme.onSurface.withValues(alpha: 0.04),
        child: content,
      ),
    );
  }
}
