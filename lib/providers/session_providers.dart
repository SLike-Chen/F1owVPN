import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/log_entry.dart';
import '../services/flow_api.dart';
import '../services/flow_server_parser.dart';
import 'app_providers.dart';

final flowApiProvider = Provider<FlowApiClient>((ref) {
  final client = FlowApiClient();
  ref.onDispose(client.close);
  return client;
});

enum SessionStatus { restoring, loggedOut, loggedIn }

class SessionState {
  const SessionState({
    required this.status,
    this.email = '',
    this.error,
    this.busy = false,
    this.usingCache = false,
  });

  final SessionStatus status;
  final String email;
  final String? error;
  final bool busy;
  final bool usingCache;

  bool get loggedIn => status == SessionStatus.loggedIn;

  SessionState copyWith({
    SessionStatus? status,
    String? email,
    String? error,
    bool? busy,
    bool? usingCache,
    bool clearError = false,
  }) {
    return SessionState(
      status: status ?? this.status,
      email: email ?? this.email,
      error: clearError ? null : (error ?? this.error),
      busy: busy ?? this.busy,
      usingCache: usingCache ?? this.usingCache,
    );
  }
}

final sessionProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

class SessionController extends Notifier<SessionState> {
  bool _restoreStarted = false;

  @override
  SessionState build() {
    if (!_restoreStarted) {
      _restoreStarted = true;
      Future.microtask(restore);
    }
    return const SessionState(status: SessionStatus.restoring);
  }

  Future<void> restore() async {
    try {
      final storage = ref.read(storageServiceProvider);
      final email = await storage.readUsername();
      final password = await storage.readPassword();
      if (email == null ||
          password == null ||
          email.trim().isEmpty ||
          password.isEmpty) {
        state = const SessionState(status: SessionStatus.loggedOut);
        return;
      }

      final cached = FlowServerParser.parseCsv(await storage.readServersCsv());
      if (cached.isNotEmpty) {
        ref.read(nodesProvider.notifier).replace(cached);
      }
      state = SessionState(
        status: SessionStatus.loggedIn,
        email: email,
        usingCache: cached.isNotEmpty,
      );
      unawaited(refreshNodes(silent: true));
    } catch (_) {
      state = const SessionState(status: SessionStatus.loggedOut);
    }
  }

  Future<void> login({required String email, required String password}) async {
    if (state.busy) return;
    final normalizedEmail = email.trim();
    state = SessionState(
      status: SessionStatus.loggedOut,
      email: normalizedEmail,
      busy: true,
    );
    try {
      final result = await ref.read(flowApiProvider).login(
            email: normalizedEmail,
            password: password,
          );
      final storage = ref.read(storageServiceProvider);
      await storage.saveCredentials(normalizedEmail, password);
      final vpnPassword = result.vpnPassword;
      if (vpnPassword != null && vpnPassword.isNotEmpty) {
        await storage.saveVpnPassword(vpnPassword);
      }
      await storage.saveServersCsv(result.rawServers);
      ref.read(nodesProvider.notifier).replace(result.nodes);
      state = SessionState(
        status: SessionStatus.loggedIn,
        email: normalizedEmail,
      );
      ref.read(logProvider.notifier).add(
            LogLevel.info,
            'Auth',
            '登录成功，获取到 ${result.nodes.length} 个节点',
          );
      if (!result.credentialsVerified) {
        ref.read(logProvider.notifier).add(
              LogLevel.warning,
              'Auth',
              '登录接口未返回校验结果；密码将在建立隧道时验证',
            );
      }
    } on FlowApiException catch (e) {
      state = SessionState(
        status: SessionStatus.loggedOut,
        email: normalizedEmail,
        error: e.message,
      );
    } catch (_) {
      state = SessionState(
        status: SessionStatus.loggedOut,
        email: normalizedEmail,
        error: '登录失败，请稍后重试',
      );
    }
  }

  Future<void> refreshNodes({bool silent = false}) async {
    if (state.status != SessionStatus.loggedIn || state.email.isEmpty) return;
    try {
      final nodes = await ref
          .read(flowApiProvider)
          .fetchServers(username: state.email);
      await ref.read(storageServiceProvider).saveServersCsv(
            nodes.map((n) => '${n.name},${n.host},${n.country}').join('\n'),
          );
      ref.read(nodesProvider.notifier).replace(nodes);
      state = state.copyWith(
        usingCache: false,
        clearError: true,
      );
      ref.read(logProvider.notifier).add(
            LogLevel.info,
            'Nodes',
            '节点列表已更新（${nodes.length} 个）',
          );
    } on FlowApiException catch (e) {
      if (!silent) {
        state = state.copyWith(error: e.message);
      }
      ref.read(logProvider.notifier).add(
            LogLevel.warning,
            'Nodes',
            '节点刷新失败：${e.message}',
          );
    } catch (_) {
      if (!silent) {
        state = state.copyWith(error: '节点刷新失败，请检查网络');
      }
    }
  }

  Future<void> logout() async {
    await ref.read(connectionProvider.notifier).disconnect();
    await ref.read(storageServiceProvider).clearSession();
    ref.read(nodesProvider.notifier).replace(const []);
    state = const SessionState(status: SessionStatus.loggedOut);
  }

  void clearError() {
    if (state.error != null) state = state.copyWith(clearError: true);
  }
}
