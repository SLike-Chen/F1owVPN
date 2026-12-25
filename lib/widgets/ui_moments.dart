import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';

/// UI Moments inspired micro-interaction primitives (`guanmo-ai/ui-moments`, MIT).
///
/// 1. [InkSwitch] — ink-spill toggle switch
/// 2. [OdometerText] — rolling digit odometer readout
/// 3. [LevelBars] — live animated signal/throughput bars
/// 4. [SignalReturnLoader] — bouncing pulse loader for probing/connecting
/// 5. [InlineCopyButton] — copy button that morphs inline to "copied"
/// 6. [HoldToConfirmButton] — press-and-hold confirmation with micro-tremble
/// 7. [SwipeToConfirmBar] — drag-to-confirm capsule with chevron cues
/// 8. [PlanPickerCard] — crisp 1.5px bordered card with top-right check badge

// ---------------------------------------------------------------------------
// 1. InkSwitch
// ---------------------------------------------------------------------------
class InkSwitch extends StatefulWidget {
  const InkSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 44,
    this.height = 24,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final double width;
  final double height;

  @override
  State<InkSwitch> createState() => _InkSwitchState();
}

class _InkSwitchState extends State<InkSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: widget.value ? 1.0 : 0.0,
  );

  @override
  void didUpdateWidget(covariant InkSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      if (widget.value) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    final cb = widget.onChanged;
    if (cb == null) return;
    HapticFeedback.selectionClick();
    cb(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final offTrack = appSurfaceColor(context);
    final onTrack = scheme.primary;
    final offThumb = appCardColor(context);
    final onThumb = scheme.onPrimary;
    final borderColor = widget.value
        ? scheme.primary
        : appStrongBorder(context);

    return Semantics(
      toggled: widget.value,
      button: true,
      enabled: widget.onChanged != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: Opacity(
          opacity: widget.onChanged == null ? 0.45 : 1.0,
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = _ctrl.value;
                final slideT = AppMotion.spring.transform(t).clamp(-0.08, 1.08);
                final inkT = AppMotion.enter.transform(t);
                final thumbSize = widget.height - 6;
                final travel = widget.width - thumbSize - 6;
                final thumbLeft = 3 + travel * slideT;

                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: CustomPaint(
                      painter: _InkSwitchPainter(
                        offTrack: offTrack,
                        onTrack: onTrack,
                        inkProgress: inkT,
                        originX: 3 + thumbSize / 2,
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            left: thumbLeft,
                            top: 3,
                            width: thumbSize,
                            height: thumbSize,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color.lerp(offThumb, onThumb, inkT),
                                border: Border.all(
                                  color: Color.lerp(
                                    scheme.onSurface.withValues(alpha: 0.18),
                                    Colors.transparent,
                                    inkT,
                                  )!,
                                  width: 1,
                                ),
                              ),
                              child: Center(
                                child: Opacity(
                                  opacity: (1 - inkT).clamp(0.0, 1.0),
                                  child: Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _InkSwitchPainter extends CustomPainter {
  const _InkSwitchPainter({
    required this.offTrack,
    required this.onTrack,
    required this.inkProgress,
    required this.originX,
  });

  final Color offTrack;
  final Color onTrack;
  final double inkProgress;
  final double originX;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = offTrack);
    if (inkProgress <= 0.001) return;
    final maxRadius = math.sqrt(
      size.width * size.width + size.height * size.height,
    );
    canvas.drawCircle(
      Offset(originX, size.height / 2),
      maxRadius * inkProgress,
      Paint()..color = onTrack,
    );
  }

  @override
  bool shouldRepaint(covariant _InkSwitchPainter old) =>
      old.inkProgress != inkProgress ||
      old.offTrack != offTrack ||
      old.onTrack != onTrack;
}

// ---------------------------------------------------------------------------
// 2. OdometerText
// ---------------------------------------------------------------------------
class OdometerText extends StatelessWidget {
  const OdometerText({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(milliseconds: 260),
  });

  final String text;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final tabularStyle = style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final chars = text.split('');
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        for (var i = 0; i < chars.length; i++)
          _isDigit(chars[i])
              ? _OdometerDigit(
                  key: ValueKey('d_${chars.length - i}'),
                  digit: chars[i],
                  style: tabularStyle,
                  duration: duration,
                )
              : Text(chars[i], style: tabularStyle),
      ],
    );
  }

  static bool _isDigit(String ch) =>
      ch.length == 1 && ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
}

class _OdometerDigit extends StatelessWidget {
  const _OdometerDigit({
    super.key,
    required this.digit,
    required this.style,
    required this.duration,
  });

  final String digit;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: AppMotion.enter,
        switchOutCurve: AppMotion.exit,
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == ValueKey(digit);
          final fade = isIncoming
              ? CurvedAnimation(
                  parent: animation,
                  curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
                )
              : CurvedAnimation(
                  parent: animation,
                  curve: const Interval(0.0, 0.55, curve: Curves.easeIn),
                );
          final slide = Tween<Offset>(
            begin: isIncoming ? const Offset(0, 0.55) : const Offset(0, -0.55),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: fade,
            child: SlideTransition(position: slide, child: child),
          );
        },
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.center,
          children: [...previousChildren, ?currentChild],
        ),
        child: Text(digit, key: ValueKey(digit), style: style),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. LevelBars
// ---------------------------------------------------------------------------
class LevelBars extends StatefulWidget {
  const LevelBars({
    super.key,
    required this.active,
    this.level = 0.0,
    this.barCount = 5,
    this.height = 14,
    this.color,
  });

  final bool active;
  final double level;
  final int barCount;
  final double height;
  final Color? color;

  @override
  State<LevelBars> createState() => _LevelBarsState();
}

class _LevelBarsState extends State<LevelBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant LevelBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final barColor = widget.color ?? scheme.onSurface;
    final clamped = widget.level.clamp(0.0, 1.0);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final phase = _ctrl.value * math.pi * 2;
        return SizedBox(
          height: widget.height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < widget.barCount; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                _buildBar(i, phase, clamped, barColor),
              ],
            ],
          ),
        );
      },
    );
  }

  static const List<double> _idleProfile = [0.24, 0.38, 0.28, 0.44, 0.26];

  Widget _buildBar(int i, double phase, double level, Color barColor) {
    final idleFraction = _idleProfile[i % _idleProfile.length];
    final h = widget.active
        ? widget.height *
              (0.24 +
                  0.76 *
                      (0.35 + 0.65 * level) *
                      (0.45 + 0.55 * (0.5 + 0.5 * math.sin(phase + i * 0.9))))
        : widget.height * idleFraction;
    return Container(
      width: 2.5,
      height: h.clamp(2.5, widget.height),
      decoration: BoxDecoration(
        color: widget.active ? barColor : barColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. SignalReturnLoader
// ---------------------------------------------------------------------------
class SignalReturnLoader extends StatefulWidget {
  const SignalReturnLoader({
    super.key,
    this.width = 24,
    this.height = 10,
    this.color,
  });

  final double width;
  final double height;
  final Color? color;

  @override
  State<SignalReturnLoader> createState() => _SignalReturnLoaderState();
}

class _SignalReturnLoaderState extends State<SignalReturnLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color ?? Theme.of(context).colorScheme.onSurface;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => CustomPaint(
        size: Size(widget.width, widget.height),
        painter: _SignalReturnPainter(
          progress: Curves.easeInOut.transform(_ctrl.value),
          color: c,
        ),
      ),
    );
  }
}

