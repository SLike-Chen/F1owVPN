import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/flow_portal.dart';
import 'app_providers.dart';

final flowPortalProvider = Provider<FlowPortalClient>((ref) {
  final client = FlowPortalClient();
  ref.onDispose(client.close);
  return client;
});

class VpnCredentialState {
  const VpnCredentialState({
    this.hasPassword = false,
    this.hasWireGuard = false,
    this.loading = false,
    this.submitting = false,
    this.challenge,
    this.error,
    this.justUnlocked = false,
  });

  final bool hasPassword;
  final bool hasWireGuard;
  final bool loading;
  final bool submitting;
  final PortalCaptchaChallenge? challenge;
  final String? error;
  final bool justUnlocked;

  VpnCredentialState copyWith({
    bool? hasPassword,
    bool? hasWireGuard,
    bool? loading,
    bool? submitting,
    PortalCaptchaChallenge? challenge,
    String? error,
    bool? justUnlocked,
    bool clearChallenge = false,
    bool clearError = false,
  }) {
    return VpnCredentialState(
      hasPassword: hasPassword ?? this.hasPassword,
      hasWireGuard: hasWireGuard ?? this.hasWireGuard,
      loading: loading ?? this.loading,
      submitting: submitting ?? this.submitting,
      challenge: clearChallenge ? null : (challenge ?? this.challenge),
      error: clearError ? null : (error ?? this.error),
      justUnlocked: justUnlocked ?? this.justUnlocked,
    );
  }
}

final vpnCredentialProvider =
    NotifierProvider<VpnCredentialController, VpnCredentialState>(
  VpnCredentialController.new,
);

/// Owns the one-time website verification that yields the tunnel password.
class VpnCredentialController extends Notifier<VpnCredentialState> {
  bool _started = false;

  @override
  VpnCredentialState build() {
    if (!_started) {
      _started = true;
      Future<void>.microtask(refresh);
    }
    return const VpnCredentialState(loading: true);
  }

  Future<void> refresh() async {
    final storage = ref.read(storageServiceProvider);
    String? password;
    bool hasWg = false;
    try {
      password = await storage.readVpnPassword();
      hasWg = await storage.readWireGuardAccount() != null;
    } catch (_) {}
    state = state.copyWith(
      hasPassword: password != null && password.isNotEmpty,
      hasWireGuard: hasWg,
      loading: false,
    );
  }

  Future<void> start() async {
    if (state.loading || state.submitting) return;
    state = state.copyWith(
      loading: true,
      clearError: true,
      justUnlocked: false,
    );
    try {
      final challenge = await ref.read(flowPortalProvider).loadChallenge();
      state = state.copyWith(
        loading: false,
        challenge: challenge,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e is FlowPortalException ? e.message : '无法打开网页验证，请检查网络后重试',
      );
    }
  }

  Future<bool> choose(int index) async {
    final challenge = state.challenge;
    if (challenge == null || state.submitting) return false;
    state = state.copyWith(submitting: true, clearError: true);
    final storage = ref.read(storageServiceProvider);
    try {
      final email = await storage.readUsername() ?? '';
      final password = await storage.readPassword() ?? '';
      if (email.isEmpty || password.isEmpty) {
        state = state.copyWith(submitting: false, error: '登录信息已失效，请重新登录');
        return false;
      }
      final outcome = await ref.read(flowPortalProvider).unlock(
            email: email,
            password: password,
            challenge: challenge,
            choice: index,
          );
      switch (outcome) {
        case PortalLoginSuccess(:final vpnPassword, :final wireGuard):
          await storage.saveVpnPassword(vpnPassword);
          if (wireGuard != null) {
            await storage.saveWireGuardAccount(wireGuard);
          }
          state = state.copyWith(
            hasPassword: true,
            hasWireGuard: wireGuard != null || state.hasWireGuard,
            submitting: false,
            justUnlocked: true,
            clearChallenge: true,
            clearError: true,
          );
          return true;
        case PortalLoginCaptcha(:final challenge, :final message):
          state = state.copyWith(
            submitting: false,
            challenge: challenge,
            error: message ?? '图片选择不正确，请再试一次',
          );
          return false;
      }
    } catch (e) {
      state = state.copyWith(
        submitting: false,
        error: e is FlowPortalException ? e.message : '验证失败，请稍后重试',
      );
      return false;
    }
  }

  void clearUnlockedFlag() {
    if (state.justUnlocked) state = state.copyWith(justUnlocked: false);
  }
}
