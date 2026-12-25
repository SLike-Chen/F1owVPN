import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../providers/session_providers.dart';
import '../../widgets/ui_moments.dart';

class SplashView extends ConsumerWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final session = ref.watch(sessionProvider);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 76),
            const SizedBox(height: 18),
            Text(
              'F1ow',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 18),
            SignalReturnLoader(width: 44, height: 10, color: scheme.onSurface),
            const SizedBox(height: 12),
            Text(
              session.status == SessionStatus.restoring ? '正在恢复会话…' : '正在启动…',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Swiss geometric monochrome F1 emblem with subtle breathing hairline ring.
class BrandMark extends StatefulWidget {
  const BrandMark({super.key, this.size = 58});

  final double size;

  @override
  State<BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<BrandMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final breath = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: dark ? AppColors.surfaceDark : AppColors.pageDark,
            borderRadius: BorderRadius.circular(widget.size * 0.24),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: 0.12),
              width: 1,
            ),
          ),
          child: CustomPaint(
            painter: _BrandMarkPainter(breath: breath),
          ),
        );
      },
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter({required this.breath});

  final double breath;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 108.0;
    const fg = Color(0xFFFAFAFA);

    canvas.drawCircle(
      Offset(54 * s, 54 * s),
      (34 + 2.2 * breath) * s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (1.2 * s).clamp(0.8, 2.0)
        ..color = fg.withValues(alpha: 0.20 + 0.10 * (1 - breath)),
    );
    canvas.drawCircle(
      Offset(54 * s, 54 * s),
      27 * s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (1.4 * s).clamp(0.9, 2.2)
        ..color = fg.withValues(alpha: 0.42),
    );

    final fill = Paint()
      ..color = fg
      ..style = PaintingStyle.fill;

    // F
    canvas.drawRect(Rect.fromLTWH(40 * s, 40 * s, 5.5 * s, 28 * s), fill);
    canvas.drawRect(Rect.fromLTWH(40 * s, 40 * s, 16.5 * s, 5.2 * s), fill);
    canvas.drawRect(Rect.fromLTWH(40 * s, 51.5 * s, 13 * s, 5 * s), fill);
    // 1
    canvas.drawRect(Rect.fromLTWH(62.2 * s, 40 * s, 5.4 * s, 28 * s), fill);
    final notch = Path()
      ..moveTo(58.4 * s, 45.4 * s)
      ..lineTo(62.2 * s, 40.0 * s)
      ..lineTo(62.2 * s, 45.4 * s)
      ..close();
    canvas.drawPath(notch, fill);
    // Signal dot
    canvas.drawCircle(Offset(78.0 * s, 30.0 * s), 2.6 * s, fill);
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter old) => old.breath != breath;
}