class _SignalReturnPainter extends CustomPainter {
  const _SignalReturnPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final trackPaint = Paint()
      ..color = color.withValues(alpha: 0.20)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(1, y), Offset(size.width - 1, y), trackPaint);

    final segLen = size.width * 0.36;
    final start = (size.width - segLen) * progress;
    final pulsePaint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(start, y), Offset(start + segLen, y), pulsePaint);
  }

  @override
  bool shouldRepaint(covariant _SignalReturnPainter old) =>
      old.progress != progress || old.color != color;
}

// ---------------------------------------------------------------------------
// 5. InlineCopyButton
// ---------------------------------------------------------------------------
class InlineCopyButton extends StatefulWidget {
  const InlineCopyButton({
    super.key,
    required this.textToCopy,
    this.label = '复制',
    this.copiedLabel = '已复制',
    this.compact = false,
  });

  final String textToCopy;
  final String label;
  final String copiedLabel;
  final bool compact;

  @override
  State<InlineCopyButton> createState() => _InlineCopyButtonState();
}

class _InlineCopyButtonState extends State<InlineCopyButton> {
  bool _copied = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.textToCopy));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = _copied ? scheme.primary : appSurfaceColor(context);
    final fg = _copied ? scheme.onPrimary : scheme.onSurface;
    final borderColor = _copied ? scheme.primary : appCardBorder(context);

    return PressableScaleCopy(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: _copy,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.enter,
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 8 : 11,
              vertical: widget.compact ? 3 : 6,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.spring,
              switchOutCurve: AppMotion.exit,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: Row(
                key: ValueKey(_copied),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _copied ? Icons.check_rounded : Icons.copy_rounded,
                    size: widget.compact ? 11 : 13,
                    color: fg,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _copied ? widget.copiedLabel : widget.label,
                    style: TextStyle(
                      fontSize: widget.compact ? 10 : 12,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PressableScaleCopy extends StatefulWidget {
  const PressableScaleCopy({super.key, required this.child});
  final Widget child;

  @override
  State<PressableScaleCopy> createState() => _PressableScaleCopyState();
}

class _PressableScaleCopyState extends State<PressableScaleCopy> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.spring,
        child: widget.child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 6. HoldToConfirmButton
// ---------------------------------------------------------------------------
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.holdDuration = const Duration(milliseconds: 800),
    this.destructive = false,
  });

  final String label;
  final VoidCallback onConfirmed;
  final Duration holdDuration;
  final bool destructive;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: widget.holdDuration,
  );
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_completed) {
        _completed = true;
        HapticFeedback.mediumImpact();
        widget.onConfirmed();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _startHold() {
    if (_completed) return;
    _ctrl.forward();
  }

  void _cancelHold() {
    if (_completed) return;
    _ctrl.animateBack(
      0,
      duration: const Duration(milliseconds: 180),
      curve: AppMotion.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fillColor = widget.destructive ? AppColors.danger : scheme.primary;
    final idleFg = widget.destructive ? AppColors.danger : scheme.onSurface;
    final activeFg = widget.destructive ? Colors.white : scheme.onPrimary;

    return Semantics(
      button: true,
      label: widget.label,
      child: Listener(
        onPointerDown: (_) => _startHold(),
        onPointerUp: (_) => _cancelHold(),
        onPointerCancel: (_) => _cancelHold(),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value;
            final tremble = t > 0.75
                ? math.sin((t - 0.75) * math.pi * 24) * 2.0
                : 0.0;
            final textColor = t > 0.52 ? activeFg : idleFg;
            return Transform.translate(
              offset: Offset(tremble, 0),
              child: Container(
                height: 44,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: appSurfaceColor(context),
                  borderRadius: BorderRadius.circular(AppRadius.block),
                  border: Border.all(
                    color: fillColor.withValues(alpha: t > 0 ? 0.9 : 0.45),
                    width: 1,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: t.clamp(0.0, 1.0),
                        child: ColoredBox(color: fillColor),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text(
                        widget.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 7. SwipeToConfirmBar
// ---------------------------------------------------------------------------
class SwipeToConfirmBar extends StatefulWidget {
  const SwipeToConfirmBar({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.height = 54,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onConfirmed;
  final double height;
  final bool destructive;

  @override
  State<SwipeToConfirmBar> createState() => _SwipeToConfirmBarState();
}

class _SwipeToConfirmBarState extends State<SwipeToConfirmBar>
    with SingleTickerProviderStateMixin {
  double _progress = 0.0;
  bool _confirmed = false;
  late final AnimationController _chevronCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _chevronCtrl.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details, double maxTravel) {
    if (_confirmed || maxTravel <= 0) return;
    setState(() {
      _progress = (_progress + details.delta.dx / maxTravel).clamp(0.0, 1.0);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (_confirmed) return;
    if (_progress >= 0.85) {
      setState(() {
        _progress = 1.0;
        _confirmed = true;
      });
      HapticFeedback.mediumImpact();
      widget.onConfirmed();
    } else {
      setState(() => _progress = 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final thumbColor = widget.destructive ? AppColors.danger : scheme.primary;
    final thumbFg = widget.destructive ? Colors.white : scheme.onPrimary;
    final thumbSize = widget.height - 8;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel = math.max(0.0, constraints.maxWidth - thumbSize - 8);
        return Container(
          height: widget.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: appSurfaceColor(context),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: appStrongBorder(context), width: 1),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: (_progress + 0.08).clamp(0.0, 1.0),
                  child: ColoredBox(
                    color: thumbColor.withValues(alpha: 0.14 * _progress),
                  ),
                ),
              ),
              Opacity(
                opacity: (1 - _progress * 1.4).clamp(0.0, 1.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    AnimatedBuilder(
                      animation: _chevronCtrl,
                      builder: (context, _) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 3; i++)
                              Opacity(
                                opacity: (0.25 +
                                        0.75 *
                                            (0.5 +
                                                0.5 *
                                                    math.sin(
                                                      _chevronCtrl.value *
                                                              math.pi *
                                                              2 -
                                                          i * 0.9,
                                                    )))
                                    .clamp(0.2, 1.0),
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              AnimatedPositioned(
                duration: _progress == 0.0 || _progress == 1.0
                    ? AppMotion.normal
                    : Duration.zero,
                curve: AppMotion.spring,
                left: 4 + maxTravel * _progress,
                top: 4,
                width: thumbSize,
                height: thumbSize,
                child: GestureDetector(
                  onHorizontalDragUpdate: (d) => _onDragUpdate(d, maxTravel),
                  onHorizontalDragEnd: _onDragEnd,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: thumbColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _confirmed
                          ? Icons.check_rounded
                          : Icons.arrow_forward_rounded,
                      size: 20,
                      color: thumbFg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 8. PlanPickerCard
// ---------------------------------------------------------------------------
class PlanPickerCard extends StatelessWidget {
  const PlanPickerCard({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    this.radius = AppRadius.block,
    this.filled = false,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderColor = selected
        ? scheme.primary
        : appRecessedBorder(context);
    final bgColor = selected
        ? (filled ? scheme.primary : appCardColor(context))
        : appSurfaceColor(context);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.enter,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: borderColor,
              width: selected ? (filled ? 1.0 : 1.5) : 1.0,
            ),
            boxShadow: selected ? AppShadows.pill(context) : const [],
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(radius),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              borderRadius: BorderRadius.circular(radius),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
        if (selected)
          Positioned(
            top: -4,
            right: -4,
            child: IgnorePointer(
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: filled ? AppColors.connected : scheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: appCardColor(context),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 10,
                  color: filled ? Colors.white : scheme.onPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 9. NodeNameLabel (replaces trailing 🆕 emoji with crisp monochrome NEW pill)
// ---------------------------------------------------------------------------
class NodeNameLabel extends StatelessWidget {
  const NodeNameLabel(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  final String text;
  final TextStyle? style;
  final int maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    final hasNew = text.contains('🆕');
    final clean = hasNew
        ? text.replaceAll('🆕', '').replaceAll(RegExp(r'\s{2,}'), ' ').trim()
        : text;
    if (!hasNew) {
      return Text(clean, maxLines: maxLines, overflow: overflow, style: style);
    }
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            clean,
            maxLines: maxLines,
            overflow: overflow,
            style: style,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: appSurfaceColor(context),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: appStrongBorder(context), width: 1),
          ),
          child: Text(
            'NEW',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8.5,
              height: 1.0,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
