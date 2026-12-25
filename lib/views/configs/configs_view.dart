import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';

import '../../models/app_config.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../services/config_parsers.dart';
import '../../services/ikev2_profile_parser.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_icons.dart';

class ConfigsView extends ConsumerWidget {
  const ConfigsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final configs = ref.watch(configsProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '配置',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  Text(
                    '${configs.length} 个本地配置',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (configs.isNotEmpty) ...[
                IconButton(
                  tooltip: '手动填写',
                  onPressed: () => _manualAdd(context, ref),
                  icon: const AppIcon(AppIconName.edit, size: 21),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.55,
                    ),
                    foregroundColor: scheme.onSurfaceVariant,
                    minimumSize: const Size.square(38),
                    fixedSize: const Size.square(38),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _import(context, ref),
                  icon: const AppIcon(AppIconName.file, size: 18),
                  label: const Text('导入'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: configs.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: AppCard(
                        padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: scheme.primary.withValues(alpha: 0.12),
                              ),
                              child: AppIcon(AppIconName.config, size: 34),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              '还没有配置',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '导入 .ovpn / .conf / .json，或手动填写服务器信息。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.45,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => _import(context, ref),
                                    icon: const AppIcon(
                                      AppIconName.file,
                                      size: 18,
                                    ),
                                    label: const Text('导入文件'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    onPressed: () => _manualAdd(context, ref),
                                    icon: const AppIcon(
                                      AppIconName.edit,
                                      size: 18,
                                    ),
                                    label: const Text('手动填写'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Clash 订阅 YAML 不能直接作为隧道配置连接',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: scheme.outline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                  itemCount: configs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final c = configs[i];
                    final statusColor = c.ok
                        ? AppColors.connected
                        : AppColors.danger;
                    return AppCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: AppIcon(
                          c.protocol.icon,
                          size: 25,
                          color: c.ok ? null : scheme.error,
                        ),
                        title: Text(c.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${c.protocol.label} · ${c.detail}'),
                            if (c.errors.isNotEmpty)
                              Text(
                                c.errors.join('；'),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: scheme.error,
                                ),
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              c.ok ? '已解析' : '格式错误',
                              style: TextStyle(
                                fontSize: 11,
                                color: statusColor,
                              ),
                            ),
                            IconButton(
                              icon: const AppIcon(AppIconName.trash, size: 20),
                              onPressed: () => ref
                                  .read(configsProvider.notifier)
                                  .removeAt(i),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['conf', 'ovpn', 'json'],
      );
      if (files.isEmpty) return;
      final f = files.first;
      final path = f.path;
      if (path == null) {
        messenger.showSnackBar(const SnackBar(content: Text('无法读取文件路径')));
        return;
      }
      final content = await File(path).readAsString();
      final ext = (f.extension ?? '').toLowerCase();

      if (ext == 'conf') {
        final r = ConfigParsers.parseWireGuard(content);
        if (r.ok) {
          final wk = r.value!;
          ref
              .read(configsProvider.notifier)
              .add(
                AppConfig(
                  name: f.name,
                  protocol: ProtocolType.wireguard,
                  detail:
                      'WireGuard · ${wk.primaryEndpoint} · peers=${wk.peers.length}',
                  ok: true,
                  wireGuard: wk,
                ),
              );
          messenger.showSnackBar(
            SnackBar(content: Text('WireGuard 配置解析成功：${wk.primaryEndpoint}')),
          );
        } else {
          ref
              .read(configsProvider.notifier)
              .add(
                AppConfig(
                  name: f.name,
                  protocol: ProtocolType.wireguard,
                  detail: '解析失败',
                  ok: false,
                  errors: r.errors,
                ),
              );
          messenger.showSnackBar(
            SnackBar(content: Text('WireGuard 解析失败：${r.errors.join('；')}')),
          );
        }
      } else if (ext == 'ovpn') {
        final r = ConfigParsers.parseOpenVpn(content);
        if (r.ok) {
          final ov = r.value!;
          ref
              .read(configsProvider.notifier)
              .add(
                AppConfig(
                  name: f.name,
                  protocol: ProtocolType.openvpn,
                  detail: 'OpenVPN · ${ov.primaryRemote} · dev=${ov.dev}',
                  ok: true,
                  openVpn: ov,
                ),
              );
          messenger.showSnackBar(
            SnackBar(content: Text('OpenVPN 配置解析成功：${ov.primaryRemote}')),
          );
        } else {
          ref
              .read(configsProvider.notifier)
              .add(
                AppConfig(
                  name: f.name,
                  protocol: ProtocolType.openvpn,
                  detail: '解析失败',
                  ok: false,
                  errors: r.errors,
                ),
              );
          messenger.showSnackBar(
            SnackBar(content: Text('OpenVPN 解析失败：${r.errors.join('；')}')),
          );
        }
      } else if (ext == 'json') {
        try {
          final p = Ikev2ProfileParser.parse(content);
          ref
              .read(configsProvider.notifier)
              .add(
                AppConfig(
                  name: f.name,
                  protocol: ProtocolType.ikev2,
                  detail: 'IKEv2 · ${p.gateway} · ${p.type}',
                  ok: true,
                  ikev2: p,
                ),
              );
          messenger.showSnackBar(
            SnackBar(content: Text('IKEv2 配置解析成功：${p.gateway}')),
          );
        } catch (e) {
          ref
              .read(configsProvider.notifier)
              .add(
                AppConfig(
                  name: f.name,
                  protocol: ProtocolType.ikev2,
                  detail: '解析失败',
                  ok: false,
                  errors: ['$e'],
                ),
              );
          messenger.showSnackBar(SnackBar(content: Text('IKEv2 解析失败：$e')));
        }
      } else {
        messenger.showSnackBar(
          const SnackBar(content: Text('仅支持 .conf / .ovpn / .json')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导入失败：$e')));
    }
  }

  Future<void> _manualAdd(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final nameCtrl = TextEditingController();
    final serverCtrl = TextEditingController();
    var proto = ProtocolType.ikev2;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSt) => AlertDialog(
            title: const Text('手动添加配置'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: '名称'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: serverCtrl,
                    decoration: const InputDecoration(labelText: '服务器地址'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<ProtocolType>(
                    initialValue: proto,
                    decoration: const InputDecoration(labelText: '协议'),
                    items: [
                      for (final p in ProtocolType.values.where(
                        (p) => p != ProtocolType.wireguard,
                      ))
                        DropdownMenuItem(value: p, child: Text(p.label)),
                    ],
                    onChanged: (v) => setSt(() => proto = v ?? proto),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('添加'),
              ),
            ],
          ),
        ),
      );
      if (ok == true) {
        ref
            .read(configsProvider.notifier)
            .add(
              AppConfig(
                name: nameCtrl.text.trim().isEmpty
                    ? '未命名配置'
                    : nameCtrl.text.trim(),
                protocol: proto,
                detail: serverCtrl.text.trim().isEmpty
                    ? '待填写'
                    : serverCtrl.text.trim(),
                ok: true,
              ),
            );
      }
    } finally {
      nameCtrl.dispose();
      serverCtrl.dispose();
    }
  }
}
