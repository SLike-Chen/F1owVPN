import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../providers/credential_providers.dart';
import '../../providers/session_providers.dart';
import '../../services/storage_service.dart';
import '../onboarding/vpn_unlock_sheet.dart';

class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key});

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> {
  final _tlsHostCtrl = TextEditingController();
  final _tlsSniCtrl = TextEditingController();
  final _sshPortCtrl = TextEditingController();
  final _sshTargetCtrl = TextEditingController();
  bool _loaded = false;
  bool _showAdvanced = false;

  @override
  void initState() {
    super.initState();
    _loadTunnelPrefs();
  }

  Future<void> _loadTunnelPrefs() async {
    final storage = ref.read(storageServiceProvider);
    final tlsHost = await storage.readPref(StorageService.kTlsTunnelHost);
    final tlsSni = await storage.readPref(StorageService.kTlsTunnelSni);
    final sshPort = await storage.readPref(StorageService.kSshPort);
    final sshTarget = await storage.readPref(StorageService.kSshTargetPort);
    if (!mounted) return;
    setState(() {
      _tlsHostCtrl.text = tlsHost ?? '';
      _tlsSniCtrl.text = tlsSni ?? '';
      _sshPortCtrl.text = sshPort ?? '';
      _sshTargetCtrl.text = sshTarget ?? '';
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _tlsHostCtrl.dispose();
    _tlsSniCtrl.dispose();
    _sshPortCtrl.dispose();
    _sshTargetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mode = ref.watch(themeModeProvider);
    final preset = ref.watch(themePresetIndexProvider);
    final dynamicColor = ref.watch(dynamicColorEnabledProvider);
    final session = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
            children: [
              _section(context, '账号'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: scheme.primaryContainer,
                            ),
                            alignment: Alignment.center,
                            child: RegExp('[A-Za-z]').hasMatch(
                              session.email.isEmpty ? '' : session.email[0],
                            )
                                ? Text(
                                    session.email.isEmpty
                                        ? 'F'
                                        : session.email[0].toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  )
                                : Icon(
                                    Icons.person_rounded,
                                    color: scheme.onPrimaryContainer,
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  session.email.isEmpty ? '未登录' : session.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                Text(
                                  '凭据保存在本机安全存储',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: scheme.outline,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: '刷新节点',
                            onPressed: () => ref
                                .read(sessionProvider.notifier)
                                .refreshNodes(),
                            icon: const Icon(Icons.sync_rounded),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      Builder(builder: (context) {
                        final credential = ref.watch(vpnCredentialProvider);
                        return Row(
                          children: [
                            Icon(
                              credential.hasPassword
                                  ? Icons.key_rounded
                                  : Icons.key_off_rounded,
                              size: 20,
                              color: credential.hasPassword
                                  ? scheme.primary
                                  : scheme.outline,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '连接密码',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  Text(
                                    credential.hasPassword
                                        ? '已获取并保存在本机'
                                        : '未获取，连接前需完成一次网页验证',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: scheme.outline),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => showVpnUnlockSheet(context),
                              child: Text(
                                credential.hasPassword ? '重新获取' : '去获取',
                              ),
                            ),
                          ],
                        );
                      }),
                      if (session.error != null) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            session.error!,
                            style: TextStyle(color: scheme.error, fontSize: 12),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _confirmLogout,
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('退出登录'),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${ref.watch(nodesProvider).length} 个节点已缓存',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.outline,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _section(context, '主题外观'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('模式', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('跟随系统'),
                            icon: Icon(Icons.brightness_auto_outlined),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('浅色'),
                            icon: Icon(Icons.light_mode_outlined),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('深色'),
                            icon: Icon(Icons.dark_mode_outlined),
                          ),
                        ],
                        selected: {mode},
                        onSelectionChanged: (s) =>
                            ref.read(themeModeProvider.notifier).set(s.first),
                      ),
                      const SizedBox(height: 14),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Material You 动态取色'),
                        subtitle: const Text('使用系统壁纸颜色；开启时预设主题不生效'),
                        value: dynamicColor,
                        onChanged: (v) =>
                            ref.read(dynamicColorEnabledProvider.notifier).set(v),
                      ),
                      const SizedBox(height: 8),
                      Text('预设主题', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          for (var i = 0; i < kThemePresets.length; i++)
                            _presetChip(
                              context,
                              i,
                              !dynamicColor && preset == i,
                              kThemePresets[i],
                            ),
                        ],
                      ),
                      if (dynamicColor)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            '点击任意预设主题会关闭动态取色并立即应用。',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.outline,
                                ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              _section(context, '连接偏好'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.hub_outlined),
                      title: const Text('默认协议'),
                      subtitle: Text(ref.watch(protocolProvider).label),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _pickProtocol,
                    ),
                    Divider(
                      height: 1,
                      indent: 56,
                      color: scheme.outlineVariant.withValues(alpha: 0.3),
                    ),
                    ListTile(
                      leading: const Icon(Icons.tune_rounded),
                      title: const Text('高级隧道参数'),
                      subtitle: const Text('TLS / SSH 旁路参数，通常无需修改'),
                      trailing: AnimatedRotation(
                        turns: _showAdvanced ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(Icons.expand_more_rounded),
                      ),
                      onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _showAdvanced
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              child: Column(
                                children: [
                                  TextField(
                                    controller: _tlsHostCtrl,
                                    enabled: _loaded,
                                    decoration: const InputDecoration(
                                      labelText: 'TLS 隧道主机',
                                      hintText: '留空则使用所选节点',
                                      prefixIcon: Icon(Icons.dns_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _tlsSniCtrl,
                                    enabled: _loaded,
                                    decoration: const InputDecoration(
                                      labelText: 'TLS SNI',
                                      hintText: 'www.domain.com',
                                      prefixIcon: Icon(Icons.badge_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _sshPortCtrl,
                                          enabled: _loaded,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'SSH 端口',
                                            hintText: '2222',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: TextField(
                                          controller: _sshTargetCtrl,
                                          enabled: _loaded,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'SSH 目标端口',
                                            hintText: '1194',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: FilledButton.tonalIcon(
                                      onPressed: _saveTunnel,
                                      icon: const Icon(Icons.save_outlined, size: 18),
                                      label: const Text('保存参数'),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
              _section(context, '协议状态'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < ProtocolStatusNotes.all.length; i++) ...[
                        _statusRow(context, ProtocolStatusNotes.all[i]),
                        if (i != ProtocolStatusNotes.all.length - 1)
                          const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ),
              _section(context, '关于'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'FlowVPN · v1.0.0',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '独立 Android 客户端。协议实现参考 FlowVPN 2.31.208，'
                        '不复制 FlClash 源码，也不使用 Mihomo / Clash 内核。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '第三方组件：ics-openvpn / OpenVPN3、strongSwan、sshj、'
                        'WireGuard Android Tunnel。完整声明见 THIRD_PARTY_NOTICES.md。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8, left: 4),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
      );

  Widget _statusRow(BuildContext context, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(Icons.info_outline_rounded, size: 15),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
      ],
    );
  }

  Widget _presetChip(BuildContext context, int index, bool selected, ThemePreset p) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        ref.read(dynamicColorEnabledProvider.notifier).set(false);
        ref.read(themePresetIndexProvider.notifier).set(index);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: p.seed,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.onSurface
                    : Colors.transparent,
                width: 2.5,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: p.seed.withValues(alpha: 0.35),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: selected ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
          ),
          const SizedBox(height: 5),
          Text(p.name, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }

  Future<void> _pickProtocol() async {
    final current = ref.read(protocolProvider);
    final available = ProtocolType.values
        .where((p) => p != ProtocolType.wireguard)
        .toList(growable: false);
    final picked = await showModalBottomSheet<ProtocolType>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in available)
              ListTile(
                leading: Icon(p.icon),
                title: Text(p.label),
                subtitle: Text(p.subtitle),
                trailing: p == current ? const Icon(Icons.check_circle_rounded) : null,
                onTap: () => Navigator.pop(ctx, p),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) ref.read(protocolProvider.notifier).set(picked);
  }

  Future<void> _saveTunnel() async {
    final storage = ref.read(storageServiceProvider);
    await storage.savePref(StorageService.kTlsTunnelHost, _tlsHostCtrl.text.trim());
    await storage.savePref(StorageService.kTlsTunnelSni, _tlsSniCtrl.text.trim());
    await storage.savePref(StorageService.kSshPort, _sshPortCtrl.text.trim());
    await storage.savePref(StorageService.kSshTargetPort, _sshTargetCtrl.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('隧道参数已保存')),
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录？'),
        content: const Text('本机保存的账号凭据会被清除，节点缓存也会一并删除。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('退出')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(sessionProvider.notifier).logout();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

class ProtocolStatusNotes {
  static const List<String> all = [
    'OpenVPN：官方 TCP 1194 + Fort-Funston 证书 + 账号认证，原生内核接入中。',
    'IPSec / IKEv2：官方 strongSwan EAP；系统 Profile 待真机验证。',
    'TLS HTTPS / TLS SMTP：外层 TLS 隧道，用于绕过端口封锁，待接入 OpenVPN 数据面。',
    'SSH：direct-tcpip 转发到 1194，待接入 TUN 数据面。',
    'WireGuard：官方服务端不支持，本版本不提供入口。',
  ];
}
