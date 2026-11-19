import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/services/flow_api.dart';

/// Opt-in live check. Credentials are read from the environment and never
/// written to disk or printed.
///
///   $env:FLOWVPN_TEST_EMAIL='...'
///   $env:FLOWVPN_TEST_PASSWORD='...'
///   flutter test test/live_login_test.dart
void main() {
  final email = Platform.environment['FLOWVPN_TEST_EMAIL'];
  final password = Platform.environment['FLOWVPN_TEST_PASSWORD'];
  final appVersion = Platform.environment['FLOWVPN_TEST_APP_VERSION'];
  final enabled = email != null &&
      password != null &&
      email.trim().isNotEmpty &&
      password.isNotEmpty;

  test(
    'live login returns servers',
    () async {
      final api = FlowApiClient(appVersion: appVersion);
      addTearDown(api.close);
      final result = await api.login(email: email!.trim(), password: password!);
      expect(result.nodes, isNotEmpty);
      expect(result.rawServers, isNotEmpty);
      // ignore: avoid_print
      print('live login OK: ${result.nodes.length} nodes, '
          'first=${result.nodes.first.host}, '
          'verified=${result.credentialsVerified}, '
          'vpnPassword=${result.vpnPassword != null}');
    },
    skip: enabled ? false : 'set FLOWVPN_TEST_EMAIL / FLOWVPN_TEST_PASSWORD',
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
