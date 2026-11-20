import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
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
      body: _PageBackdrop(child: SafeArea(top: false, child: ConfigsView())),
    );
  }
}

class LogsPage extends StatelessWidget {
  const LogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: _BackOnlyAppBar(),
      body: _PageBackdrop(child: SafeArea(top: false, child: LogsView())),
    );
  }
}

class _PageBackdrop extends StatelessWidget {
  const _PageBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppGradients.page(context)),
      child: child,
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
      backgroundColor: Colors.transparent,
      toolbarHeight: 44,
      leading: const BackButton(),
      title: const SizedBox.shrink(),
      actions: const [],
    );
  }
}
