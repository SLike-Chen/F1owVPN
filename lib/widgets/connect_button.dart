import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';
import '../models/connection_state.dart';
import '../models/protocol_type.dart';
import '../providers/app_providers.dart';
import '../providers/credential_providers.dart';
import '../views/onboarding/vpn_unlock_sheet.dart';
import 'app_card.dart';
import 'app_icons.dart';

/// The primary action: a breathing gradient blob that morphs from a circle
/// into a nine-lobed "cookie" once the tunnel is up.
class ConnectButton extends ConsumerStatefulWidget {
  const ConnectButton({super.key, this.size = 196, this.compact = false});

  final double size;

  /// Tight layout used inside the dashboard hero card, where the running time
  /// and organisation already have their own row.
  final bool compact;

  @override
  ConsumerState<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends ConsumerState<ConnectButton>
    with TickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat(reverse: true);
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final AnimationController _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );
  late final AnimationController _statePop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  late final AnimationController _pressRing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _burst.addStatusListener((status) {
      if (status == AnimationStatus.completed) _burst.reset();
    });
    final connected =
        ref.read(connectionProvider).status == ConnectionStatus.connected;
    _morph.value = connected ? 1 : 0;
  }

  @override
  void dispose() {
    _breath.dispose();
    _spin.dispose();
    _morph.dispose();
    _burst.dispose();
    _statePop.dispose();
    _shake.dispose();
    _pressRing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(connectionProvider);
    ref.listen(connectionProvider, (previous, next) {
      if (previous?.status == next.status) return;
      _morph.animateTo(
        next.status == ConnectionStatus.connected ? 1 : 0,
        curve: next.status == ConnectionStatus.connected
            ? AppMotion.spring
            : AppMotion.enter,
      );
      if (next.status == ConnectionStatus.connected) {
        _burst.forward(from: 0);
        HapticFeedback.mediumImpact();
      } else if (next.status == ConnectionStatus.error) {
        _shake.forward(from: 0);
        HapticFeedback.heavyImpact();
      }
      _statePop.forward(from: 0);
    });

    final connected = snapshot.status == ConnectionStatus.connected;
    final unverified = snapshot.status == ConnectionStatus.unverified;
    final busy = snapshot.busy;

    if (busy) {
      if (!_spin.isAnimating) _spin.repeat();
    } else if (_spin.isAnimating) {
      _spin.stop();
      _spin.value = 0;
    }

    final color = switch (snapshot.status) {
      ConnectionStatus.connected => strongAccent(context),
      ConnectionStatus.error => AppColors.danger,
      ConnectionStatus.unverified => AppColors.warning,
      _ => strongAccent(context),
    };

    final label = switch (snapshot.status) {
      ConnectionStatus.connected => '断开',
      ConnectionStatus.connecting => '取消',
      ConnectionStatus.disconnecting => '断开中',
      ConnectionStatus.reconnecting => '取消',
      ConnectionStatus.error => '重试',
      ConnectionStatus.unverified => '去验证',
      _ => '连接',
    };

    final icon = switch (snapshot.status) {
      ConnectionStatus.connected => AppIconName.pause,
      ConnectionStatus.error => AppIconName.refresh,
      ConnectionStatus.unverified => AppIconName.key,
      ConnectionStatus.disconnected => AppIconName.play,
      _ => AppIconName.stop,
    };

    final size = widget.size;
    final core = size * 0.90;

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTapDown: (_) {
          setState(() => _pressed = true);
          _pressRing.forward(from: 0);
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.selectionClick();
          final credential = ref.read(vpnCredentialProvider);
          final protocol = ref.read(protocolProvider);
          if (protocol == ProtocolType.wireguard) {
            final hasImportedWg =
                ref
                    .read(configsProvider.notifier)
                    .firstOkFor(ProtocolType.wireguard) !=
                null;
            if (!hasImportedWg && !credential.hasWireGuard) {
              showVpnUnlockSheet(context, requireWireGuard: true);
              return;
            }
          } else if (!credential.hasPassword) {
            showVpnUnlockSheet(context);
            return;
          }
          ref.read(connectionProvider.notifier).toggle();
        },
        child: SizedBox.square(
          dimension: size,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: color),
            duration: AppMotion.slow,
            curve: Curves.easeOutCubic,
            builder: (context, animatedColor, _) {
              final tone = animatedColor ?? color;
              return AnimatedBuilder(
                animation: Listenable.merge([
                  _breath,
                  _spin,
                  _morph,
                  _burst,
                  _statePop,
                  _shake,
                  _pressRing,
                ]),
                builder: (context, _) {
                  final breath = Curves.easeInOut.transform(_breath.value);
                  final active = busy || connected;
                  final energy = busy
                      ? 1.18
                      : connected
                      ? 1.0
                      : 0.38;
                  final glow =
                      (active ? 0.55 + 0.45 * breath : 0.0) +
                      (_pressed ? 0.35 : 0.0);
                  final pop = Curves.easeOutBack.transform(_statePop.value);
                  final scale =
                      (0.92 + 0.08 * pop) * (1 + 0.012 * breath * energy);
                  final burst = _burst.value;
                  final press = _pressRing.value;
                  final shake = _shake.value < 1
                      ? math.sin(_shake.value * math.pi * 5) *
                            (1 - _shake.value) *
                            5
                      : 0.0;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      if (glow > 0)
                        Container(
                          width: size * 0.92,
                          height: size * 0.92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: AppShadows.glow(tone, glow),
                          ),
                        ),
                      if (press > 0 && press < 1)
                        IgnorePointer(
                          child: Opacity(
                            opacity: (1 - press).clamp(0, 1) * 0.40,
                            child: Container(
                              width: core * (0.90 + 0.42 * press),
                              height: core * (0.90 + 0.42 * press),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: tone.withValues(alpha: 0.65),
                                  width: 1.6 + 2.4 * press,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (burst > 0 && burst < 1)
                        IgnorePointer(
                          child: Opacity(
                            opacity: (1 - burst).clamp(0, 1),
                            child: Container(
                              width: core * (0.86 + 0.34 * burst),
                              height: core * (0.86 + 0.34 * burst),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: tone.withValues(alpha: 0.56),
                                  width: 2.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (busy)
                        RotationTransition(
                          turns: _spin,
                          child: CustomPaint(
                            size: Size.square(core + 14),
                            painter: _TrackPainter(color: tone),
                          ),
                        ),
                      AnimatedScale(
                        scale: _pressed ? 0.90 : scale,
                        duration: _pressed
                            ? const Duration(milliseconds: 90)
                            : AppMotion.normal,
                        curve: _pressed ? AppMotion.exit : AppMotion.spring,
                        child: Transform.translate(
                          offset: Offset(shake, 0),
                          child: SizedBox.square(
                            dimension: core,
                            child: CustomPaint(
                              painter: _BlobPainter(
                                morph: _morph.value,
                                breath: breath,
                                color: tone,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    FadeScaleSwitcher(
                                      child: AppIcon(
                                        icon,
                                        key: ValueKey('$icon'),
                                        color: Colors.white,
                                        muted: true,
                                        size:
                                            size *
                                            (widget.compact ? 0.34 : 0.20),
                                        strokeWidth: 2.0,
                                      ),
                                    ),
                                    if (!widget.compact) ...[
                                      SizedBox(height: size * 0.025),
                                      FadeScaleSwitcher(
                                        child: Text(
                                          label,
                                          key: ValueKey(label),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: size * 0.085,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.4,
                                            height: 1.1,
                                          ),
                                        ),
                                      ),
                                      if (connected || busy) ...[
                                        SizedBox(height: size * 0.02),
                                        Text(
                                          connected
                                              ? _formatDuration(
                                                  snapshot.duration,
                                                )
                                              : '请稍候',
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.68,
                                            ),
                                            fontSize: size * 0.056,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                      if (unverified) ...[
                                        SizedBox(height: size * 0.02),
                                        Text(
                                          '需要网页验证',
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.7,
                                            ),
                                            fontSize: size * 0.052,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  static String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

/// Circle → nine-lobed cookie. The radius dips at nine evenly spaced angles;
/// [morph] animates the depth of those dips.
class _BlobPainter extends CustomPainter {
  const _BlobPainter({
    required this.morph,
    required this.breath,
    required this.color,
  });

  final double morph;
  final double breath;
  final Color color;

  Path _path(Size size, double depth) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 * 0.96;
    final path = Path();
    const steps = 220;
    for (var i = 0; i <= steps; i++) {
      final theta = i / steps * math.pi * 2;
      final lobe = math.pow(0.5 + 0.5 * math.cos(9 * theta), 2.4).toDouble();
      final r = radius * (1 - depth * (1 - lobe));
      final point = Offset(
        center.dx + math.cos(theta) * r,
        center.dy + math.sin(theta) * r,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path..close();
  }

  /// Always a plain circle now; [morph] is kept only so the colour/shadow
  /// animation can still follow the connection state.
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const depth = 0.0;
    final path = _path(size, depth);
    const rotation = 0.0;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(rotation);
    canvas.translate(-size.width / 2, -size.height / 2);

    canvas.save();
    canvas.translate(0, size.height * 0.012);
    canvas.drawPath(
      path,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10)
        ..color = color.withValues(alpha: 0.13),
    );
    canvas.restore();

    final shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(color, Colors.white, 0.10)!,
        color,
        Color.lerp(color, Colors.black, 0.18)!,
      ],
      stops: const [0, 0.46, 1],
    ).createShader(rect);
    canvas.drawPath(path, Paint()..shader = shader);

    // A soft top-left sheen keeps the surface from reading flat.
    canvas.save();
    canvas.clipPath(path);
    final sheenCenter = Offset(size.width * 0.34, size.height * 0.28);
    canvas.drawCircle(
      sheenCenter,
      size.width * 0.34,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.white.withValues(alpha: 0.12),
                Colors.white.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: sheenCenter, radius: size.width * 0.34),
            ),
    );
    canvas.restore();

    canvas.drawPath(
      _path(size, depth),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.15),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BlobPainter old) =>
      old.morph != morph || old.breath != breath || old.color != color;
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.5);
    const gap = math.pi / 7;
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        rect,
        -math.pi / 2 + i * (math.pi * 2 / 3),
        math.pi * 2 / 3 - gap,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter old) => old.color != color;
}
