import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/ui_moments.dart';

class SplitTunnelPage extends ConsumerStatefulWidget {
  const SplitTunnelPage({super.key, this.loader});

  /// Optional override for widget tests.
  final Future<List<InstalledApp>> Function()? loader;

  @override
  ConsumerState<SplitTunnelPage> createState() => _SplitTunnelPageState();
}

class _SplitTunnelPageState extends ConsumerState<SplitTunnelPage> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  List<InstalledApp> _apps = const <InstalledApp>[];
  bool _loading = true;
  String? _error;
  bool _onlySelected = false;
  bool _showSystem = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadApps() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loader = widget.loader ?? fetchInstalledApps;
      final list = await loader();
      if (!mounted) return;
      setState(() {
        _apps = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '读取应用列表失败：$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bypass = ref.watch(bypassPackagesProvider);
    final q = _query.trim().toLowerCase();

    final filtered = _apps.where((app) {
      final selected = bypass.contains(app.packageName);
      if (_onlySelected && !selected) return false;
      if (!_showSystem && app.isSystem && !selected) return false;
      if (q.isNotEmpty) {
        return app.label.toLowerCase().contains(q) ||
            app.packageName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('分应用代理'),
        actions: [
          if (bypass.isNotEmpty)
            TextButton(
              onPressed: () {
                _searchFocus.unfocus();
                ref.read(bypassPackagesProvider.notifier).clear();
              },
              child: const Text('清空'),
            ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: AppGradients.page(context)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: AppCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '勾选的应用将绕过 VPN 直连（适用于 TLS HTTPS、OpenVPN、TLS SMTP、SSH；下次连接时生效）。',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _searchCtrl,
                focusNode: _searchFocus,
                onTapOutside: (_) => _searchFocus.unfocus(),
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: '搜索应用名称或包名',
                  prefixIcon: const AppIcon(AppIconName.search, size: 18),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清除',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            _searchFocus.unfocus();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  FilterChip(
                    label: Text('仅显示已选 (${bypass.length})'),
                    selected: _onlySelected,
                    onSelected: (v) => setState(() => _onlySelected = v),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('显示系统应用'),
                    selected: _showSystem,
                    onSelected: (v) => setState(() => _showSystem = v),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: scheme.error),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _loadApps,
                              child: const Text('重试'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : filtered.isEmpty
                  ? Center(
                      child: Text(
                        _onlySelected ? '暂无已绕过的应用' : '没有匹配的应用',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final app = filtered[index];
                        final checked = bypass.contains(app.packageName);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            onTap: () => ref
                                .read(bypassPackagesProvider.notifier)
                                .toggle(app.packageName),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        app.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        app.packageName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                InkSwitch(
                                  value: checked,
                                  onChanged: (_) => ref
                                      .read(bypassPackagesProvider.notifier)
                                      .toggle(app.packageName),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
