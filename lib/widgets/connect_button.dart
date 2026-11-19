import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/connection_state.dart';
import '../providers/app_providers.dart';

class ConnectButton extends ConsumerStatefulWidget {
  const ConnectButton({super.key});

  @override
  ConsumerState<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends ConsumerState<ConnectButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(connectionProvider);
    final scheme = Theme.of(context).colorScheme;

    final connected = snapshot.status == ConnectionStatus.connected;
    final unverified = snapshot.status == ConnectionStatus.unverified;
    final busy = snapshot.busy || snapshot.status == ConnectionStatus.connecting;

    if (connected || busy) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      if (_pulse.isAnimating) {
        _pulse.stop();
        _pulse.value = 0;
      }
    }

    final Color color = switch (snapshot.status) {
      ConnectionStatus.connected => const Color(0xFF4CAF50),
      ConnectionStatus.error => const Color(0xFFE53935),
      ConnectionStatus.unverified => const Color(0xFFFFB300),
      ConnectionStatus.connecting || ConnectionStatus.reconnecting => scheme.primary,
      _ => scheme.primary,
    };

    final String label = switch (snapshot.status) {
      ConnectionStatus.connected => '断开',
      ConnectionStatus.connecting => '连接中',
      ConnectionStatus.disconnecting => '断开中',
      ConnectionStatus.reconnecting => '重连中',
      ConnectionStatus.error => '重试',
      ConnectionStatus.unverified => '未验证',
      _ => '连接',
    };

    return GestureDetector(
      onTap: () => ref.read(connectionProvider.notifier).toggle(),
      child: SizedBox(
        width: 220,
        height: 220,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            final glow = (connected || busy) ? (0.18 + 0.20 * _pulse.value) : 0.10;
            final scale = (connected || busy) ? (1.0 + 0.02 * _pulse.value) : 1.0;
            return Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: glow),
                        blurRadius: 48,
                        spreadRadius: 10,
                      ),
                    ],
                  ),
                ),
                Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 176,
                    height: 176,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [color, Color.lerp(color, Colors.black, 0.28)!],
                      ),
                      border: Border.all(
                        color: color.withValues(alpha: 0.55),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          unverified ? Icons.warning_amber_rounded : Icons.power_settings_new_rounded,
                          color: Colors.white,
                          size: 52,
                        ),
                        const SizedBox(height: 6),
                        Text(label,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1)),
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
