import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/app_config.dart';
import '../../models/protocol_type.dart';
import '../../providers/app_providers.dart';
import '../../services/config_parsers.dart';
import '../../services/ikev2_profile_parser.dart';

class ConfigsView extends ConsumerWidget {
  const ConfigsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final configs = ref.watch(configsProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: [
              Text('配置', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: () => _import(context, ref),
                icon: const Icon(Icons.file_open_outlined, size: 18),
                label: const Text('导入'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _manualAdd(context, ref),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('手动填写'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: configs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.folder_open_outlined, size: 56, color: scheme.outline),
                        const SizedBox(height: 12),
                        Text('暂无配置', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          '支持导入 .conf（WireGuard）/ .ovpn（OpenVPN）/ .json（IKEv2 ss.php profile）。\n'
                          '本项目不使用 Mihomo/Clash 内核，不支持把 Clash 订阅 YAML 当作可连接配置。',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: configs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final c = configs[i];
                    final statusColor = c.ok ? const Color(0xFF4CAF50) : const Color(0xFFE53935);
                    return Card(
                      child: ListTile(
                        leading: Icon(c.protocol.icon, color: c.ok ? scheme.primary : scheme.error),
                        title: Text(c.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${c.protocol.label} · ${c.detail}'),
                            if (c.errors.isNotEmpty)
                              Text(c.errors.join('；'), style: TextStyle(fontSize: 11, color: scheme.error)),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(c.ok ? '已解析' : '格式错误',
                                style: TextStyle(fontSize: 11, color: statusColor)),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => ref.read(configsProvider.notifier).removeAt(i),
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
          ref.read(configsProvider.notifier).add(AppConfig(
                name: f.name,
                protocol: ProtocolType.wireguard,
                detail: 'WireGuard · ${wk.primaryEndpoint} · peers=${wk.peers.length}',
                ok: true,
                wireGuard: wk,
              ));
          messenger.showSnackBar(SnackBar(content: Text('WireGuard 配置解析成功：${wk.primaryEndpoint}')));
        } else {
          ref.read(configsProvider.notifier).add(AppConfig(
              name: f.name, protocol: ProtocolType.wireguard, detail: '解析失败', ok: false, errors: r.errors));
          messenger.showSnackBar(SnackBar(content: Text('WireGuard 解析失败：${r.errors.join('；')}')));
        }
      } else if (ext == 'ovpn') {
        final r = ConfigParsers.parseOpenVpn(content);
        if (r.ok) {
          final ov = r.value!;
          ref.read(configsProvider.notifier).add(AppConfig(
                name: f.name,
                protocol: ProtocolType.openvpn,
                detail: 'OpenVPN · ${ov.primaryRemote} · dev=${ov.dev}',
                ok: true,
                openVpn: ov,
              ));
          messenger.showSnackBar(SnackBar(content: Text('OpenVPN 配置解析成功：${ov.primaryRemote}')));
        } else {
          ref.read(configsProvider.notifier).add(AppConfig(
              name: f.name, protocol: ProtocolType.openvpn, detail: '解析失败', ok: false, errors: r.errors));
          messenger.showSnackBar(SnackBar(content: Text('OpenVPN 解析失败：${r.errors.join('；')}')));
        }
      } else if (ext == 'json') {
        try {
          final p = Ikev2ProfileParser.parse(content);
          ref.read(configsProvider.notifier).add(AppConfig(
                name: f.name,
                protocol: ProtocolType.ikev2,
                detail: 'IKEv2 · ${p.gateway} · ${p.type}',
                ok: true,
                ikev2: p,
              ));
          messenger.showSnackBar(SnackBar(content: Text('IKEv2 配置解析成功：${p.gateway}')));
        } catch (e) {
          ref.read(configsProvider.notifier).add(AppConfig(
              name: f.name, protocol: ProtocolType.ikev2, detail: '解析失败', ok: false, errors: ['$e']));
          messenger.showSnackBar(SnackBar(content: Text('IKEv2 解析失败：$e')));
        }
      } else {
        messenger.showSnackBar(const SnackBar(content: Text('仅支持 .conf / .ovpn / .json')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导入失败：$e')));
    }
  }

  Future<void> _manualAdd(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final serverCtrl = TextEditingController();
    var proto = ProtocolType.ikev2;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('手动添加配置'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: '名称')),
              const SizedBox(height: 8),
              TextField(controller: serverCtrl, decoration: const InputDecoration(labelText: '服务器地址')),
              const SizedBox(height: 8),
              DropdownButtonFormField<ProtocolType>(
                initialValue: proto,
                decoration: const InputDecoration(labelText: '协议'),
                items: [
                  for (final p in ProtocolType.values) DropdownMenuItem(value: p, child: Text(p.label)),
                ],
                onChanged: (v) => setSt(() => proto = v ?? proto),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('添加')),
          ],
        ),
      ),
    );
    if (ok == true) {
      ref.read(configsProvider.notifier).add(AppConfig(
            name: nameCtrl.text.trim().isEmpty ? '未命名配置' : nameCtrl.text.trim(),
            protocol: proto,
            detail: serverCtrl.text.trim().isEmpty ? '待填写' : serverCtrl.text.trim(),
            ok: true,
          ));
    }
  }
}
