import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/credential_providers.dart';
import '../../widgets/app_icons.dart';
import '../../services/flow_portal.dart';

Future<bool?> showVpnUnlockSheet(
  BuildContext context, {
  bool requireWireGuard = false,
  bool forceRefresh = false,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => VpnUnlockSheet(
      requireWireGuard: requireWireGuard,
      forceRefresh: forceRefresh,
    ),
  );
}

const Map<String, String> _animalNames = <String, String>{
  'duck': '鸭子',
  'owl': '猫头鹰',
  'bull': '公牛',
  'cow': '奶牛',
  'mouse': '老鼠',
  'panda': '熊猫',
  'rabbit': '兔子',
  'kangaroo': '袋鼠',
  'elephant': '大象',
  'camel': '骆驼',
  'fox': '狐狸',
  'penguin': '企鹅',
  'giraffe': '长颈鹿',
  'squirrel': '松鼠',
  'crocodile': '鳄鱼',
  'cat': '猫',
  'dog': '狗',
  'horse': '马',
  'tiger': '老虎',
  'lion': '狮子',
  'monkey': '猴子',
  'sheep': '绵羊',
  'pig': '猪',
  'chicken': '鸡',
  'frog': '青蛙',
  'bear': '熊',
  'wolf': '狼',
  'deer': '鹿',
  'turtle': '乌龟',
  'snake': '蛇',
  'fish': '鱼',
  'butterfly': '蝴蝶',
  'bee': '蜜蜂',
  'bird': '鸟',
  'bat': '蝙蝠',
  'seal': '海豹',
  'goat': '山羊',
  'donkey': '驴',
  'hippo': '河马',
  'rhino': '犀牛',
  'zebra': '斑马',
  'koala': '考拉',
  'hedgehog': '刺猬',
  'snail': '蜗牛',
  'spider': '蜘蛛',
  'crab': '螃蟹',
  'dolphin': '海豚',
  'whale': '鲸鱼',
  'shark': '鲨鱼',
  'octopus': '章鱼',
  'ant': '蚂蚁',
  'dragonfly': '蜻蜓',
  'ladybug': '瓢虫',
  'rooster': '公鸡',
  'turkey': '火鸡',
  'swan': '天鹅',
  'parrot': '鹦鹉',
  'eagle': '鹰',
  'peacock': '孔雀',
};

String animalLabel(String prompt) {
  final key = prompt.trim().toLowerCase();
  final zh = _animalNames[key];
  return zh == null ? prompt : '$zh（$key）';
}

class VpnUnlockSheet extends ConsumerStatefulWidget {
  const VpnUnlockSheet({
    super.key,
    this.requireWireGuard = false,
    this.forceRefresh = false,
  });

  final bool requireWireGuard;
  final bool forceRefresh;

  @override
  ConsumerState<VpnUnlockSheet> createState() => _VpnUnlockSheetState();
}

