import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Hand-drawn micro-line icon set used across F1ow.
///
/// Icons are painted on a 24×24 grid so they stay crisp at every density and
/// can follow the light/dark palette without shipping separate raster assets.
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
}

class AppIconPalette {
  const AppIconPalette({
    required this.line,
    required this.accent,
    required this.soft,
    required this.danger,
  });

  /// Deep sea blue from the icon sheet.
  final Color line;

  /// Sky blue used for the little highlights and secondary strokes.
  final Color accent;

  /// Very light blue wash used inside outlined shapes.
  final Color soft;

  final Color danger;

  static const Color brandDeep = Color(0xFF1B4FB5);
  static const Color brandSky = Color(0xFF3DA9FC);
  static const Color brandWash = Color(0xFFD9EBFF);
  static const Color brandRed = Color(0xFFE5484D);

  static AppIconPalette of(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const AppIconPalette(
        line: Color(0xFF8FC2FF),
        accent: Color(0xFF62C7FF),
        soft: Color(0xFF183A5E),
        danger: Color(0xFFFF7076),
      );
    }
    return const AppIconPalette(
      line: brandDeep,
      accent: brandSky,
      soft: brandWash,
      danger: brandRed,
    );
  }
}

/// A vector icon drawn in the F1ow hand-drawn micro-line style.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.name, {
    super.key,
    this.size = 22,
    this.selected = false,
    this.muted = false,
    this.color,
    this.strokeWidth = 1.7,
    this.semanticLabel,
  });

  final AppIconName name;
  final double size;
  final bool selected;

  /// Draws a single-colour outline without the blue interior wash. Used for
  /// unselected navigation glyphs and icons placed on a saturated button.
  final bool muted;
  final Color? color;
  final double strokeWidth;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = AppIconPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    final line = color ?? (muted ? scheme.onSurfaceVariant : palette.line);
    final accent = muted ? line : palette.accent;
    final soft = muted
        ? Colors.transparent
        : (selected ? accent.withValues(alpha: 0.22) : palette.soft);
    final danger = muted ? line : palette.danger;

    final painter = Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _AppIconPainter(
            name: name,
            line: line,
            accent: accent,
            soft: soft,
            danger: danger,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
    if (semanticLabel == null) return painter;
    return Semantics(label: semanticLabel, image: true, child: painter);
  }
}

class _AppIconPainter extends CustomPainter {
  const _AppIconPainter({
    required this.name,
    required this.line,
    required this.accent,
    required this.soft,
    required this.danger,
    required this.strokeWidth,
  });

