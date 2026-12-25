import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';
import 'app_card.dart';
import 'ui_moments.dart';

/// One decimal at every size keeps the figure from jumping around as the
/// tunnel ramps up.
({double value, String unit}) splitSpeed(num bytesPerSec) {
  final kb = (bytesPerSec <= 0 ? 0 : bytesPerSec) / 1024;
  if (kb < 1024) return (value: kb, unit: 'KB/s');
  return (value: kb / 1024, unit: 'MB/s');
}

String formatTotalBytes(int bytes) {
  final b = bytes < 0 ? 0 : bytes;
  if (b < 1024) return '$b B';
  final kb = b / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  return '${(mb / 1024).toStringAsFixed(2)} GB';
}

class AnimatedSpeedFigure extends StatelessWidget {
  const AnimatedSpeedFigure({
    super.key,
    required this.bytesPerSec,
    required this.color,
    this.numberSize = 27,
    this.unitSize = 11,
  });

  final int bytesPerSec;
  final Color color;
  final double numberSize;
  final double unitSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: bytesPerSec.toDouble()),
      duration: AppMotion.figure,
      curve: AppMotion.enter,
      builder: (context, value, _) {
        final figure = splitSpeed(value);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            OdometerText(
              text: figure.value.toStringAsFixed(1),
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: numberSize,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 3),
            Text(
              figure.unit,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: unitSize,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Upload / download tile with a large live figure and a rolling sparkline
/// bleeding into the bottom edge, mirroring the FlClash speed cards.
class SpeedStatCard extends StatelessWidget {
  const SpeedStatCard({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.bytesPerSec,
    required this.totalBytes,
    required this.history,
  });

  final String label;
  final IconData icon;
  final Color color;
  final int bytesPerSec;
  final int totalBytes;
  final List<int> history;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final peak = history.fold<int>(
      bytesPerSec,
      (value, sample) => sample > value ? sample : value,
    );
    final peakFigure = splitSpeed(peak);
    return AppCard(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 68,
            child: RepaintBoundary(
              child: SpeedSparkline(values: history, color: color),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: appSurfaceColor(context),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: appCardBorder(context),
                          width: 1,
                        ),
                      ),
                      child: Icon(icon, size: 13, color: scheme.onSurface),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    LevelBars(
                      active: bytesPerSec > 0,
                      level: (bytesPerSec / (512 * 1024)).clamp(0.0, 1.0),
                      height: 12,
                      color: color,
                    ),
                    const Spacer(),
                    Text(
                      '峰值 ${peakFigure.value.toStringAsFixed(1)} ${peakFigure.unit}',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 9,
                        color: scheme.outline,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                AnimatedSpeedFigure(
                  bytesPerSec: bytesPerSec,
                  color: color,
                  numberSize: 26,
                ),
                const SizedBox(height: 3),
                Text(
                  '累计 ${formatTotalBytes(totalBytes)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.outline,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Smoothly morphs from the previous sample set to the new one, so the line
/// slides instead of snapping once per second.
class SpeedSparkline extends StatefulWidget {
  const SpeedSparkline({
    super.key,
    required this.values,
    required this.color,
  });

  final List<int> values;
  final Color color;

  @override
  State<SpeedSparkline> createState() => _SpeedSparklineState();
}

class _SpeedSparklineState extends State<SpeedSparkline>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );
  List<double> _from = const [];
  List<double> _to = const [];

  @override
  void initState() {
    super.initState();
    _to = widget.values.map((v) => v.toDouble()).toList(growable: false);
    _from = List<double>.filled(_to.length, 0);
    _controller.value = 1;
  }

  @override
  void didUpdateWidget(covariant SpeedSparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (listEquals(widget.values, oldWidget.values)) return;
    final current = List<double>.generate(_to.length, (i) {
      final t = AppMotion.enter.transform(_controller.value);
      return _lerpAt(_from, _to, i, t);
    });
    final next = widget.values.map((v) => v.toDouble()).toList(growable: false);
    _from = _align(current, next.length);
    _to = next;
    _controller.forward(from: 0);
  }

  static List<double> _align(List<double> values, int length) {
    if (values.length == length) return values;
    if (values.isEmpty) return List<double>.filled(length, 0);
    if (values.length > length) {
      return values.sublist(values.length - length);
    }
    return [
      ...List<double>.filled(length - values.length, values.first),
      ...values,
    ];
  }

  static double _lerpAt(List<double> from, List<double> to, int i, double t) {
    if (i >= to.length) return 0;
    final a = i < from.length ? from[i] : (from.isEmpty ? 0 : from.last);
    return a + (to[i] - a) * t;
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
        final t = AppMotion.enter.transform(_controller.value);
        final values = List<double>.generate(
          _to.length,
          (i) => _lerpAt(_from, _to, i, t),
          growable: false,
        );
        return CustomPaint(
          painter: _SparklinePainter(values: values, color: widget.color),
          size: Size.infinite,
        );
      },
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final bottom = size.height;
    final baseline = Paint()
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.16);
    canvas.drawLine(Offset(0, bottom - 0.5), Offset(size.width, bottom - 0.5),
        baseline);

    // A faint three-line grid keeps an idle card from reading as empty space.
    final grid = Paint()
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.055);
    for (var i = 1; i <= 3; i++) {
      final y = bottom * (1 - i * 0.24);
      for (var x = 0.0; x < size.width; x += 9) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 4, size.width), y),
          grid,
        );
      }
    }

    if (values.length < 2) return;
    const minScale = 12 * 1024.0;
    var peak = minScale;
    for (final v in values) {
      if (v > peak) peak = v;
    }
    final top = 6.0;
    final usable = bottom - top;
    final step = size.width / (values.length - 1);

    final points = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          i * step,
          bottom - (values[i] / peak).clamp(0.0, 1.0) * usable,
        ),
    ];

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final point = points[i];
      final mid = Offset((prev.dx + point.dx) / 2, (prev.dy + point.dy) / 2);
      line.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    line.lineTo(points.last.dx, points.last.dy);

    final fill = Path.from(line)
      ..lineTo(points.last.dx, bottom)
      ..lineTo(points.first.dx, bottom)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.30),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: 0.9),
    );

    final last = points.last;
    canvas.drawCircle(
      last,
      4.5,
      Paint()..color = color.withValues(alpha: 0.18),
    );
    canvas.drawCircle(last, 2.2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.color != color || !listEquals(old.values, values);
}
