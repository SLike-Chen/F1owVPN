import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';

/// Pure Swiss geometric monochrome icon set matching the UI Moments aesthetic.
///
/// Painted strictly on a 24×24 grid with crisp rounded strokes (`1.75px`) and
/// solid filled media glyphs (`play`, `pause`, `stop`). Zero decorative dots
/// or legacy brand blue.
enum AppIconName {
  control,
  status,
  play,
  pause,
  stop,
  speed,
  transfer,
  upload,
  download,
  node,
  protocol,
  ipsec,
  openvpn,
  tlsHttps,
  tlsSmtp,
  ssh,
  recent,
  security,
  account,
  refresh,
  key,
  logout,
  config,
  logs,
  defaultProtocol,
  advanced,
  wireguard,
  opensource,
  about,
  home,
  nodesNav,
  settings,
  search,
  close,
  check,
  checkCircle,
  chevronRight,
  chevronDown,
  star,
  starFilled,
  error,
  info,
  wifiOff,
  eye,
  eyeOff,
  copy,
  trash,
  edit,
  file,
  imageOff,
  sort,
  protocolGuide,
  splitTunnel,
  theme,
}

class AppIconPalette {
  const AppIconPalette({
    required this.line,
    required this.accent,
    required this.soft,
    required this.danger,
  });

  final Color line;
  final Color accent;
  final Color soft;
  final Color danger;

  static AppIconPalette of(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const AppIconPalette(
        line: Color(0xFFF1F5F9),
        accent: Color(0xFF8B9BB4),
        soft: Color(0xFF1B2230),
        danger: AppColors.danger,
      );
    }
    return const AppIconPalette(
      line: Color(0xFF111827),
      accent: Color(0xFF64748B),
      soft: Color(0xFFEFF3F8),
      danger: AppColors.danger,
    );
  }
}

/// A crisp monochrome vector icon drawn on a 24×24 grid.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.name, {
    super.key,
    this.size = 22,
    this.selected = false,
    this.muted = false,
    this.color,
    this.strokeWidth = 1.75,
    this.semanticLabel,
  });

  final AppIconName name;
  final double size;
  final bool selected;
  final bool muted;
  final Color? color;
  final double strokeWidth;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = AppIconPalette.of(context);
    final resolved = color ??
        switch (name) {
          AppIconName.logout || AppIconName.error => palette.danger,
          AppIconName.starFilled => AppColors.favorite,
          _ when selected => palette.line,
          _ when muted => palette.accent,
          _ => palette.line,
        };

    final widget = CustomPaint(
      size: Size.square(size),
      painter: _MonoIconPainter(
        name: name,
        color: resolved,
        strokeWidth: strokeWidth,
      ),
    );
    if (semanticLabel == null) return widget;
    return Semantics(label: semanticLabel, image: true, child: widget);
  }
}

class _MonoIconPainter extends CustomPainter {
  const _MonoIconPainter({
    required this.name,
    required this.color,
    required this.strokeWidth,
  });

