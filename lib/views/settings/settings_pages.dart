import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';
import '../../models/protocol_type.dart';
import '../../widgets/app_card.dart';
import '../configs/configs_view.dart';
import '../logs/logs_view.dart';
import 'settings_view.dart';

/// Pushed pages keep the large in-page title and only add a compact back
/// affordance, matching iOS large-title navigation.
class ConfigsPage extends StatelessWidget {
  const ConfigsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PageBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _BackOnlyAppBar(),
        body: SafeArea(top: false, child: ConfigsView()),
      ),
    );
  }
}

class LogsPage extends StatelessWidget {
  const LogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PageBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _BackOnlyAppBar(),
        body: SafeArea(top: false, child: LogsView()),
      ),
    );
  }
}

class ProtocolsPage extends StatelessWidget {
  const ProtocolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _PageBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const _BackOnlyAppBar(),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                    child: Text(
                      '协议说明',
                      style: TextStyle(
                        fontSize: 30,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  AppGroup(
                    footer:
                        '选择建议：日常使用建议首选「TLS HTTPS」；若网络环境畅通且追求更高速度，可尝试「OpenVPN」；如遇连接受限，可依次切换至「TLS SMTP」或「SSH」。',
                    children: [
                      for (final p in ProtocolType.values) ProtocolRow(protocol: p),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
