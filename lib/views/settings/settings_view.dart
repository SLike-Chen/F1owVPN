import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../providers/credential_providers.dart';
import '../../providers/session_providers.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/ui_moments.dart';
import '../../widgets/user_avatar.dart';
import '../onboarding/vpn_unlock_sheet.dart';
import 'avatar_crop_page.dart';
import 'settings_pages.dart';
import 'split_tunnel_page.dart';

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

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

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
    final email = ref.watch(sessionProvider.select((s) => s.email));
    final sessionError = ref.watch(sessionProvider.select((s) => s.error));
    final nodeCount = ref.watch(nodesProvider.select((n) => n.length));
    final configCount = ref.watch(configsProvider.select((c) => c.length));
    final logCount = ref.watch(logProvider.select((l) => l.length));
    final hasVpnPassword = ref.watch(
      vpnCredentialProvider.select((c) => c.hasPassword),
    );
    final protocol = ref.watch(protocolProvider);
    final probeScope = ref.watch(probeScopeProvider);
    final bypassCount = ref.watch(
      bypassPackagesProvider.select((s) => s.length),
    );
    final confirmDisconnect = ref.watch(confirmDisconnectProvider);
    final avatarPath = ref.watch(avatarPathProvider);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 112),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
              child: Text(
                '设置',
                style: TextStyle(
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: scheme.onSurface,
                ),
              ),
            ),
            _section('账户'),
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
              child: Row(
                children: [
                  UserAvatar(
                    email: email,
                    avatarPath: avatarPath,
                    size: 50,
                    showEditBadge: true,
                    tooltip: '更换头像',
                    onTap: _showAvatarSheet,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          email.isEmpty ? '未登录' : email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          email.isEmpty
                              ? '尚未登录账户'
                              : '已同步 $nodeCount 个节点 · 点击头像可更换',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '刷新节点',
                    onPressed: () =>
                        ref.read(sessionProvider.notifier).refreshNodes(),
                    icon: const AppIcon(AppIconName.refresh, size: 19),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppGroup(
              children: [
                AppRow(
                  title: '连接密码',
                  subtitle: hasVpnPassword
                      ? '已完成验证，密码已加密保存于本机'
                      : '尚未获取，首次连接前需完成验证',
                  icon: AppIconName.key,
                  iconColor: hasVpnPassword
                      ? AppColors.connected
                      : scheme.onSurfaceVariant,
                  trailing: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide(color: appStrongBorder(context)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: () {
                      _unfocus();
                      showVpnUnlockSheet(
                        context,
                        forceRefresh: hasVpnPassword,
                      );
                    },
                    child: Text(hasVpnPassword ? '更新' : '立即获取'),
                  ),
                ),
                AppRow(
                  title: '退出登录',
                  icon: AppIconName.logout,
                  destructive: true,
                  onTap: _confirmLogout,
                ),
              ],
            ),
            if (sessionError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  sessionError,
                  style: TextStyle(fontSize: 11.5, color: scheme.error),
                ),
              ),
            _section('连接'),
            AppGroup(
              children: [
                AppRow(
                  title: '默认协议',
                  subtitle: '新建连接时优先使用的传输协议',
                  icon: AppIconName.defaultProtocol,
                  trailing: Text(
                    protocol.label,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  showChevron: true,
                  onTap: _pickProtocol,
                ),
                AppRow(
                  title: '协议说明与推荐',
                  subtitle: '了解各协议特点与适用场景',
                  icon: AppIconName.protocolGuide,
                  showChevron: true,
                  onTap: () {
                    _unfocus();
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProtocolsPage()),
                    );
                  },
                ),
                AppRow(
                  title: '测速范围',
                  subtitle: '一键测速的检测范围',
                  icon: AppIconName.speed,
                  trailing: Text(
                    probeScope == ProbeScope.all ? '全部节点' : '仅收藏',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  showChevron: true,
                  onTap: _pickProbeScope,
                ),
                AppRow(
                  title: '分应用代理',
                  subtitle: bypassCount == 0
                      ? '所有应用均通过隧道'
                      : '已绕过 $bypassCount 个应用直连',
                  icon: AppIconName.splitTunnel,
                  showChevron: true,
                  onTap: () {
                    _unfocus();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const SplitTunnelPage(),
                      ),
                    );
                  },
                ),
                AppRow(
                  title: '断开防误触',
                  subtitle: '已连接时需向右滑动确认断开',
                  icon: AppIconName.security,
                  trailing: InkSwitch(
                    value: confirmDisconnect,
                    onChanged: (v) =>
                        ref.read(confirmDisconnectProvider.notifier).set(v),
                  ),
                  onTap: () => ref
                      .read(confirmDisconnectProvider.notifier)
                      .set(!confirmDisconnect),
                ),
                Column(
                  children: [
                    AppRow(
                      title: '高级隧道参数',
                      subtitle: '自定义连接参数，一般无需修改',
                      icon: AppIconName.advanced,
                      trailing: AnimatedRotation(
                        turns: _showAdvanced ? 0.5 : 0,
                        duration: AppMotion.normal,
                        child: AppIcon(
                          AppIconName.chevronDown,
                          size: 16,
                          color: scheme.outline,
                          muted: true,
                        ),
                      ),
                      onTap: () =>
                          setState(() => _showAdvanced = !_showAdvanced),
                    ),
                    AnimatedSize(
                      duration: AppMotion.normal,
                      curve: AppMotion.enter,
                      alignment: Alignment.topCenter,
                      child: _showAdvanced
                          ? Column(
                              children: [
                                Divider(
                                  height: 0.6,
                                  thickness: 0.6,
                                  indent: 16,
                                  endIndent: 16,
                                  color: appSeparatorColor(context),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    16,
                                    16,
                                    16,
                                  ),
                                  child: Column(
                                    children: [
                                      TextField(
                                        controller: _tlsHostCtrl,
                                        enabled: _loaded,
                                        onTapOutside: (_) => _unfocus(),
                                        decoration: const InputDecoration(
                                          labelText: 'TLS 隧道主机',
                                          hintText: '留空则使用所选节点',
                                          prefixIconConstraints: BoxConstraints(
                                            minWidth: 42,
                                            minHeight: 42,
                                          ),
                                          prefixIcon: Center(
                                            widthFactor: 1.0,
                                            child: AppIcon(
                                              AppIconName.node,
                                              size: 18,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      TextField(
                                        controller: _tlsSniCtrl,
                                        enabled: _loaded,
                                        onTapOutside: (_) => _unfocus(),
                                        decoration: const InputDecoration(
                                          labelText: 'TLS SNI',
                                          hintText: 'www.domain.com',
                                          prefixIconConstraints: BoxConstraints(
                                            minWidth: 42,
                                            minHeight: 42,
                                          ),
                                          prefixIcon: Center(
                                            widthFactor: 1.0,
                                            child: AppIcon(
                                              AppIconName.protocol,
                                              size: 18,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: _sshPortCtrl,
                                              enabled: _loaded,
                                              onTapOutside: (_) => _unfocus(),
                                              keyboardType:
                                                  TextInputType.number,
                                              decoration: const InputDecoration(
                                                labelText: 'SSH 端口',
                                                hintText: '2222',
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: TextField(
                                              controller: _sshTargetCtrl,
                                              enabled: _loaded,
                                              onTapOutside: (_) => _unfocus(),
                                              keyboardType:
                                                  TextInputType.number,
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
                                        child: FilledButton(
                                          onPressed: _saveTunnel,
                                          child: const Text('保存参数'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ],
            ),
            _section('外观'),
            AppGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const AppIconBadge(
                            icon: AppIconName.theme,
                            size: 32,
                            radius: 10,
                            iconSize: 18,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '主题',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.2,
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _ThemeSegmented(
                        mode: mode,
                        onChanged: (value) =>
                            ref.read(themeModeProvider.notifier).set(value),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _section('通用'),
            AppGroup(
              children: [
                AppRow(
                  title: '配置',
                  subtitle: '导入本地配置文件或手动添加',
                  icon: AppIconName.config,
                  trailing: _CountBadge(count: configCount),
                  showChevron: true,
                  onTap: () {
                    _unfocus();
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ConfigsPage()),
                    );
                  },
                ),
                AppRow(
                  title: '日志',
                  subtitle: '查看连接过程与运行日志',
                  icon: AppIconName.logs,
                  trailing: _CountBadge(count: logCount),
                  showChevron: true,
                  onTap: () {
                    _unfocus();
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LogsPage()),
                    );
                  },
                ),
              ],
            ),
            _section('关于'),
            AppGroup(
              children: [
                AppRow(
                  title: 'F1ow',
                  subtitle: 'FlowVPN 独立开源客户端',
                  icon: AppIconName.about,
                  trailing: Text(
                    'v${AppInfo.version}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                AppRow(
                  title: '开源组件',
                  subtitle: 'OpenVPN (ics-openvpn)、strongSwan、dartssh2、WireGuard',
                  icon: AppIconName.opensource,
                  showChevron: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
    child: Text(
      title,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Future<void> _showAvatarSheet() async {
    _unfocus();
    final hasAvatar = ref.read(avatarPathProvider) != null;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '账户头像',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(ctx).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const AppIcon(AppIconName.file, size: 22),
                        title: const Text('从本地选择图片'),
                        subtitle: const Text('选择本地图片作为头像，保存于本机'),
                        onTap: () => Navigator.pop(ctx, 'pick'),
                      ),
                      if (hasAvatar)
                        ListTile(
                          leading: const AppIcon(AppIconName.refresh, size: 22),
                          title: const Text('恢复默认头像'),
                          onTap: () => Navigator.pop(ctx, 'reset'),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'pick') {
      await _pickAvatar();
    } else if (action == 'reset') {
      await _resetAvatar();
    }
  }

  Future<void> _pickAvatar() async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await ref.read(avatarPathProvider.notifier).pickSource();
    if (!mounted || picked.cancelled) return;
    if (!picked.ok) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('头像选择失败：${picked.error ?? '请重试'}')),
        );
      return;
    }

    final source = picked.source!;
    final res = await Navigator.of(context).push<AvatarPickResult>(
      MaterialPageRoute(builder: (_) => AvatarCropPage(source: source)),
    );
    if (res == null || res.cancelled) {
      await ref.read(avatarPathProvider.notifier).discardSource(source.path);
      return;
    }
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            res.saved ? '头像已更新' : '头像保存失败：${res.error ?? '请重试'}',
          ),
        ),
      );
  }

  Future<void> _resetAvatar() async {
    await ref.read(avatarPathProvider.notifier).clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('已恢复默认头像')));
  }

  Future<void> _pickProbeScope() async {
    _unfocus();
    final current = ref.read(probeScopeProvider);
    final picked = await showModalBottomSheet<ProbeScope>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '测速范围',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(ctx).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (scope, title, sub) in const [
                        (ProbeScope.all, '全部节点', '检测列表中的全部节点，结果更全面'),
                        (ProbeScope.favorites, '仅收藏节点', '仅检测已收藏的节点与地区，速度更快'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: PlanPickerCard(
                            selected: scope == current,
                            onTap: () => Navigator.pop(ctx, scope),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: Theme.of(ctx).colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  sub,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(ctx)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked != null) ref.read(probeScopeProvider.notifier).set(picked);
  }

  Future<void> _pickProtocol() async {
    _unfocus();
    final current = ref.read(protocolProvider);
    final available = ProtocolType.values
        .where((p) => p != ProtocolType.wireguard)
        .toList(growable: false);
    final picked = await showModalBottomSheet<ProtocolType>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Row(
                  children: [
                    Text(
                      '默认协议',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(ctx).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final p in available)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: PlanPickerCard(
                            selected: p == current,
                            onTap: () => Navigator.pop(ctx, p),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                AppIcon(p.icon, size: 22),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.label,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: Theme.of(ctx)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        p.shortSummary,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(ctx)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked != null) ref.read(protocolProvider.notifier).set(picked);
  }

  Future<void> _saveTunnel() async {
    _unfocus();
    final storage = ref.read(storageServiceProvider);
    await storage.savePref(
      StorageService.kTlsTunnelHost,
      _tlsHostCtrl.text.trim(),
    );
    await storage.savePref(
      StorageService.kTlsTunnelSni,
      _tlsSniCtrl.text.trim(),
    );
    await storage.savePref(StorageService.kSshPort, _sshPortCtrl.text.trim());
    await storage.savePref(
      StorageService.kSshTargetPort,
      _sshTargetCtrl.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('隧道参数已保存')));
  }

  Future<void> _confirmLogout() async {
    _unfocus();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录？'),
        content: const Text('本机保存的账号凭据会被清除，节点缓存也会一并删除。长按下方按钮以确认退出。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          HoldToConfirmButton(
            label: '长按退出登录',
            destructive: true,
            onConfirmed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(sessionProvider.notifier).logout();
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      '$count',
      style: TextStyle(
        fontSize: 13,
        color: scheme.onSurfaceVariant,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// iOS segmented control: grey track, white thumb that slides between options.
class _ThemeSegmented extends StatelessWidget {
  const _ThemeSegmented({required this.mode, required this.onChanged});

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  static const _options = <(ThemeMode, String)>[
    (ThemeMode.system, '跟随系统'),
    (ThemeMode.light, '浅色'),
    (ThemeMode.dark, '深色'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selectedIndex = _options
        .indexWhere((option) => option.$1 == mode)
        .clamp(0, 2);
    return LayoutBuilder(
      builder: (context, constraints) {
        final segmentWidth = (constraints.maxWidth - 6) / _options.length;
        return Container(
          height: 40,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: appSurfaceColor(context),
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(color: appRecessedBorder(context), width: 1),
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: AppMotion.normal,
                curve: AppMotion.enter,
                left: segmentWidth * selectedIndex,
                width: segmentWidth,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: dark ? AppColors.toneDark : AppColors.cardLight,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: appCardBorder(context), width: 1),
                    boxShadow: AppShadows.pill(context),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final option in _options)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(option.$1),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: AppMotion.normal,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: option.$1 == mode
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: option.$1 == mode
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                            ),
                            child: Text(option.$2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class ProtocolRow extends StatelessWidget {
  const ProtocolRow({super.key, required this.protocol});

  final ProtocolType protocol;

  ({String label, Color color}) get _status => switch (protocol) {
    ProtocolType.openvpn ||
    ProtocolType.ikev2 ||
    ProtocolType.tlsHttps ||
    ProtocolType.tlsSmtp ||
    ProtocolType.ssh => (label: '可用', color: AppColors.connected),
    // Official WireGuard endpoints are heavily rate-limited; disabled in UI for v1.0.
    ProtocolType.wireguard => (label: '暂不开放', color: AppColors.warning),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = _status;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 14, 11),
      child: Row(
        children: [
          AppIcon(protocol.icon, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  protocol.label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  protocol.plainIntro,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: status.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  status.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: status.color,
                  ),
                ),
              ),
              if (protocol.recommendation != null) ...[
                const SizedBox(height: 5),
                Text(
                  protocol.recommendation!,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
