import 'dart:convert';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;

import '../models/node.dart';
import 'flow_server_parser.dart';
import 'vpn_crypto.dart';

class FlowApiException implements Exception {
  const FlowApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FlowLoginResult {
  const FlowLoginResult({
    required this.nodes,
    required this.rawServers,
    this.credentialsVerified = true,
    this.vpnPassword,
  });

  final List<VpnNode> nodes;
  final String rawServers;
  final bool credentialsVerified;
  final String? vpnPassword;
}

/// Client for the FlowVPN Android account API.
///
/// The request shape mirrors `LoginViewModel` / `FlowServerRepository` from the
/// official APK. Credentials are only kept in memory for the duration of a call.
class FlowApiClient {
  FlowApiClient({
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
    String? appVersion,
  })  : _client = client ?? http.Client(),
        appVersion = appVersion ?? '1.3.0';

  final http.Client _client;
  final Duration timeout;
  final String appVersion;

  static const List<String> _serverHosts = <String>[
    'ssl3cdn.com',
    'configuredevice.com',
    '01fibre.com',
    '131.143.242.95',
    '51.178.141.165',
    '140.235.11.153',
    '51.79.87.148',
  ];

  String get _locale {
    final locale = ui.PlatformDispatcher.instance.locale;
    final country = locale.countryCode;
    if (country == null || country.isEmpty) return locale.languageCode;
    return '${locale.languageCode}_$country';
  }

  Future<FlowLoginResult> login({
    required String email,
    required String password,
  }) async {
    final body = <String, String>{
      'c': '${email.length + password.length * 1087}',
      'anydomain': 'true',
      'e': VpnCrypto.loginDigest(
        email: email,
        password: password,
        salt: 'flow1087',
      ),
      'pe': VpnCrypto.encryptByPublic(password),
      'ue': VpnCrypto.encryptByPublic(email),
      'he': VpnCrypto.loginDigest(
        email: email,
        password: password,
        salt: 'flowflow1087',
      ),
      'local': _locale,
    };
    final uri = Uri.https('01fibre.com', '/vpn/android/login.php', {
      'email': email,
      'v': appVersion,
    });

    final response = await _post(uri, body);
    final decoded = _tryDecodeJsonObject(response);
    if (decoded != null) {
      final servers = decoded['s']?.toString() ?? '';
      if (servers.trim() == '.') {
        throw const FlowApiException('账号或密码错误');
      }
      final nodes = FlowServerParser.parseCsv(servers);
      if (nodes.isNotEmpty) {
        return FlowLoginResult(
          nodes: nodes,
          rawServers: servers,
          vpnPassword: VpnCrypto.decryptByPublic(decoded['pe']?.toString()),
        );
      }
    }

    // The login endpoint currently answers 200 with an empty body even for the
    // official client. Fall back to the server-list endpoint so the app remains
    // usable; the VPN credentials themselves are validated by the tunnel.
    final nodes = await fetchServers(username: email.trim());
    return FlowLoginResult(
      nodes: nodes,
      rawServers: nodes.map((n) => '${n.name},${n.host},${n.country}').join('\n'),
      credentialsVerified: false,
    );
  }

  Future<List<VpnNode>> fetchServers({required String username}) async {
    final body = <String, String>{
      'anydomain': 'true',
      'ue': VpnCrypto.encryptByPublic(username),
      'ue2': VpnCrypto.encryptByPublic('${username}flowflowflowyourboat'),
      'local': _locale,
    };
    FlowApiException? lastError;
    for (final host in _serverHosts) {
      final uri = Uri.https(host, '/vpn/android/getServers.php');
      try {
        final response = await _post(uri, body);
        final decoded = _decodeJsonObject(response);
        final nodes = FlowServerParser.parseCsv(decoded['s']?.toString());
        if (nodes.isNotEmpty) return nodes;
      } on FlowApiException catch (e) {
        lastError = e;
      } catch (_) {
        lastError = const FlowApiException('无法连接服务器列表接口');
      }
    }
    throw lastError ?? const FlowApiException('无法获取服务器列表');
  }

  Future<String> fetchIkev2Profile({
    required String serverName,
    required String host,
    required String username,
  }) async {
    final uri = Uri.https('configuredevice.com', '/ss.php', {
      'name': serverName,
      'host': host,
      'username': username,
    });
    try {
      final response = await _client.get(uri, headers: _headers).timeout(timeout);
      if (response.statusCode != 200) {
        throw FlowApiException('配置下发失败（HTTP ${response.statusCode}）');
      }
      return utf8.decode(response.bodyBytes);
    } on FlowApiException {
      rethrow;
    } catch (_) {
      throw const FlowApiException('无法连接配置下发接口');
    }
  }

  Future<String> _post(Uri uri, Map<String, String> body) async {
    try {
      final response = await _client
          .post(uri, headers: _headers, body: body)
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw FlowApiException('服务暂不可用（HTTP ${response.statusCode}）');
      }
      return utf8.decode(response.bodyBytes);
    } on FlowApiException {
      rethrow;
    } catch (_) {
      throw const FlowApiException('网络连接失败，请检查网络后重试');
    }
  }

  Map<String, dynamic> _decodeJsonObject(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      throw const FlowApiException('服务器返回了空响应');
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // fall through to a friendly error
    }
    throw const FlowApiException('服务器响应格式异常');
  }

  Map<String, dynamic>? _tryDecodeJsonObject(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static const Map<String, String> _headers = <String, String>{
    'Content-Type': 'application/x-www-form-urlencoded',
    'Accept': 'application/json, text/plain, */*',
    'User-Agent': 'FlowVPN/1.0.0 (Android)',
  };

  void close() => _client.close();
}