class _VpnUnlockSheetState extends ConsumerState<VpnUnlockSheet> {
  int? _lastChoice;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(vpnCredentialProvider);
      final needsUnlock =
          widget.forceRefresh ||
          !state.hasPassword ||
          (widget.requireWireGuard && !state.hasWireGuard);
      if (needsUnlock &&
          (widget.forceRefresh || state.challenge == null) &&
          !state.loading) {
        ref.read(vpnCredentialProvider.notifier).start();
      }
    });
  }

  Future<void> _choose(int index) async {
    HapticFeedback.selectionClick();
    setState(() => _lastChoice = index);
    final ok = await ref.read(vpnCredentialProvider.notifier).choose(index);
    if (!mounted) return;
    if (ok) {
      _completed = true;
      HapticFeedback.mediumImpact();
    } else {
      setState(() => _lastChoice = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(vpnCredentialProvider);
    final challenge = state.challenge;
    final ready =
        state.hasPassword &&
        (!widget.requireWireGuard || state.hasWireGuard) &&
        (!widget.forceRefresh || _completed);

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: scheme.primaryContainer,
                  ),
                  child: AppIcon(
                    AppIconName.security,
                    size: 26,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '启用 VPN 连接',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '一次验证，之后自动连接',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: ready
                  ? _SuccessBody(
                      onDone: () => Navigator.of(context).pop(true),
                    )
                  : _CaptchaBody(
                      state: state,
                      challenge: challenge,
                      lastChoice: _lastChoice,
                      requireWireGuard:
                          widget.requireWireGuard || widget.forceRefresh,
                      onChoose: _choose,
                      onRetry: () =>
                          ref.read(vpnCredentialProvider.notifier).start(),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SuccessBody extends StatelessWidget {
  const _SuccessBody({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        const SizedBox(height: 18),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.7, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.elasticOut,
          builder: (context, value, child) =>
              Transform.scale(scale: value, child: child),
          child: Container(
            width: 92,
            height: 92,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF2E9E63),
            ),
            child: const AppIcon(
              AppIconName.check,
              size: 44,
              color: Colors.white,
              muted: true,
              strokeWidth: 2.2,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          '连接密码已获取',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          '已安全保存在本机，之后打开 App 即可直接连接。',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(onPressed: onDone, child: const Text('开始使用')),
        ),
      ],
    );
  }
}

class _CaptchaBody extends StatelessWidget {
  const _CaptchaBody({
    required this.state,
    required this.challenge,
    required this.lastChoice,
    required this.requireWireGuard,
    required this.onChoose,
    required this.onRetry,
  });

  final VpnCredentialState state;
  final PortalCaptchaChallenge? challenge;
  final int? lastChoice;
  final bool requireWireGuard;
  final ValueChanged<int> onChoose;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: scheme.primaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(kRadius - 6),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(
                AppIconName.info,
                size: 19,
                color: scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  requireWireGuard
                      ? '完成一次人机验证即可同步连接密码与 WireGuard 密钥，选对下面的图片即可。'
                      : 'FlowVPN 网页端要求完成一次人机验证才会下发连接密码。'
                        '选对下面的图片即可，之后不会再询问。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (state.loading && challenge == null)
          const _CaptchaLoading()
        else if (challenge != null)
          ..._challengeSection(context, scheme, challenge!)
        else
          Column(
            children: [
              const SizedBox(height: 24),
              AppIcon(
                AppIconName.wifiOff,
                size: 44,
                color: scheme.outline,
                muted: true,
              ),
              const SizedBox(height: 12),
              Text(
                state.error ?? '验证码加载失败',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const AppIcon(AppIconName.refresh, size: 19),
                label: const Text('重新加载'),
              ),
            ],
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: state.error == null || challenge == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    state.error!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.error),
                  ),
                ),
        ),
      ],
    );
  }

  List<Widget> _challengeSection(
    BuildContext context,
    ColorScheme scheme,
    PortalCaptchaChallenge challenge,
  ) {
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              '请选择图片：',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (state.submitting)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        animalLabel(challenge.prompt),
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.w900, color: scheme.primary),
      ),
      const SizedBox(height: 14),
      IgnorePointer(
        ignoring: state.submitting,
        child: Opacity(
          opacity: state.submitting ? 0.55 : 1,
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: challenge.options.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.86,
            ),
            itemBuilder: (context, index) {
              final option = challenge.options[index];
              final selected = lastChoice == index;
              return _CaptchaTile(
                index: index,
                option: option,
                selected: selected,
                onTap: () => onChoose(index),
              );
            },
          ),
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: TextButton.icon(
          onPressed: state.submitting ? null : onRetry,
          icon: const AppIcon(AppIconName.refresh, size: 18),
          label: const Text('看不清，换一组'),
        ),
      ),
    ];
  }
}

class _CaptchaTile extends StatelessWidget {
  const _CaptchaTile({
    required this.index,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final PortalCaptchaOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary : Colors.transparent,
              width: 2.5,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (option.bytes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(3),
                  child: Image.memory(
                    option.bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),
                )
              else
                AppIcon(
                  AppIconName.imageOff,
                  color: scheme.outline,
                  size: 21,
                  muted: true,
                ),
              Positioned(
                left: 4,
                top: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptchaLoading extends StatelessWidget {
  const _CaptchaLoading();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        const SizedBox(height: 8),
        SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '正在获取验证码…',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 10,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.86,
          ),
          itemBuilder: (context, index) => _PulseBox(delay: index * 60),
        ),
      ],
    );
  }
}

class _PulseBox extends StatefulWidget {
  const _PulseBox({required this.delay});

  final int delay;

  @override
  State<_PulseBox> createState() => _PulseBoxState();
}

class _PulseBoxState extends State<_PulseBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _controller.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: scheme.surfaceContainerHighest.withValues(
            alpha: 0.35 + 0.35 * _controller.value,
          ),
        ),
      ),
    );
  }
}