  final AppIconName name;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    switch (name) {
      case AppIconName.play:
        final p = Path()
          ..moveTo(8.2, 6.2)
          ..lineTo(18.6, 12.0)
          ..lineTo(8.2, 17.8)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(
          p,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeJoin = StrokeJoin.round,
        );

      case AppIconName.pause:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(6.8, 6.0, 3.6, 12.0),
            const Radius.circular(1.2),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13.6, 6.0, 3.6, 12.0),
            const Radius.circular(1.2),
          ),
          fill,
        );

      case AppIconName.stop:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(7.0, 7.0, 10.0, 10.0),
            const Radius.circular(2.2),
          ),
          fill,
        );

      case AppIconName.home:
        final roof = Path()
          ..moveTo(4.0, 10.8)
          ..lineTo(12.0, 4.4)
          ..lineTo(20.0, 10.8);
        canvas.drawPath(roof, stroke);
        final body = Path()
          ..moveTo(6.2, 10.2)
          ..lineTo(6.2, 19.0)
          ..lineTo(17.8, 19.0)
          ..lineTo(17.8, 10.2);
        canvas.drawPath(body, stroke);
        canvas.drawLine(const Offset(10.0, 19.0), const Offset(10.0, 14.0), stroke);
        canvas.drawLine(const Offset(10.0, 14.0), const Offset(14.0, 14.0), stroke);
        canvas.drawLine(const Offset(14.0, 14.0), const Offset(14.0, 19.0), stroke);

      case AppIconName.nodesNav:
      case AppIconName.node:
        canvas.drawCircle(const Offset(12, 12), 8.2, stroke);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(12, 12), width: 7.4, height: 16.4),
          stroke,
        );
        canvas.drawLine(const Offset(4.2, 12), const Offset(19.8, 12), stroke);

      case AppIconName.settings:
        canvas.drawCircle(const Offset(12, 12), 3.1, stroke);
        const innerR = 6.2;
        const outerR = 8.8;
        final gear = Path();
        for (var i = 0; i < 8; i++) {
          final baseAngle = i * (math.pi / 4);
          final a1 = baseAngle - 0.14;
          final a2 = baseAngle + 0.14;
          final a3 = baseAngle + 0.24;
          final a4 = baseAngle + (math.pi / 4) - 0.24;
          final p1 = Offset(12 + math.cos(a1) * outerR, 12 + math.sin(a1) * outerR);
          final p2 = Offset(12 + math.cos(a2) * outerR, 12 + math.sin(a2) * outerR);
          final p3 = Offset(12 + math.cos(a3) * innerR, 12 + math.sin(a3) * innerR);
          final p4 = Offset(12 + math.cos(a4) * innerR, 12 + math.sin(a4) * innerR);
          if (i == 0) {
            gear.moveTo(p1.dx, p1.dy);
          } else {
            gear.lineTo(p1.dx, p1.dy);
          }
          gear.lineTo(p2.dx, p2.dy);
          gear.lineTo(p3.dx, p3.dy);
          gear.lineTo(p4.dx, p4.dy);
        }
        gear.close();
        canvas.drawPath(gear, stroke);

      case AppIconName.status:
        final pulse = Path()
          ..moveTo(3.2, 12.6)
          ..lineTo(7.4, 12.6)
          ..lineTo(9.8, 6.2)
          ..lineTo(14.0, 17.8)
          ..lineTo(16.6, 12.6)
          ..lineTo(20.8, 12.6);
        canvas.drawPath(pulse, stroke);

      case AppIconName.speed:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 14.4), radius: 7.8),
          math.pi,
          math.pi,
          false,
          stroke,
        );
        canvas.drawLine(const Offset(12, 14.4), const Offset(16.2, 9.6), stroke);
        canvas.drawCircle(const Offset(12, 14.4), 1.3, fill);
        canvas.drawLine(const Offset(4.2, 17.2), const Offset(19.8, 17.2), stroke);

      case AppIconName.transfer:
        canvas.drawLine(const Offset(6, 9), const Offset(18, 9), stroke);
        canvas.drawLine(const Offset(15, 6), const Offset(18, 9), stroke);
        canvas.drawLine(const Offset(15, 12), const Offset(18, 9), stroke);
        canvas.drawLine(const Offset(18, 15), const Offset(6, 15), stroke);
        canvas.drawLine(const Offset(9, 12), const Offset(6, 15), stroke);
        canvas.drawLine(const Offset(9, 18), const Offset(6, 15), stroke);

      case AppIconName.upload:
        canvas.drawLine(const Offset(12, 18.6), const Offset(12, 5.8), stroke);
        canvas.drawLine(const Offset(7.2, 10.6), const Offset(12, 5.8), stroke);
        canvas.drawLine(const Offset(16.8, 10.6), const Offset(12, 5.8), stroke);

      case AppIconName.download:
        canvas.drawLine(const Offset(12, 5.4), const Offset(12, 18.2), stroke);
        canvas.drawLine(const Offset(7.2, 13.4), const Offset(12, 18.2), stroke);
        canvas.drawLine(const Offset(16.8, 13.4), const Offset(12, 18.2), stroke);

      case AppIconName.protocol:
      case AppIconName.defaultProtocol:
        canvas.drawCircle(const Offset(12, 5.8), 2.1, stroke);
        canvas.drawCircle(const Offset(6.2, 17.2), 2.1, stroke);
        canvas.drawCircle(const Offset(17.8, 17.2), 2.1, stroke);
        canvas.drawLine(const Offset(10.8, 7.6), const Offset(7.3, 15.2), stroke);
        canvas.drawLine(const Offset(13.2, 7.6), const Offset(16.7, 15.2), stroke);
        canvas.drawLine(const Offset(8.4, 17.2), const Offset(15.6, 17.2), stroke);

      case AppIconName.ipsec:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5.5, 10.5, 13.0, 9.0),
            const Radius.circular(2.4),
          ),
          stroke,
        );
        final shackle = Path()
          ..moveTo(8.5, 10.5)
          ..lineTo(8.5, 8.2)
          ..arcToPoint(
            const Offset(15.5, 8.2),
            radius: const Radius.circular(3.5),
          )
          ..lineTo(15.5, 10.5);
        canvas.drawPath(shackle, stroke);
        canvas.drawCircle(const Offset(12, 14.8), 1.3, fill);

      case AppIconName.openvpn:
        final keyhole = Path()
          ..moveTo(9.2, 18.8)
          ..lineTo(10.3, 13.4)
          ..arcToPoint(
            const Offset(13.7, 13.4),
            radius: const Radius.circular(3.4),
            largeArc: true,
            clockwise: true,
          )
          ..lineTo(14.8, 18.8)
          ..close();
        canvas.drawPath(keyhole, stroke);
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 11.4), radius: 7.4),
          math.pi * 0.72,
          math.pi * 1.56,
          false,
          stroke,
        );

      case AppIconName.tlsHttps:
      case AppIconName.security:
        final shield = Path()
          ..moveTo(12, 3.8)
          ..lineTo(18.8, 6.6)
          ..lineTo(18.8, 12.2)
          ..cubicTo(18.8, 16.4, 15.6, 19.0, 12, 20.6)
          ..cubicTo(8.4, 19.0, 5.2, 16.4, 5.2, 12.2)
          ..lineTo(5.2, 6.6)
          ..close();
        canvas.drawPath(shield, stroke);
        if (name == AppIconName.security) {
          final ck = Path()
            ..moveTo(9.1, 12.2)
            ..lineTo(11.1, 14.2)
            ..lineTo(15.1, 10.0);
          canvas.drawPath(ck, stroke);
        } else {
          canvas.drawLine(const Offset(8.5, 11.8), const Offset(15.5, 11.8), stroke);
          canvas.drawLine(const Offset(12, 8.6), const Offset(12, 15.0), stroke);
        }

      case AppIconName.tlsSmtp:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.8, 6.2, 16.4, 11.6),
            const Radius.circular(2.2),
          ),
          stroke,
        );
        final flap = Path()
          ..moveTo(4.6, 7.2)
          ..lineTo(12, 13.0)
          ..lineTo(19.4, 7.2);
        canvas.drawPath(flap, stroke);

      case AppIconName.ssh:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.8, 5.2, 16.4, 13.6),
            const Radius.circular(2.6),
          ),
          stroke,
        );
        final prompt = Path()
          ..moveTo(7.8, 9.6)
          ..lineTo(10.8, 12.0)
          ..lineTo(7.8, 14.4);
        canvas.drawPath(prompt, stroke);
        canvas.drawLine(const Offset(12.2, 14.4), const Offset(16.2, 14.4), stroke);

      case AppIconName.wireguard:
        canvas.drawCircle(const Offset(12, 12), 7.8, stroke);
        final w = Path()
          ..moveTo(7.6, 9.6)
          ..lineTo(9.4, 15.2)
          ..lineTo(12, 11.2)
          ..lineTo(14.6, 15.2)
          ..lineTo(16.4, 9.6);
        canvas.drawPath(w, stroke);

      case AppIconName.recent:
        canvas.drawCircle(const Offset(12, 12), 8.2, stroke);
        canvas.drawLine(const Offset(12, 7.6), const Offset(12, 12.2), stroke);
        canvas.drawLine(const Offset(12, 12.2), const Offset(15.2, 14.2), stroke);

      case AppIconName.account:
        canvas.drawCircle(const Offset(12, 8.6), 3.4, stroke);
        canvas.drawArc(
          const Rect.fromLTWH(5.2, 14.2, 13.6, 9.0),
          math.pi,
          math.pi,
          false,
          stroke,
        );

      case AppIconName.refresh:
        // Clean 280° circular arc with a crisp tangential arrowhead at top-right.
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 12), radius: 7.2),
          -math.pi * 0.20,
          math.pi * 1.56,
          false,
          stroke,
        );
        final head = Path()
          ..moveTo(15.2, 5.2)
          ..lineTo(18.6, 7.6)
          ..lineTo(14.8, 9.2);
        canvas.drawPath(head, stroke);

      case AppIconName.key:
        canvas.drawCircle(const Offset(8.6, 12.0), 3.8, stroke);
        canvas.drawLine(const Offset(12.4, 12.0), const Offset(19.6, 12.0), stroke);
        canvas.drawLine(const Offset(16.4, 12.0), const Offset(16.4, 15.4), stroke);
        canvas.drawLine(const Offset(19.0, 12.0), const Offset(19.0, 14.6), stroke);

      case AppIconName.logout:
        final frame = Path()
          ..moveTo(10.0, 5.2)
          ..lineTo(5.6, 5.2)
          ..lineTo(5.6, 18.8)
          ..lineTo(10.0, 18.8);
        canvas.drawPath(frame, stroke);
        canvas.drawLine(const Offset(10.2, 12.0), const Offset(19.2, 12.0), stroke);
        canvas.drawLine(const Offset(15.6, 8.4), const Offset(19.2, 12.0), stroke);
        canvas.drawLine(const Offset(15.6, 15.6), const Offset(19.2, 12.0), stroke);

      case AppIconName.config:
        // Geometric folder / configuration profile icon.
        final folder = Path()
          ..moveTo(4.2, 7.4)
          ..lineTo(9.4, 7.4)
          ..lineTo(11.4, 9.4)
          ..lineTo(19.8, 9.4)
          ..lineTo(19.8, 18.2)
          ..lineTo(4.2, 18.2)
          ..close();
        canvas.drawPath(folder, stroke);
        canvas.drawLine(const Offset(8.0, 13.8), const Offset(16.0, 13.8), stroke);

      case AppIconName.control:
      case AppIconName.advanced:
        canvas.drawLine(const Offset(4.4, 7.6), const Offset(19.6, 7.6), stroke);
        canvas.drawLine(const Offset(4.4, 12.0), const Offset(19.6, 12.0), stroke);
        canvas.drawLine(const Offset(4.4, 16.4), const Offset(19.6, 16.4), stroke);
        canvas.drawCircle(const Offset(9.2, 7.6), 1.9, fill);
        canvas.drawCircle(const Offset(15.4, 12.0), 1.9, fill);
        canvas.drawCircle(const Offset(10.8, 16.4), 1.9, fill);

      case AppIconName.protocolGuide:
        // Open guide book icon for protocol recommendations.
        final leftPage = Path()
          ..moveTo(12, 6.4)
          ..cubicTo(10.0, 5.2, 6.8, 5.2, 4.4, 6.2)
          ..lineTo(4.4, 17.8)
          ..cubicTo(6.8, 16.8, 10.0, 16.8, 12, 18.0);
        final rightPage = Path()
          ..moveTo(12, 6.4)
          ..cubicTo(14.0, 5.2, 17.2, 5.2, 19.6, 6.2)
          ..lineTo(19.6, 17.8)
          ..cubicTo(17.2, 16.8, 14.0, 16.8, 12, 18.0);
        canvas.drawPath(leftPage, stroke);
        canvas.drawPath(rightPage, stroke);
        canvas.drawLine(const Offset(12, 6.4), const Offset(12, 18.0), stroke);

      case AppIconName.splitTunnel:
        // Four-app grid with one bypassed corner dot.
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4.6, 4.6, 6.0, 6.0),
            const Radius.circular(1.6),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13.4, 4.6, 6.0, 6.0),
            const Radius.circular(1.6),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4.6, 13.4, 6.0, 6.0),
            const Radius.circular(1.6),
          ),
          stroke,
        );
        canvas.drawCircle(const Offset(16.4, 16.4), 2.8, stroke);

      case AppIconName.theme:
        // Half-filled contrast circle for appearance/theme.
        canvas.drawCircle(const Offset(12, 12), 7.8, stroke);
        final half = Path()
          ..moveTo(12, 4.2)
          ..arcTo(
            Rect.fromCircle(center: const Offset(12, 12), radius: 7.8),
            -math.pi / 2,
            math.pi,
            false,
          )
          ..close();
        canvas.drawPath(half, fill);

      case AppIconName.logs:
      case AppIconName.file:
        final doc = Path()
          ..moveTo(6.2, 4.2)
          ..lineTo(14.0, 4.2)
          ..lineTo(17.8, 8.0)
          ..lineTo(17.8, 19.8)
          ..lineTo(6.2, 19.8)
          ..close();
        canvas.drawPath(doc, stroke);
        canvas.drawLine(const Offset(9.2, 11.4), const Offset(14.8, 11.4), stroke);
        canvas.drawLine(const Offset(9.2, 15.0), const Offset(13.6, 15.0), stroke);

      case AppIconName.opensource:
        final left = Path()
          ..moveTo(8.8, 8.0)
          ..lineTo(4.6, 12.0)
          ..lineTo(8.8, 16.0);
        final right = Path()
          ..moveTo(15.2, 8.0)
          ..lineTo(19.4, 12.0)
          ..lineTo(15.2, 16.0);
        canvas.drawPath(left, stroke);
        canvas.drawPath(right, stroke);
        canvas.drawLine(const Offset(13.2, 6.2), const Offset(10.8, 17.8), stroke);

      case AppIconName.about:
      case AppIconName.info:
        canvas.drawCircle(const Offset(12, 12), 8.2, stroke);
        canvas.drawLine(const Offset(12, 11.2), const Offset(12, 16.0), stroke);
        canvas.drawCircle(const Offset(12, 8.0), 1.0, fill);

      case AppIconName.search:
        canvas.drawCircle(const Offset(10.8, 10.8), 5.8, stroke);
        canvas.drawLine(const Offset(15.2, 15.2), const Offset(19.4, 19.4), stroke);

      case AppIconName.close:
        canvas.drawLine(const Offset(6.6, 6.6), const Offset(17.4, 17.4), stroke);
        canvas.drawLine(const Offset(17.4, 6.6), const Offset(6.6, 17.4), stroke);

      case AppIconName.check:
        final ck = Path()
          ..moveTo(5.6, 12.4)
          ..lineTo(10.0, 16.8)
          ..lineTo(18.6, 7.6);
        canvas.drawPath(ck, stroke);

      case AppIconName.checkCircle:
        canvas.drawCircle(const Offset(12, 12), 8.2, fill);
        final ck = Path()
          ..moveTo(8.4, 12.2)
          ..lineTo(10.9, 14.7)
          ..lineTo(15.8, 9.6);
        canvas.drawPath(
          ck,
          Paint()
            ..color = color.computeLuminance() > 0.5
                ? AppColors.pageDark
                : AppColors.pageLight
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

      case AppIconName.chevronRight:
        final ch = Path()
          ..moveTo(9.4, 6.4)
          ..lineTo(15.0, 12.0)
          ..lineTo(9.4, 17.6);
        canvas.drawPath(ch, stroke);

      case AppIconName.chevronDown:
        final ch = Path()
          ..moveTo(6.4, 9.4)
          ..lineTo(12.0, 15.0)
          ..lineTo(17.6, 9.4);
        canvas.drawPath(ch, stroke);

      case AppIconName.star:
      case AppIconName.starFilled:
        final star = _starPath(const Offset(12, 12), 8.4, 3.6);
        canvas.drawPath(star, name == AppIconName.starFilled ? fill : stroke);

      case AppIconName.error:
        final tri = Path()
          ..moveTo(12, 4.4)
          ..lineTo(20.0, 18.6)
          ..lineTo(4.0, 18.6)
          ..close();
        canvas.drawPath(tri, stroke);
        canvas.drawLine(const Offset(12, 9.8), const Offset(12, 13.8), stroke);
        canvas.drawCircle(const Offset(12, 16.4), 0.9, fill);

      case AppIconName.wifiOff:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 17.0), radius: 9.8),
          -math.pi * 0.78,
          math.pi * 0.56,
          false,
          stroke,
        );
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 17.0), radius: 5.8),
          -math.pi * 0.76,
          math.pi * 0.52,
          false,
          stroke,
        );
        canvas.drawCircle(const Offset(12, 17.2), 1.1, fill);
        canvas.drawLine(const Offset(4.4, 4.4), const Offset(19.6, 19.6), stroke);

      case AppIconName.eye:
      case AppIconName.eyeOff:
        final eye = Path()
          ..moveTo(3.6, 12.0)
          ..quadraticBezierTo(12, 5.2, 20.4, 12.0)
          ..quadraticBezierTo(12, 18.8, 3.6, 12.0)
          ..close();
        canvas.drawPath(eye, stroke);
        canvas.drawCircle(const Offset(12, 12), 2.4, stroke);
        if (name == AppIconName.eyeOff) {
          canvas.drawLine(const Offset(4.4, 4.4), const Offset(19.6, 19.6), stroke);
        }

      case AppIconName.copy:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8.6, 8.6, 10.6, 10.6),
            const Radius.circular(2.0),
          ),
          stroke,
        );
        final back = Path()
          ..moveTo(15.4, 8.6)
          ..lineTo(15.4, 5.8)
          ..lineTo(5.8, 5.8)
          ..lineTo(5.8, 15.4)
          ..lineTo(8.6, 15.4);
        canvas.drawPath(back, stroke);

      case AppIconName.trash:
        canvas.drawLine(const Offset(5.2, 7.2), const Offset(18.8, 7.2), stroke);
        canvas.drawLine(const Offset(9.4, 4.6), const Offset(14.6, 4.6), stroke);
        final bin = Path()
          ..moveTo(7.2, 7.2)
          ..lineTo(8.0, 19.2)
          ..lineTo(16.0, 19.2)
          ..lineTo(16.8, 7.2);
        canvas.drawPath(bin, stroke);
        canvas.drawLine(const Offset(10.4, 10.6), const Offset(10.4, 15.8), stroke);
        canvas.drawLine(const Offset(13.6, 10.6), const Offset(13.6, 15.8), stroke);

      case AppIconName.edit:
        final pen = Path()
          ..moveTo(5.2, 18.8)
          ..lineTo(6.2, 14.2)
          ..lineTo(15.8, 4.6)
          ..lineTo(19.4, 8.2)
          ..lineTo(9.8, 17.8)
          ..close();
        canvas.drawPath(pen, stroke);

      case AppIconName.imageOff:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4.4, 5.2, 15.2, 13.6),
            const Radius.circular(2.2),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(4.4, 4.4), const Offset(19.6, 19.6), stroke);

      case AppIconName.sort:
        canvas.drawLine(const Offset(8.2, 5.8), const Offset(8.2, 18.2), stroke);
        canvas.drawLine(const Offset(5.4, 8.6), const Offset(8.2, 5.8), stroke);
        canvas.drawLine(const Offset(11.0, 8.6), const Offset(8.2, 5.8), stroke);
        canvas.drawLine(const Offset(15.8, 18.2), const Offset(15.8, 5.8), stroke);
        canvas.drawLine(const Offset(13.0, 15.4), const Offset(15.8, 18.2), stroke);
        canvas.drawLine(const Offset(18.6, 15.4), const Offset(15.8, 18.2), stroke);
    }

    canvas.restore();
  }

  static Path _starPath(Offset center, double outer, double inner) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outer : inner;
      final angle = -math.pi / 2 + i * (math.pi / 5);
      final pt = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldRepaint(covariant _MonoIconPainter old) =>
      old.name != name ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}
