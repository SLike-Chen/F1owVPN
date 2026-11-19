import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/connection_state.dart';
import '../models/protocol_type.dart';
import '../providers/app_providers.dart';
import '../providers/credential_providers.dart';
import '../views/onboarding/vpn_unlock_sheet.dart';

class ConnectButton extends ConsumerStatefulWidget {
  const ConnectButton({super.key});

  @override
  ConsumerState<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends ConsumerState<ConnectButton>
    with TickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat(reverse: true);
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _burst.addStatusListener((status) {
      if (status == AnimationStatus.completed) _burst.reset();
    });
  }

  @override
  void dispose() {
    _breath.dispose();
    _spin.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(connectionProvider);
    ref.listen(connectionProvider, (previous, next) {
      if (previous?.status != next.status &&
          next.status == ConnectionStatus.connected) {
        _burst.forward(from: 0);
        HapticFeedback.mediumImpact();
      }
    });

    final scheme = Theme.of(context).colorScheme;
    final connected = snapshot.status == ConnectionStatus.connected;
    final unverified = snapshot.status == ConnectionStatus.unverified;
    final busy = snapshot.busy || snapshot.status == ConnectionStatus.connecting;

    if (busy) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      if (_spin.isAnimating) {
        _spin.stop();
        _spin.value = 0;
      }
    }

    final Color color = switch (snapshot.status) {
      ConnectionStatus.connected => const Color(0xFF2E9E63),
      ConnectionStatus.error => const Color(0xFFE05252),
      ConnectionStatus.unverified => const Color(0xFFF2A33A),
      ConnectionStatus.connecting || ConnectionStatus.reconnecting => scheme.primary,
      _ => scheme.primary,
    };

    final String label = switch (snapshot.status) {
      ConnectionStatus.connected => '断开',
      ConnectionStatus.connecting => '取消',
      ConnectionStatus.disconnecting => '断开中',
      ConnectionStatus.reconnecting => '取消',
      ConnectionStatus.error => '重试',
      ConnectionStatus.unverified => '未验证',
      _ => '连接',
    };

    final IconData icon = switch (snapshot.status) {
      ConnectionStatus.connected => Icons.power_settings_new_rounded,
      ConnectionStatus.error => Icons.refresh_rounded,
      ConnectionStatus.unverified => Icons.warning_amber_rounded,
      _ => Icons.power_settings_new_rounded,
    };

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        final credential = ref.read(vpnCredentialProvider);
        if (!credential.hasPassword &&
            ref.read(protocolProvider) == ProtocolType.openvpn) {
          showVpnUnlockSheet(context);
          return;
        }
        ref.read(connectionProvider.notifier).toggle();
      },
      child: SizedBox(
        width: 244,
        height: 244,
        child: AnimatedBuilder(
          animation: Listenable.merge([_breath, _spin, _burst]),
          builder: (context, _) {
            final breath = Curves.easeInOut.transform(_breath.value);
            final energy = busy || connected ? 1.0 : 0.45;
            final glow = (0.10 + 0.13 * breath) * energy;
            final scale = 1 + 0.018 * breath * energy;
            final burst = _burst.value;
            return Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 238,
                  height: 238,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: glow),
                        blurRadius: 46 + 10 * breath,
                        spreadRadius: 6 + 6 * breath,
                      ),
                    ],
                  ),
                ),
                if (burst > 0 && burst < 1)
                  Opacity(
                    opacity: (1 - burst).clamp(0, 1),
                    child: Container(
                      width: 196 + 56 * burst,
                      height: 196 + 56 * burst,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.withValues(alpha: 0.45),
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
                if (busy)
                  RotationTransition(
                    turns: _spin,
                    child: CustomPaint(
                      size: const Size.square(226),
                      painter: _ArcPainter(color: color),
                    ),
                  ),
                AnimatedScale(
                  scale: _pressed ? 0.955 : scale,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOut,
                  child: Container(
                    width: 184,
                    height: 184,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [color, Color.lerp(color, Colors.black, 0.30)!],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            busy ? Icons.hourglass_top_rounded : icon,
                            key: ValueKey(busy ? 'busy' : snapshot.status),
                            color: Colors.white,
                            size: 50,
                          ),
                        ),
                        const SizedBox(height: 6),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: Text(
                            label,
                            key: ValueKey(label),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        if (unverified) ...[
                          const SizedBox(height: 4),
                          Text(
                            '待接入',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.55);
    canvas.drawArc(
      rect.deflate(1.5),
      -math.pi / 2,
      math.pi * 1.25,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcPainter oldDelegate) =>
      oldDelegate.color != color;
}
