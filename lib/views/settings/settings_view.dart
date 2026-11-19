import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../services/storage_service.dart';

class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key});

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _tlsHostCtrl = TextEditingController();
  final _tlsSniCtrl = TextEditingController();
  final _sshPortCtrl = TextEditingController();
  final _sshTargetCtrl = TextEditingController();
  bool _obscure = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadCreds();
  }

  Future<void> _loadCreds() async {
    final storage = ref.read(storageServiceProvider);
    final u = await storage.readUsername();
    final p = await storage.readPassword();
    final tlsHost = await storage.readPref(StorageService.kTlsTunnelHost);
    final tlsSni = await storage.readPref(StorageService.kTlsTunnelSni);
    final sshPort = await storage.readPref(StorageService.kSshPort);
    final sshTarget = await storage.readPref(StorageService.kSshTargetPort);
    if (!mounted) return;
    setState(() {
      _userCtrl.text = u ?? '';
      _passCtrl.text = p ?? '';
      _tlsHostCtrl.text = tlsHost ?? '';
      _tlsSniCtrl.text = tlsSni ?? '';
      _sshPortCtrl.text = sshPort ?? '';
      _sshTargetCtrl.text = sshTarget ?? '';
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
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

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _section(context, '主题外观'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('模式', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 6),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('跟随系统'), icon: Icon(Icons.brightness_auto_outlined)),
                      ButtonSegment(value: ThemeMode.light, label: Text('浅色'), icon: Icon(Icons.light_mode_outlined)),
                      ButtonSegment(value: ThemeMode.dark, label: Text('深色'), icon: Icon(Icons.dark_mode_outlined)),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Material You 动态取色'),
                    subtitle: const Text('跟随系统壁纸颜色（仅设备支持时生效）'),
                    value: dynamicColor,
                    onChanged: (v) => ref.read(dynamicColorEnabledProvider.notifier).set(v),
                  ),
                  const SizedBox(height: 8),
                  Text('预设主题', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < kThemePresets.length; i++)
                        _presetChip(context, i, preset == i, kThemePresets[i]),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _section(context, '账号凭据（安全存储）'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _userCtrl,
                    enabled: _loaded,
                    decoration: const InputDecoration(labelText: '账号（邮箱）', prefixIcon: Icon(Icons.person_outline)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passCtrl,
                    enabled: _loaded,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: '密码',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('保存到安全存储'),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: _clear,
                        child: const Text('清除凭据'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('账号密码仅存储于 flutter_secure_storage，绝不硬编码或写入日志。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline)),
                ],
              ),
            ),
          ),
          _section(context, '隧道参数（TLS / SSH，可选）'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _tlsHostCtrl,
                    enabled: _loaded,
                    decoration: const InputDecoration(
                        labelText: 'TLS 隧道主机（缺省=所选节点）', prefixIcon: Icon(Icons.dns_outlined)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _tlsSniCtrl,
                    enabled: _loaded,
                    decoration: const InputDecoration(
                        labelText: 'TLS SNI（缺省 www.domain.com）', prefixIcon: Icon(Icons.badge_outlined)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _sshPortCtrl,
                          enabled: _loaded,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'SSH 端口（缺省 2222）'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _sshTargetCtrl,
                          enabled: _loaded,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'SSH 目标端口（缺省 1194）'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: _saveTunnel,
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('保存隧道参数'),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('仅影响 TLS HTTPS / TLS SMTP / SSH 的传输层；数据面仍未验证。',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline)),
                  ),
                ],
              ),
            ),
          ),
          _section(context, '协议状态说明'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final p in ProtocolStatusNotes.all)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, size: 16),
                          const SizedBox(width: 8),
                          Expanded(child: Text(p, style: Theme.of(context).textTheme.bodySmall)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          _section(context, '许可证与关于'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('FlowVPN 独立客户端 · v1.0.0', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    '本应用为独立实现，未复制 FlClash 源码，仅参考其 v0.9.3 的视觉与交互。\n'
                    '第三方组件：ics-openvpn / OpenVPN3（GPLv2 相关义务）、strongSwan（GPLv2）、sshj（Apache-2.0）、'
                    'WireGuard Android Tunnel（MIT/Apache）。完整声明见 THIRD_PARTY_NOTICES.md。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8, left: 4),
        child: Text(title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
      );

  Widget _presetChip(BuildContext context, int index, bool selected, ThemePreset p) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => ref.read(themePresetIndexProvider.notifier).set(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: p.seed,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: selected ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
          ),
          const SizedBox(height: 4),
          Text(p.name, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final u = _userCtrl.text.trim();
    final p = _passCtrl.text;
    if (u.isEmpty || p.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('账号和密码不能为空')));
      return;
    }
    await ref.read(storageServiceProvider).saveCredentials(u, p);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已保存到安全存储')));
  }

  Future<void> _clear() async {
    await ref.read(storageServiceProvider).clearCredentials();
    if (!mounted) return;
    setState(() {
      _userCtrl.clear();
      _passCtrl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已清除凭据')));
  }

  Future<void> _saveTunnel() async {
    final s = ref.read(storageServiceProvider);
    await s.savePref(StorageService.kTlsTunnelHost, _tlsHostCtrl.text.trim());
    await s.savePref(StorageService.kTlsTunnelSni, _tlsSniCtrl.text.trim());
    await s.savePref(StorageService.kSshPort, _sshPortCtrl.text.trim());
    await s.savePref(StorageService.kSshTargetPort, _sshTargetCtrl.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('隧道参数已保存')));
  }
}

class ProtocolStatusNotes {
  static const List<String> all = [
    'WireGuard：本项目新增；原生内核待接入，未验证。',
    'OpenVPN：官方为 TCP 1194 + 内置 Fort-Funston 证书 + 账号认证；原生内核待接入，未验证。',
    'IPSec/IKEv2：官方用 strongSwan + EAP 用户名密码，profile 由 ss.php 下发；系统 API 集成待完成，未验证。',
    'TLS HTTPS：外层 TLS 443 + HTTP CONNECT + OpenVPN；未验证。',
    'TLS SMTP：外层 TLS 465 + 伪 SMTP + OpenVPN；未验证。',
    'SSH：sshj/dartssh2 + direct-tcpip 转发；未验证。',
  ];
}
