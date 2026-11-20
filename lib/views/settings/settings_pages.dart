import 'package:material_ui/material_ui.dart';

import '../configs/configs_view.dart';
import '../logs/logs_view.dart';

/// Pushed pages keep the large in-page title and only add a compact back
/// affordance, matching iOS large-title navigation.
class ConfigsPage extends StatelessWidget {
  const ConfigsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: _BackOnlyAppBar(),
      body: SafeArea(top: false, child: ConfigsView()),
    );
  }
}

class LogsPage extends StatelessWidget {
  const LogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: _BackOnlyAppBar(),
      body: SafeArea(top: false, child: LogsView()),
    );
  }
}

class _BackOnlyAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _BackOnlyAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(44);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 44,
      leading: const BackButton(),
      title: const SizedBox.shrink(),
      actions: const [],
    );
  }
}