  final AppIconName name;
  final Color line;
  final Color accent;
  final Color soft;
  final Color danger;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    final pen = _Pen(
      canvas: canvas,
      lineColor: line,
      accent: accent,
      soft: soft,
      danger: danger,
      width: strokeWidth,
    );
    switch (name) {
      case AppIconName.control:
        _control(pen);
      case AppIconName.status:
        _status(pen);
      case AppIconName.play:
        _play(pen);
      case AppIconName.pause:
        _pause(pen);
      case AppIconName.stop:
        pen.rrect(const Rect.fromLTRB(6.8, 6.8, 17.2, 17.2), 2.6, fill: soft);
      case AppIconName.speed:
        _speed(pen);
      case AppIconName.transfer:
        _transfer(pen);
      case AppIconName.upload:
        _singleArrow(pen, up: true);
      case AppIconName.download:
        _singleArrow(pen, up: false);
      case AppIconName.node:
        _node(pen);
      case AppIconName.protocol:
        _protocol(pen);
      case AppIconName.ipsec:
        _ipsec(pen);
      case AppIconName.openvpn:
        _openvpn(pen);
      case AppIconName.tlsHttps:
        _tlsHttps(pen);
      case AppIconName.tlsSmtp:
        _tlsSmtp(pen);
      case AppIconName.ssh:
        _ssh(pen);
      case AppIconName.recent:
        _recent(pen);
      case AppIconName.security:
        _security(pen);
      case AppIconName.account:
        _account(pen);
      case AppIconName.refresh:
        _refresh(pen);
      case AppIconName.key:
        _key(pen);
      case AppIconName.logout:
        _logout(pen);
      case AppIconName.config:
        _config(pen);
      case AppIconName.logs:
        _logs(pen);
      case AppIconName.defaultProtocol:
        _defaultProtocol(pen);
      case AppIconName.advanced:
        _advanced(pen);
      case AppIconName.wireguard:
        _wireguard(pen);
      case AppIconName.opensource:
        _opensource(pen);
      case AppIconName.about:
        _about(pen);
      case AppIconName.home:
        _home(pen);
      case AppIconName.nodesNav:
        _nodesNav(pen);
      case AppIconName.settings:
        _settings(pen);
      case AppIconName.search:
        _search(pen);
      case AppIconName.close:
        _close(pen);
      case AppIconName.check:
        _check(pen);
      case AppIconName.checkCircle:
        _checkCircle(pen);
      case AppIconName.chevronRight:
        pen.polyline(const [Offset(9, 5.5), Offset(15.5, 12), Offset(9, 18.5)]);
      case AppIconName.chevronDown:
        pen.polyline(const [Offset(5.5, 9), Offset(12, 15.5), Offset(18.5, 9)]);
      case AppIconName.star:
        pen.shape(_starPath(12, 12.3, 8.6, 3.9), fill: Colors.transparent);
      case AppIconName.starFilled:
        pen.shape(_starPath(12, 12.3, 8.6, 3.9), fill: accent);
      case AppIconName.error:
        _error(pen);
      case AppIconName.info:
        _info(pen);
      case AppIconName.wifiOff:
        _wifiOff(pen);
      case AppIconName.eye:
        _eye(pen, off: false);
      case AppIconName.eyeOff:
        _eye(pen, off: true);
      case AppIconName.copy:
        _copy(pen);
      case AppIconName.trash:
        _trash(pen);
      case AppIconName.edit:
        _edit(pen);
      case AppIconName.file:
        _file(pen);
      case AppIconName.imageOff:
        _imageOff(pen);
      case AppIconName.sort:
        _sort(pen);
    }
    canvas.restore();
  }

  // -------------------------------------------------------------------------
  // Main sheet icons
  // -------------------------------------------------------------------------

  void _control(_Pen p) {
    for (final y in const [6.4, 12.0, 17.6]) {
      p.line(Offset(3.4, y), Offset(20.6, y));
    }
    p.circle(const Offset(15.3, 6.4), 1.55, fill: soft);
    p.circle(const Offset(8.4, 12.0), 1.55, fill: soft);
    p.circle(const Offset(16.2, 17.6), 1.55, fill: soft);
  }

  void _status(_Pen p) {
    p.rrect(const Rect.fromLTRB(12.0, 3.4, 21.0, 8.7), 2.65, fill: soft);
    p.circle(const Offset(17.5, 6.05), 1.25, color: accent, fill: accent);
    p.polyline(const [
      Offset(2.8, 14.1),
      Offset(5.8, 14.1),
      Offset(7.7, 9.5),
      Offset(10.2, 18.2),
      Offset(12.7, 12.4),
      Offset(15.9, 12.4),
      Offset(18.0, 15.1),
      Offset(21.2, 15.1),
    ]);
    p.circle(const Offset(21.2, 15.1), 0.9, color: accent, fill: accent);
  }

  void _play(_Pen p) {
    final path = Path()
      ..moveTo(7.8, 4.5)
      ..quadraticBezierTo(10.2, 12, 7.8, 19.5)
      ..lineTo(20.0, 12.0)
      ..close();
    p.shape(path, fill: soft);
  }

  void _pause(_Pen p) {
    // Two bars centred on x = 12 with a wide 4.4-unit gap between them.
    p.rrect(const Rect.fromLTRB(5.9, 5.4, 9.8, 18.6), 1.8, fill: soft);
    p.rrect(const Rect.fromLTRB(14.2, 5.4, 18.1, 18.6), 1.8, fill: soft);
  }

  void _speed(_Pen p) {
    final center = const Offset(12.2, 14.0);
    p.arc(Rect.fromCircle(center: center, radius: 8.1), math.pi, math.pi);
    p.line(center, const Offset(16.4, 9.2), width: 2.0);
    p.circle(center, 1.25, fill: line, color: line);
    p.line(const Offset(2.2, 6.8), const Offset(4.3, 6.8), color: accent);
    p.line(const Offset(1.6, 10.2), const Offset(3.9, 10.2), color: accent);
  }

  void _transfer(_Pen p) {
    p.line(const Offset(7.8, 19.6), const Offset(7.8, 4.8), width: 2.1);
    p.arrowHead(const Offset(7.8, 4.4), -math.pi / 2, width: 2.1);
    p.line(const Offset(16.2, 4.4), const Offset(16.2, 19.2), width: 2.1);
    p.arrowHead(const Offset(16.2, 19.6), math.pi / 2, width: 2.1);
  }

  void _singleArrow(_Pen p, {required bool up}) {
    final tip = up ? const Offset(12, 4.2) : const Offset(12, 19.8);
    final tail = up ? const Offset(12, 19.8) : const Offset(12, 4.2);
    p.line(tail, tip, width: 2.1);
    p.arrowHead(tip, up ? -math.pi / 2 : math.pi / 2, width: 2.1);
  }

  void _node(_Pen p) {
    final center = const Offset(10.2, 12.4);
    const radius = 6.6;
    p.circle(center, radius, fill: soft);
    p.line(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
    );
    p.arc(
      Rect.fromCenter(center: center, width: radius * 1.9, height: radius * 2),
      -math.pi / 2,
      math.pi * 2,
    );
    final pin = Path()
      ..moveTo(18.2, 2.7)
      ..cubicTo(20.1, 4.3, 21.2, 6.2, 21.2, 8.3)
      ..cubicTo(21.2, 11.1, 19.7, 13.1, 18.2, 14.4)
      ..cubicTo(16.7, 13.1, 15.2, 11.1, 15.2, 8.3)
      ..cubicTo(15.2, 6.2, 16.3, 4.3, 18.2, 2.7)
      ..close();
    p.shape(pin, fill: soft);
    p.circle(const Offset(18.2, 8.2), 1.25, color: accent, fill: accent);
  }

  void _protocol(_Pen p) {
    final top = Path()
      ..moveTo(3.2, 9.2)
      ..cubicTo(7.2, 5.2, 10.8, 5.6, 12.6, 8.8)
      ..cubicTo(14.4, 12.0, 17.2, 12.3, 20.6, 8.5);
    p.path(top);
    p.arrowHead(const Offset(20.7, 8.4), -math.pi * 0.32, width: 2.0);

    final bottom = Path()
      ..moveTo(20.8, 15.2)
      ..cubicTo(16.8, 19.2, 13.2, 18.8, 11.4, 15.6)
      ..cubicTo(9.6, 12.4, 6.8, 12.1, 3.4, 15.9);
    p.path(bottom);
    p.arrowHead(const Offset(3.3, 16.0), math.pi * 0.68, width: 2.0);
  }

  void _ipsec(_Pen p) {
    p.path(_shacklePath(const Rect.fromLTRB(8.1, 3.7, 15.9, 11.2)));
    p.rrect(const Rect.fromLTRB(4.8, 9.6, 19.2, 19.7), 3.0, fill: soft);
    p.circle(const Offset(12.0, 13.8), 1.35, fill: line, color: line);
    p.line(const Offset(12.0, 15.0), const Offset(12.0, 17.1));
    p.line(const Offset(2.5, 6.1), const Offset(4.2, 4.6), color: accent);
    p.line(const Offset(20.1, 5.7), const Offset(21.6, 4.3), color: accent);
    p.line(const Offset(2.7, 10.1), const Offset(4.6, 10.1), color: accent);
  }

  void _openvpn(_Pen p) {
    _globe(p, const Offset(12, 12), 7.3);
    p.canvas.save();
    p.canvas.translate(12, 12);
    p.canvas.rotate(-0.38);
    p.canvas.translate(-12, -12);
    p.arc(
      const Rect.fromLTRB(3.6, 8.6, 20.4, 15.4),
      0,
      math.pi * 2,
      color: accent,
      width: 1.35,
    );
    p.canvas.restore();
    p.line(const Offset(21.0, 3.2), const Offset(22.2, 4.3), color: accent);
    p.line(const Offset(22.2, 7.0), const Offset(23.0, 7.8), color: accent);
  }

  void _tlsHttps(_Pen p) {
    p.shape(_shieldPath(), fill: soft);
    p.rrect(const Rect.fromLTRB(8.3, 11.6, 15.7, 17.2), 1.45, fill: soft);
    p.path(_shacklePath(const Rect.fromLTRB(9.4, 8.5, 14.6, 13.0)));
    p.circle(const Offset(12, 13.9), 0.8, fill: line, color: line);
    p.line(const Offset(12, 14.6), const Offset(12, 15.6));
    p.line(const Offset(3.0, 7.1), const Offset(4.8, 5.6), color: accent);
    p.line(const Offset(19.4, 5.2), const Offset(21.0, 3.6), color: accent);
    p.line(const Offset(21.0, 8.3), const Offset(22.6, 8.3), color: accent);
  }

  void _tlsSmtp(_Pen p) {
    p.rrect(const Rect.fromLTRB(2.8, 6.4, 21.2, 17.9), 2.2, fill: soft);
    p.polyline(const [Offset(3.6, 7.6), Offset(12.0, 13.6), Offset(20.4, 7.6)]);
    p.rrect(const Rect.fromLTRB(14.7, 13.8, 20.2, 19.7), 1.35, fill: soft);
    p.path(_shacklePath(const Rect.fromLTRB(15.8, 10.9, 19.1, 15.2)));
    p.circle(const Offset(17.45, 16.4), 0.7, fill: line, color: line);
    p.line(const Offset(21.5, 4.2), const Offset(22.7, 3.0), color: accent);
    p.line(const Offset(22.6, 6.7), const Offset(23.3, 6.7), color: accent);
  }

  void _ssh(_Pen p) {
    p.rrect(const Rect.fromLTRB(2.8, 4.4, 21.2, 19.6), 3.0, fill: soft);
    p.line(const Offset(3.2, 8.0), const Offset(20.8, 8.0));
    p.circle(const Offset(5.6, 6.2), 0.55, color: accent, fill: accent);
    p.circle(const Offset(7.6, 6.2), 0.55, color: accent, fill: accent);
    p.polyline(const [Offset(6.7, 11.2), Offset(9.9, 13.8), Offset(6.7, 16.4)]);
    p.line(
      const Offset(11.9, 16.4),
      const Offset(16.4, 16.4),
      color: accent,
      width: 1.9,
    );
    p.line(const Offset(21.8, 4.1), const Offset(23.0, 3.0), color: accent);
  }

  void _recent(_Pen p) {
    p.circle(const Offset(11.3, 13.0), 7.0, fill: soft);
    p.line(const Offset(11.3, 13.0), const Offset(11.3, 8.8), width: 1.8);
    p.line(const Offset(11.3, 13.0), const Offset(14.6, 13.8), width: 1.8);
    final arcRect = Rect.fromCircle(
      center: const Offset(11.3, 13.0),
      radius: 8.6,
    );
    p.arc(arcRect, math.pi * 1.06, math.pi * 0.42, color: accent, width: 1.5);
    p.arrowHead(const Offset(4.6, 7.6), -math.pi * 0.63, color: accent);
    p.circle(const Offset(11.3, 13.0), 0.95, fill: line, color: line);
    p.line(const Offset(18.9, 3.9), const Offset(20.2, 2.7), color: accent);
    p.line(const Offset(21.2, 6.5), const Offset(22.4, 6.2), color: accent);
  }

  void _security(_Pen p) {
    p.shape(_shieldPath(), fill: soft);
    p.polyline(
      const [Offset(8.0, 12.1), Offset(10.8, 15.0), Offset(16.1, 9.3)],
      color: accent,
      width: 2.0,
    );
    p.line(const Offset(3.0, 7.1), const Offset(4.8, 5.6), color: accent);
    p.line(const Offset(19.4, 5.2), const Offset(21.0, 3.6), color: accent);
    p.line(const Offset(21.0, 8.3), const Offset(22.6, 8.3), color: accent);
  }

  void _account(_Pen p) {
    p.circle(const Offset(12, 8.4), 4.0, fill: soft);
    final body = Path()
      ..moveTo(4.2, 21.0)
      ..cubicTo(4.8, 16.2, 7.7, 13.7, 12.0, 13.7)
      ..cubicTo(16.3, 13.7, 19.2, 16.2, 19.8, 21.0)
      ..close();
    p.shape(body, fill: soft);
    p.line(const Offset(18.4, 4.6), const Offset(19.7, 3.2), color: accent);
    p.line(const Offset(20.3, 7.1), const Offset(21.7, 6.6), color: accent);
  }

  void _refresh(_Pen p) {
    final rect = Rect.fromCircle(center: const Offset(12, 12), radius: 7.4);
    final first = Path()..addArc(rect, math.pi * -0.42, math.pi * 0.75);
    p.path(first);
    p.arrowHead(const Offset(12.0, 4.6), -math.pi * 0.50, width: 2.0);
    final second = Path()..addArc(rect, math.pi * 0.58, math.pi * 0.75);
    p.path(second);
    p.arrowHead(const Offset(12.0, 19.4), math.pi * 0.50, width: 2.0);
  }

  void _key(_Pen p) {
    p.circle(const Offset(7.6, 7.6), 3.35, fill: soft);
    p.line(const Offset(9.6, 9.6), const Offset(19.8, 19.8), width: 2.0);
    p.line(const Offset(16.7, 16.7), const Offset(19.0, 14.4), width: 1.9);
    p.line(const Offset(18.8, 18.8), const Offset(20.8, 16.8), width: 1.9);
    p.line(const Offset(19.0, 3.7), const Offset(20.4, 2.5), color: accent);
    p.line(const Offset(21.2, 6.0), const Offset(22.4, 5.6), color: accent);
    p.line(const Offset(2.8, 13.0), const Offset(4.4, 12.3), color: accent);
  }

  void _logout(_Pen p) {
    final door = Path()
      ..moveTo(13.2, 4.2)
      ..lineTo(6.4, 4.2)
      ..quadraticBezierTo(4.4, 4.2, 4.4, 6.2)
      ..lineTo(4.4, 17.8)
      ..quadraticBezierTo(4.4, 19.8, 6.4, 19.8)
      ..lineTo(13.2, 19.8);
    p.path(door, color: danger, width: 1.8);
    p.line(
      const Offset(10.2, 12.0),
      const Offset(20.6, 12.0),
      color: danger,
      width: 2.0,
    );
    p.arrowHead(const Offset(20.8, 12.0), 0, color: danger, width: 2.0);
    p.line(
      const Offset(4.8, 4.7),
      const Offset(4.8, 19.3),
      color: danger.withValues(alpha: 0.20),
      width: 2.4,
    );
  }

  void _config(_Pen p) {
    final folder = Path()
      ..moveTo(3.1, 8.5)
      ..quadraticBezierTo(3.1, 6.7, 5.0, 6.7)
      ..lineTo(9.2, 6.7)
      ..lineTo(11.1, 8.8)
      ..lineTo(19.1, 8.8)
      ..quadraticBezierTo(21.0, 8.8, 21.0, 10.7)
      ..lineTo(21.0, 17.8)
      ..quadraticBezierTo(21.0, 19.7, 19.1, 19.7)
      ..lineTo(5.0, 19.7)
      ..quadraticBezierTo(3.1, 19.7, 3.1, 17.8)
      ..close();
    p.shape(folder, fill: soft);
    p.line(const Offset(18.8, 4.2), const Offset(20.1, 3.0), color: accent);
    p.line(const Offset(21.2, 6.3), const Offset(22.5, 5.9), color: accent);
  }

  void _logs(_Pen p) {
    p.rrect(const Rect.fromLTRB(4.5, 4.2, 19.5, 20.8), 2.2, fill: soft);
    for (final x in const [7.5, 10.5, 13.5, 16.5]) {
      p.circle(Offset(x, 4.2), 0.95, fill: soft, color: accent, width: 1.2);
    }
    p.line(const Offset(7.5, 9.0), const Offset(16.5, 9.0), color: accent);
    p.line(const Offset(7.5, 12.2), const Offset(16.5, 12.2));
    p.line(const Offset(7.5, 15.4), const Offset(16.5, 15.4));
    p.line(const Offset(7.5, 18.0), const Offset(13.0, 18.0));
  }

  void _defaultProtocol(_Pen p) {
    const top = Offset(12, 5.2);
    const left = Offset(5.4, 18.3);
    const right = Offset(18.6, 18.3);
    p.line(top + const Offset(-1.4, 1.8), left + const Offset(1.6, -2.4));
    p.arrowHead(left + const Offset(1.2, -2.0), math.pi * 0.83, width: 1.7);
    p.line(top + const Offset(1.4, 1.8), right + const Offset(-1.6, -2.4));
    p.arrowHead(right + const Offset(-1.2, -2.0), math.pi * 0.17, width: 1.7);
    p.line(left + const Offset(3.2, 2.0), right + const Offset(-3.2, 2.0));
    p.arrowHead(right + const Offset(-2.8, 2.0), 0, width: 1.7);
    p.circle(top, 2.25, fill: soft);
    p.circle(left, 2.25, fill: soft);
    p.circle(right, 2.25, fill: soft);
    p.circle(top, 0.7, color: accent, fill: accent);
    p.circle(left, 0.7, color: accent, fill: accent);
    p.circle(right, 0.7, color: accent, fill: accent);
  }

  void _advanced(_Pen p) {
    for (final y in const [6.5, 12.0, 17.5]) {
      p.line(Offset(3.4, y), Offset(20.6, y));
      p.line(Offset(3.4, y - 1.2), Offset(3.4, y + 1.2), color: accent);
      p.line(Offset(20.6, y - 1.2), Offset(20.6, y + 1.2), color: accent);
    }
    p.circle(const Offset(8.0, 6.5), 1.6, fill: accent, color: accent);
    p.circle(const Offset(16.4, 12.0), 1.6, fill: accent, color: accent);
    p.circle(const Offset(10.4, 17.5), 1.6, fill: accent, color: accent);
  }

  void _wireguard(_Pen p) {
    p.shape(_shieldPath(), fill: soft);
    p.circle(const Offset(9.7, 13.0), 2.5, color: accent, width: 1.5);
    p.circle(const Offset(14.3, 13.0), 2.5, color: accent, width: 1.5);
    p.line(const Offset(8.4, 13.0), const Offset(15.6, 13.0));
    p.line(const Offset(3.0, 7.1), const Offset(4.8, 5.6), color: accent);
    p.line(const Offset(19.4, 5.2), const Offset(21.0, 3.6), color: accent);
  }

  void _opensource(_Pen p) {
    p.rrect(const Rect.fromLTRB(3.5, 4.6, 20.5, 19.4), 4.0, fill: soft);
    p.polyline(const [Offset(9.4, 9.3), Offset(6.2, 12.0), Offset(9.4, 14.7)]);
    p.polyline(const [
      Offset(14.6, 9.3),
      Offset(17.8, 12.0),
      Offset(14.6, 14.7),
    ]);
    p.line(const Offset(13.0, 8.2), const Offset(11.0, 15.8), color: accent);
    p.line(const Offset(21.7, 3.4), const Offset(22.9, 2.6), color: accent);
  }

  void _about(_Pen p) {
    p.rrect(const Rect.fromLTRB(3.5, 5.0, 20.5, 19.2), 4.0, fill: soft);
    final mountain = Path()
      ..moveTo(5.0, 17.3)
      ..lineTo(9.2, 11.2)
      ..lineTo(12.8, 15.0)
      ..lineTo(15.3, 12.0)
      ..lineTo(19.2, 17.3)
      ..close();
    p.shape(mountain, fill: accent.withValues(alpha: 0.22));
    p.circle(const Offset(8.0, 8.6), 1.25, color: accent, fill: accent);
    p.line(const Offset(2.2, 8.0), const Offset(2.2, 10.2), color: accent);
  }

  void _home(_Pen p) {
    final house = Path()
      ..moveTo(3.0, 11.2)
      ..lineTo(12.0, 3.6)
      ..lineTo(21.0, 11.2)
      ..lineTo(19.2, 11.2)
      ..lineTo(19.2, 19.3)
      ..quadraticBezierTo(19.2, 20.6, 17.9, 20.6)
      ..lineTo(6.1, 20.6)
      ..quadraticBezierTo(4.8, 20.6, 4.8, 19.3)
      ..lineTo(4.8, 11.2)
      ..close();
    p.shape(house, fill: soft);
    p.rrect(const Rect.fromLTRB(9.8, 14.2, 14.2, 20.6), 1.2, fill: soft);
    p.line(const Offset(18.7, 3.2), const Offset(19.9, 2.0), color: accent);
    p.line(const Offset(20.9, 5.4), const Offset(22.0, 4.9), color: accent);
  }

  void _nodesNav(_Pen p) {
    final globe = Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12.4), radius: 8.4));
    p.shape(globe, fill: soft);
    p.line(const Offset(3.8, 12.4), const Offset(20.2, 12.4));
    p.arc(
      const Rect.fromLTRB(4.0, 8.5, 20.0, 14.0),
      math.pi * 0.08,
      math.pi * 0.84,
    );
    p.arc(
      const Rect.fromLTRB(4.0, 11.2, 20.0, 16.7),
      math.pi * 1.08,
      math.pi * 0.84,
    );
    p.arc(const Rect.fromLTRB(8.7, 4.0, 15.3, 20.8), -math.pi / 2, math.pi * 2);
    p.line(const Offset(20.3, 4.2), const Offset(21.6, 3.0), color: accent);
  }

  void _settings(_Pen p) {
    p.shape(_gearPath(12, 12.2, 8.5, 6.5, 8), fill: soft);
    p.circle(const Offset(12, 12.2), 2.9, fill: soft);
    p.line(const Offset(20.8, 4.1), const Offset(22.0, 3.0), color: accent);
    p.line(const Offset(21.9, 6.5), const Offset(23.0, 6.2), color: accent);
  }

  // -------------------------------------------------------------------------
  // Utility glyphs
  // -------------------------------------------------------------------------

  void _search(_Pen p) {
    p.circle(const Offset(10.4, 10.4), 6.0, fill: soft);
    p.line(const Offset(14.9, 14.9), const Offset(20.7, 20.7), width: 2.0);
  }

  void _close(_Pen p) {
    p.line(const Offset(5.5, 5.5), const Offset(18.5, 18.5), width: 1.9);
    p.line(const Offset(18.5, 5.5), const Offset(5.5, 18.5), width: 1.9);
  }

  void _check(_Pen p) {
    p.polyline(const [
      Offset(4.5, 12.6),
      Offset(9.4, 17.5),
      Offset(19.7, 6.8),
    ], width: 2.1);
  }

  void _checkCircle(_Pen p) {
    p.circle(const Offset(12, 12), 9.0, fill: soft, color: accent);
    p.polyline(
      const [Offset(7.4, 12.2), Offset(10.6, 15.4), Offset(16.7, 8.9)],
      color: line,
      width: 2.0,
    );
  }

  void _error(_Pen p) {
    p.circle(const Offset(12, 12), 8.7, fill: soft, color: danger);
    p.line(
      const Offset(12, 7.2),
      const Offset(12, 13.0),
      color: danger,
      width: 1.9,
    );
    p.circle(const Offset(12, 16.5), 1.0, color: danger, fill: danger);
  }

  void _info(_Pen p) {
    p.circle(const Offset(12, 12), 8.7, fill: soft, color: accent);
    p.circle(const Offset(12, 7.7), 0.95, color: accent, fill: accent);
    p.line(const Offset(12, 10.8), const Offset(12, 16.4), width: 1.9);
  }

  void _wifiOff(_Pen p) {
    p.arc(
      const Rect.fromLTRB(3.0, 5.5, 21.0, 19.5),
      math.pi * 1.18,
      math.pi * 0.64,
    );
    p.arc(
      const Rect.fromLTRB(6.3, 8.7, 17.7, 19.5),
      math.pi * 1.18,
      math.pi * 0.64,
    );
    p.arc(
      const Rect.fromLTRB(9.1, 11.6, 14.9, 19.0),
      math.pi * 1.18,
      math.pi * 0.64,
    );
    p.circle(const Offset(12, 17.2), 1.0, fill: line, color: line);
    p.line(
      const Offset(4.0, 4.4),
      const Offset(20.0, 20.0),
      color: danger,
      width: 1.8,
    );
  }

  void _eye(_Pen p, {required bool off}) {
    final outline = Path()
      ..moveTo(2.4, 12.0)
      ..cubicTo(5.0, 7.3, 8.4, 5.2, 12.0, 5.2)
      ..cubicTo(15.6, 5.2, 19.0, 7.3, 21.6, 12.0)
      ..cubicTo(19.0, 16.7, 15.6, 18.8, 12.0, 18.8)
      ..cubicTo(8.4, 18.8, 5.0, 16.7, 2.4, 12.0)
      ..close();
    p.shape(outline, fill: soft);
    p.circle(const Offset(12, 12), 3.0, fill: soft);
    if (off) {
      p.line(
        const Offset(4.0, 4.4),
        const Offset(20.0, 20.0),
        color: danger,
        width: 1.8,
      );
    }
  }

  void _copy(_Pen p) {
    p.rrect(const Rect.fromLTRB(8.0, 3.8, 20.2, 16.0), 2.0, fill: soft);
    p.rrect(const Rect.fromLTRB(3.8, 8.0, 16.0, 20.2), 2.0, fill: soft);
  }

  void _trash(_Pen p) {
    p.line(const Offset(4.4, 6.8), const Offset(19.6, 6.8));
    p.line(const Offset(9.2, 4.2), const Offset(14.8, 4.2));
    p.path(
      Path()
        ..moveTo(6.2, 6.8)
        ..lineTo(7.1, 19.3)
        ..quadraticBezierTo(7.2, 20.5, 8.5, 20.5)
        ..lineTo(15.5, 20.5)
        ..quadraticBezierTo(16.8, 20.5, 16.9, 19.3)
        ..lineTo(17.8, 6.8),
      fill: soft,
    );
    p.line(const Offset(10.2, 10.3), const Offset(10.5, 17.2), color: danger);
    p.line(const Offset(13.8, 10.3), const Offset(13.5, 17.2), color: danger);
  }

  void _edit(_Pen p) {
    p.path(
      Path()
        ..moveTo(4.0, 16.0)
        ..lineTo(4.0, 20.0)
        ..lineTo(8.0, 20.0)
        ..lineTo(19.2, 8.8)
        ..lineTo(15.2, 4.8)
        ..close(),
      fill: soft,
    );
    p.line(const Offset(13.4, 6.6), const Offset(17.4, 10.6));
    p.line(const Offset(19.8, 3.6), const Offset(21.1, 2.4), color: accent);
  }

  void _file(_Pen p) {
    final doc = Path()
      ..moveTo(5.0, 3.9)
      ..lineTo(14.2, 3.9)
      ..lineTo(19.0, 8.7)
      ..lineTo(19.0, 20.1)
      ..lineTo(5.0, 20.1)
      ..close();
    p.shape(doc, fill: soft);
    p.polyline(const [Offset(14.2, 3.9), Offset(14.2, 8.7), Offset(19.0, 8.7)]);
    p.line(const Offset(8.0, 12.0), const Offset(16.0, 12.0), color: accent);
    p.line(const Offset(8.0, 15.2), const Offset(16.0, 15.2));
  }

  void _imageOff(_Pen p) {
    p.rrect(const Rect.fromLTRB(3.2, 5.0, 20.8, 19.0), 3.0, fill: soft);
    p.circle(const Offset(8.2, 9.3), 1.4, color: accent, fill: accent);
    p.polyline(const [
      Offset(5.0, 17.2),
      Offset(9.8, 11.4),
      Offset(13.4, 15.2),
      Offset(16.0, 12.2),
      Offset(19.0, 17.2),
    ]);
    p.line(
      const Offset(4.0, 4.4),
      const Offset(20.0, 20.0),
      color: danger,
      width: 1.8,
    );
  }

  void _sort(_Pen p) {
    p.line(const Offset(8.0, 4.2), const Offset(8.0, 19.8), width: 1.9);
    p.arrowHead(const Offset(8.0, 4.0), -math.pi / 2, width: 1.9);
    p.line(const Offset(16.0, 19.8), const Offset(16.0, 4.2), width: 1.9);
    p.arrowHead(const Offset(16.0, 20.0), math.pi / 2, width: 1.9);
  }

  // -------------------------------------------------------------------------
  // Shared shapes
  // -------------------------------------------------------------------------

  void _globe(_Pen p, Offset center, double radius) {
    p.circle(center, radius, fill: soft);
    p.line(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
    );
    p.arc(
      Rect.fromCenter(center: center, width: radius * 1.95, height: radius * 2),
      -math.pi / 2,
      math.pi * 2,
    );
    p.arc(
      Rect.fromLTRB(
        center.dx - radius,
        center.dy - radius * 0.52,
        center.dx + radius,
        center.dy + radius * 0.52,
      ),
      math.pi * 0.05,
      math.pi * 0.90,
    );
    p.arc(
      Rect.fromLTRB(
        center.dx - radius,
        center.dy + radius * 0.48,
        center.dx + radius,
        center.dy + radius * 1.52,
      ),
      math.pi * 1.05,
      math.pi * 0.90,
    );
  }

  Path _shacklePath(Rect rect) {
    final path = Path();
    final centerX = rect.center.dx;
    final radius = rect.width / 2;
    path.moveTo(rect.right, rect.bottom);
    path.lineTo(rect.right, rect.center.dy);
    path.arcTo(
      Rect.fromCircle(center: Offset(centerX, rect.center.dy), radius: radius),
      0,
      -math.pi,
      false,
    );
    path.lineTo(rect.left, rect.bottom);
    return path;
  }

  Path _shieldPath() {
    return Path()
      ..moveTo(12, 3.0)
      ..cubicTo(14.4, 4.3, 17.2, 4.8, 20.0, 5.0)
      ..lineTo(20.0, 11.2)
      ..cubicTo(20.0, 16.0, 16.4, 19.4, 12.0, 21.0)
      ..cubicTo(7.6, 19.4, 4.0, 16.0, 4.0, 11.2)
      ..lineTo(4.0, 5.0)
      ..cubicTo(6.8, 4.8, 9.6, 4.3, 12.0, 3.0)
      ..close();
  }

  Path _starPath(double cx, double cy, double outer, double inner) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final point = Offset(
        cx + math.cos(angle) * radius,
        cy + math.sin(angle) * radius,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path..close();
  }

  Path _gearPath(double cx, double cy, double outer, double inner, int teeth) {
    final path = Path();
    final steps = teeth * 2;
    for (var i = 0; i < steps; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = -math.pi / 2 + i * math.pi / teeth;
      final point = Offset(
        cx + math.cos(angle) * radius,
        cy + math.sin(angle) * radius,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldRepaint(covariant _AppIconPainter oldDelegate) {
    return oldDelegate.name != name ||
        oldDelegate.line != line ||
        oldDelegate.accent != accent ||
        oldDelegate.soft != soft ||
        oldDelegate.danger != danger ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

class _Pen {
  _Pen({
    required this.canvas,
    required this.lineColor,
    required this.accent,
    required this.soft,
    required this.danger,
    required this.width,
  });

  final Canvas canvas;
  final Color lineColor;
  final Color accent;
  final Color soft;
  final Color danger;
  final double width;

  Paint _stroke(Color color, double strokeWidth) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  void line(Offset a, Offset b, {Color? color, double? width}) {
    canvas.drawLine(a, b, _stroke(color ?? lineColor, width ?? this.width));
  }

  void polyline(List<Offset> points, {Color? color, double? width}) {
    if (points.length < 2) return;
    final stroke = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      stroke.lineTo(points[i].dx, points[i].dy);
    }
    path(stroke, color: color, width: width);
  }

  void path(Path shape, {Color? color, Color? fill, double? width}) {
    if (fill != null && fill != Colors.transparent) {
      canvas.drawPath(shape, Paint()..color = fill);
    }
    canvas.drawPath(shape, _stroke(color ?? lineColor, width ?? this.width));
  }

  void shape(Path shape, {Color? fill, Color? color, double? width}) {
    path(shape, fill: fill, color: color, width: width);
  }

  void circle(
    Offset center,
    double radius, {
    Color? color,
    Color? fill,
    double? width,
  }) {
    if (fill != null && fill != Colors.transparent) {
      canvas.drawCircle(center, radius, Paint()..color = fill);
    }
    canvas.drawCircle(
      center,
      radius,
      _stroke(color ?? lineColor, width ?? this.width),
    );
  }

  void rrect(
    Rect rect,
    double radius, {
    Color? color,
    Color? fill,
    double? width,
  }) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    if (fill != null && fill != Colors.transparent) {
      canvas.drawRRect(shape, Paint()..color = fill);
    }
    canvas.drawRRect(shape, _stroke(color ?? lineColor, width ?? this.width));
  }

  void arc(
    Rect rect,
    double start,
    double sweep, {
    Color? color,
    double? width,
  }) {
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      _stroke(color ?? lineColor, width ?? this.width),
    );
  }

  void arrowHead(
    Offset tip,
    double direction, {
    Color? color,
    double? width,
    double length = 3.2,
  }) {
    final paintColor = color ?? lineColor;
    final strokeWidth = width ?? this.width;
    for (final delta in const [-0.62, 0.62]) {
      final angle = direction + math.pi + delta;
      line(
        tip,
        tip + Offset(math.cos(angle), math.sin(angle)) * length,
        color: paintColor,
        width: strokeWidth,
      );
    }
  }
}
