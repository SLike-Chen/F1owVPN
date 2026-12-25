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
import 'ui_moments.dart';

/// UI Moments inspired primary action: **Breath Orb** + **Tide Ring**.
///
/// - Idle: stark monochrome circle with crisp 1px rim.
/// - Connected: two concentric hairline rings breathing on a 4-second cycle
///   with the outer ring lagging behind, plus a subtle semantic emerald ring.
/// - Connecting / Busy: rotating **Tide Ring** dual-arc monochrome stroke.
/// - When `confirmDisconnectProvider` is enabled, disconnecting opens a
///   [SwipeToConfirmBar] sheet to prevent accidental taps.
class ConnectButton extends ConsumerStatefulWidget {
  const ConnectButton({super.key, this.size = 196, this.compact = false});

  final double size;
  final bool compact;

  @override
  ConsumerState<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends ConsumerState<ConnectButton>
    with TickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4000),
  );
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );
  late final AnimationController _statePop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  late final AnimationController _shake = AnimationController(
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
  }

  @override
  void dispose() {
    _breath.dispose();
    _spin.dispose();
    _burst.dispose();
    _statePop.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _showSwipeDisconnectSheet() async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '断开连接',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(ctx).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '已开启断开防误触，向右滑动以断开当前 VPN 隧道。',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              SwipeToConfirmBar(
                label: '向右滑动断开连接',
                destructive: true,
                onConfirmed: () => Navigator.of(ctx).pop(true),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(connectionProvider.notifier).disconnect();
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(connectionProvider);
    ref.listen(connectionProvider, (previous, next) {
      if (previous?.status == next.status) return;
      if (next.status == ConnectionStatus.connected) {
        _burst.forward(from: 0);
        HapticFeedback.mediumImpact();
      } else if (next.status == ConnectionStatus.error) {
        _shake.forward(from: 0);
        HapticFeedback.heavyImpact();
      }
      _statePop.forward(from: 0);
    });

    final scheme = Theme.of(context).colorScheme;
    final connected = snapshot.status == ConnectionStatus.connected;
    final unverified = snapshot.status == ConnectionStatus.unverified;
    final busy = snapshot.busy;
    final inForeground = ref.watch(appInForegroundProvider);
    final activeTab = ref.watch(tabIndexProvider);
    final shouldBreathe = connected && inForeground && activeTab == 0;

    if (shouldBreathe) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else if (_breath.isAnimating) {
      _breath.stop();
      _breath.value = 0;
    }

    if (busy && inForeground) {
      if (!_spin.isAnimating) _spin.repeat();
    } else if (_spin.isAnimating) {
      _spin.stop();
      _spin.value = 0;
    }

    final orbColor = switch (snapshot.status) {
      ConnectionStatus.error => AppColors.danger,
      ConnectionStatus.unverified => AppColors.warning,
      _ => scheme.primary,
    };
    final orbFg = switch (snapshot.status) {
      ConnectionStatus.error => Colors.white,
      ConnectionStatus.unverified => const Color(0xFF18181B),
      _ => scheme.onPrimary,
    };
    final ringColor = connected ? AppColors.connected : orbColor;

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
    final core = size * 0.68;

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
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
          if (connected && ref.read(confirmDisconnectProvider)) {
            _showSwipeDisconnectSheet();
            return;
          }
          ref.read(connectionProvider.notifier).toggle();
        },
        child: SizedBox.square(
          dimension: size,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: orbColor),
            duration: AppMotion.slow,
            curve: AppMotion.enter,
            builder: (context, animatedColor, _) {
              final tone = animatedColor ?? orbColor;
              return AnimatedBuilder(
                animation: Listenable.merge([
                  _breath,
                  _spin,
                  _burst,
                  _statePop,
                  _shake,
                ]),
                builder: (context, _) {
                  final breath = Curves.easeInOut.transform(_breath.value);
                  final outerLag = Curves.easeInOut.transform(
                    (_breath.value - 0.18).clamp(0.0, 1.0),
                  );
                  final pop = AppMotion.spring.transform(_statePop.value);
                  final orbScale =
                      (0.94 + 0.06 * pop) *
                      (connected ? (1 + 0.03 * breath) : 1.0);
                  final burst = _burst.value;
                  final shake = _shake.value < 1
                      ? math.sin(_shake.value * math.pi * 5) *
                            (1 - _shake.value) *
                            5
                      : 0.0;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // Breath Orb: two concentric hairline rings with phase lag.
                      if (connected) ...[
                        Container(
                          width: core + (size - core) * (0.48 + 0.24 * breath),
                          height: core + (size - core) * (0.48 + 0.24 * breath),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: ringColor.withValues(
                                alpha: 0.34 + 0.26 * (1 - breath),
                              ),
                              width: 1.0,
                            ),
                          ),
                        ),
                        Container(
                          width:
                              core + (size - core) * (0.78 + 0.22 * outerLag),
                          height:
                              core + (size - core) * (0.78 + 0.22 * outerLag),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: ringColor.withValues(
                                alpha: 0.16 + 0.14 * (1 - outerLag),
                              ),
                              width: 1.0,
                            ),
                          ),
                        ),
                      ] else if (!busy)
                        Container(
                          width: size * 0.94,
                          height: size * 0.94,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: appStrongBorder(context),
                              width: 1.0,
                            ),
                          ),
                        ),

                      // One-shot pulse ring when connected.
                      if (burst > 0 && burst < 1)
                        IgnorePointer(
                          child: Opacity(
                            opacity: (1 - burst).clamp(0.0, 1.0),
                            child: Container(
                              width: core * (0.95 + 0.42 * burst),
                              height: core * (0.95 + 0.42 * burst),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: ringColor.withValues(alpha: 0.7),
                                  width: 1.6,
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Tide Ring rotating arc when connecting/busy.
                      if (busy)
                        RotationTransition(
                          turns: _spin,
                          child: CustomPaint(
                            size: Size.square(size * 0.94),
                            painter: _TideRingPainter(color: tone),
                          ),
                        ),

                      // Core Orb with tactile radial surface + physical drop shadow.
                      AnimatedScale(
                        scale: _pressed ? 0.90 : orbScale,
                        duration: _pressed
                            ? const Duration(milliseconds: 90)
                            : AppMotion.normal,
                        curve: _pressed ? AppMotion.exit : AppMotion.spring,
                        child: Transform.translate(
                          offset: Offset(shake, 0),
                          child: Container(
                            width: core,
                            height: core,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: _orbGradient(
                                context,
                                snapshot.status,
                                tone,
                              ),
                              border: Border.all(
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? Colors.white.withValues(alpha: 0.24)
                                    : Colors.white.withValues(alpha: 0.14),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? 0.48
                                        : 0.24,
                                  ),
                                  blurRadius: 14,
                                  spreadRadius: -2,
                                  offset: const Offset(0, 6),
                                ),
                                if (connected)
                                  ...AppShadows.glow(AppColors.connected, 0.55),
                              ],
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FadeScaleSwitcher(
                                    child: AppIcon(
                                      icon,
                                      key: ValueKey('$icon'),
                                      color: orbFg,
                                      muted: true,
                                      size: size *
                                          (widget.compact ? 0.28 : 0.19),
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
                                          color: orbFg,
                                          fontSize: size * 0.08,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.2,
                                          height: 1.1,
                                        ),
                                      ),
                                    ),
                                    if (connected || busy) ...[
                                      SizedBox(height: size * 0.02),
                                      Text(
                                        connected
                                            ? _formatDuration(snapshot.duration)
                                            : '请稍候',
                                        style: TextStyle(
                                          color: orbFg.withValues(alpha: 0.72),
                                          fontSize: size * 0.052,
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
                                          color: orbFg.withValues(alpha: 0.78),
                                          fontSize: size * 0.048,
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

  static RadialGradient _orbGradient(
    BuildContext context,
    ConnectionStatus status,
    Color tone,
  ) {
    if (status == ConnectionStatus.error ||
        status == ConnectionStatus.unverified) {
      return RadialGradient(
        center: const Alignment(-0.28, -0.32),
        radius: 1.05,
        colors: [
          Color.lerp(tone, Colors.white, 0.16)!,
          tone,
          Color.lerp(tone, Colors.black, 0.18)!,
        ],
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const RadialGradient(
        center: Alignment(-0.28, -0.32),
        radius: 1.05,
        colors: [Color(0xFFFFFFFF), Color(0xFFDCE3EE)],
      );
    }
    return const RadialGradient(
      center: Alignment(-0.28, -0.32),
      radius: 1.05,
      stops: [0.0, 0.58, 1.0],
      colors: [Color(0xFF2B3445), Color(0xFF111827), Color(0xFF090D16)],
    );
  }

  static String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

class _TideRingPainter extends CustomPainter {
  const _TideRingPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.5);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color.withValues(alpha: 0.16);
    canvas.drawOval(rect, track);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 0.62, false, arc);
    canvas.drawArc(rect, math.pi / 2, math.pi * 0.34, false, arc);
  }

  @override
  bool shouldRepaint(covariant _TideRingPainter old) => old.color != color;
}
