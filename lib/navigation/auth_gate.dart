import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/session_providers.dart';
import '../views/auth/login_view.dart';
import '../views/auth/splash_view.dart';
import 'root_scaffold.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final Widget child = switch (session.status) {
      SessionStatus.restoring => const SplashView(key: ValueKey('splash')),
      SessionStatus.loggedOut => const LoginView(key: ValueKey('login')),
      SessionStatus.loggedIn => const RootScaffold(key: ValueKey('root')),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.985, end: 1).animate(animation),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
