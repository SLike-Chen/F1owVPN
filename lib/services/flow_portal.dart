import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models/tunnel_config.dart';
import 'config_parsers.dart';

/// Talks to the FlowVPN website client area.
///
/// The Android login endpoint (`login.php`) no longer returns the VPN
/// password, so the only reliable source is the website client area. It is
/// protected by a one-time "pick the animal" captcha, which the app renders
/// natively. The fetched password is stored in secure storage and reused for
/// every later connection.
///
/// `www.flowvpn.com` is resolved through a pinned address when the system DNS
/// answer looks poisoned (some networks return social-network IPs).
class FlowPortalClient {
  FlowPortalClient({
    this.preferredIp = '149.56.149.223',
    this.onDebugHtml,
  }) {
    _http
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 5)
      ..userAgent = _userAgent
      ..connectionFactory = _connectionFactory;
  }

  static const _host = 'www.flowvpn.com';
  static const _userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/126.0.0.0 Mobile Safari/537.36';
  static const _clientPage = 'https://www.flowvpn.com/client/';

  final String preferredIp;
  final void Function(String label, String html)? onDebugHtml;
  final HttpClient _http = HttpClient();
  final Map<String, String> _cookies = <String, String>{};
  String? _pinnedIp;
  bool _resolved = false;

  Uri get _endpoint => Uri.https(
        _host,
        '/vpn/client/index.php',
        <String, String>{'url': _clientPage},
      );

  static final RegExp _promptPattern =
      RegExp(r'Select the picture of the:\s*<b>(.*?)</b>', dotAll: true);
  static final RegExp _optionPattern = RegExp(
    r'name="cax"\s+value="([^"]+)"[\s\S]*?<img[^>]*src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _passwordPattern =
      RegExp(r'''id=['"]pwdtext['"][^>]*?value=['"]([^'"]*)['"]''', dotAll: true);
  static final RegExp _socialPattern =
      RegExp(r"<img[^>]*alt='social'[^>]*src='([^']+)'", dotAll: true);
  static final RegExp _tagPattern = RegExp(r'<[^>]+>');

  static final RegExp _wgHrefPattern = RegExp(
    r'''(?:href\s*=\s*['"])?([^'"\s<>]*downloadWireguard\.php\?[^'"\s<>]+)''',
    caseSensitive: false,
  );

  /// Extracts the first `downloadWireguard.php?...` link path+query from portal HTML.
  static String? extractWireGuardDownloadPath(String html) {
    final match = _wgHrefPattern.firstMatch(html);
    if (match == null) return null;
    final raw = match.group(1)?.replaceAll('&amp;', '&').trim() ?? '';
    if (raw.isEmpty) return null;
    return raw;
  }

  /// Parses the account-wide WireGuard credentials embedded in the logged-in
  /// client area HTML (and optional fetched `.conf` sample).
  static WireGuardAccountConfig? parseWireGuardFromPortalHtml(
    String html, {
    String? sampleConf,
  }) {
    String? privateKey;
    String? rawAddress;
    String peerPublicKey = WireGuardAccountConfig.defaultPeerPublicKey;
    String dns = WireGuardAccountConfig.defaultDns;
    int endpointPort = WireGuardAccountConfig.defaultEndpointPort;
    int persistentKeepalive = WireGuardAccountConfig.defaultPersistentKeepalive;

    if (sampleConf != null && sampleConf.trim().isNotEmpty) {
      final parsed = ConfigParsers.parseWireGuard(sampleConf);
      final cfg = parsed.value;
      if (cfg != null) {
        if (cfg.privateKey.trim().isNotEmpty) {
          privateKey = cfg.privateKey.trim();
        }
        if (cfg.addresses.isNotEmpty) {
          rawAddress = cfg.addresses.first.trim();
        }
        if (cfg.dns.isNotEmpty) {
          dns = cfg.dns.first.trim();
        }
        if (cfg.peers.isNotEmpty) {
          final peer = cfg.peers.first;
          if (peer.publicKey.trim().isNotEmpty) {
            peerPublicKey = peer.publicKey.trim();
          }
          if (peer.endpointPort > 0) {
            endpointPort = peer.endpointPort;
          }
          if (peer.persistentKeepalive != null &&
              peer.persistentKeepalive! > 0) {
            persistentKeepalive = peer.persistentKeepalive!;
          }
        }
      }
    }

    final href = extractWireGuardDownloadPath(html);
    if (href != null) {
      try {
        final uri = Uri.parse(href);
        final rawPriv = uri.queryParameters['priv']?.trim();
        if ((privateKey == null || privateKey.isEmpty) &&
            rawPriv != null &&
            rawPriv.isNotEmpty) {
          // Some PHP URLs leave '+' unencoded in query params, which decodeQueryComponent maps to space.
          privateKey = rawPriv.contains(' ')
              ? rawPriv.replaceAll(' ', '+')
              : rawPriv;
        }
        final rawIp = uri.queryParameters['ip']?.trim();
        if ((rawAddress == null || rawAddress.isEmpty) &&
            rawIp != null &&
            rawIp.isNotEmpty) {
          rawAddress = rawIp;
        }
      } catch (_) {}
    }

    if (privateKey == null ||
        privateKey.isEmpty ||
        rawAddress == null ||
        rawAddress.isEmpty) {
      return null;
    }

    return WireGuardAccountConfig(
      privateKey: privateKey,
      address: WireGuardAccountConfig.normalizeAddress(rawAddress),
      peerPublicKey: peerPublicKey,
      dns: dns.isEmpty ? WireGuardAccountConfig.defaultDns : dns,
      endpointPort: endpointPort,
      persistentKeepalive: persistentKeepalive,
    );
  }

  /// Loads the current captcha challenge.
  Future<PortalCaptchaChallenge> loadChallenge() async {
    final html = await _request(_endpoint, method: 'GET');
    final challenge = await _parseChallenge(html);
    if (challenge == null) {
      throw const FlowPortalException('网页登录页加载失败，请稍后重试');
    }
    return challenge;
  }

  /// Submits the selected captcha image. Returns the VPN password on success,
  /// or a fresh challenge when the answer was rejected.
  Future<PortalLoginOutcome> unlock({
    required String email,
    required String password,
    required PortalCaptchaChallenge challenge,
    required int choice,
  }) async {
    if (choice < 0 || choice >= challenge.options.length) {
      throw const FlowPortalException('请选择验证码图片');
    }
    final body = <String, String>{
      'username': email,
      'password': password,
      'ca': challenge.options[choice].token,
    };
    final html = await _request(_endpoint, method: 'POST', form: body);
    onDebugHtml?.call('login', html);
    final vpnPassword = _passwordPattern.firstMatch(html)?.group(1);
    if (vpnPassword != null && vpnPassword.isNotEmpty) {
      String? sampleConf;
      final wgHref = extractWireGuardDownloadPath(html);
      if (wgHref != null) {
        try {
          final parsed = Uri.parse(wgHref);
          final wgPath = parsed.path.startsWith('/')
              ? parsed.path
              : '/vpn/client/${parsed.path}';
          final wgUri = Uri.https(_host, wgPath, parsed.queryParameters);
          sampleConf = await _request(wgUri, method: 'GET');
        } catch (_) {
          // Best-effort: fall back to HTML query params + known FlowVPN WireGuard defaults.
        }
      }
      final wgAccount = parseWireGuardFromPortalHtml(
        html,
        sampleConf: sampleConf,
      );
      return PortalLoginSuccess(vpnPassword, wireGuard: wgAccount);
    }
    final retry = await _parseChallenge(html);
    if (retry != null) {
      return PortalLoginCaptcha(retry, message: _errorText(html));
    }
    final text = _plainText(html);
    throw FlowPortalException(
      text.isEmpty ? '验证失败，请重试' : _short(text),
    );
  }

  void close() => _http.close(force: true);

  Future<PortalCaptchaChallenge?> _parseChallenge(String html) async {
    final prompt = _promptPattern.firstMatch(html)?.group(1)?.trim();
    if (prompt == null || prompt.isEmpty) return null;
    // The page also fires a small "social" beacon. The website session marks
    // the captcha as rendered only after that call, so replay it here.
    final social = _socialPattern.firstMatch(html)?.group(1);
    if (social != null) {
      final uri = Uri.parse(social).isAbsolute
          ? Uri.parse(social)
          : Uri.parse('https://$_host$social');
      try {
        await _requestBytes(uri);
      } catch (_) {}
    }
    final options = <PortalCaptchaOption>[];
    for (final match in _optionPattern.allMatches(html)) {
      final token = match.group(1)!;
      final src = match.group(2)!;
      final uri = Uri.parse(src).isAbsolute
          ? Uri.parse(src)
          : Uri.parse('https://$_host$src');
      try {
        final bytes = await _requestBytes(uri);
        options.add(PortalCaptchaOption(
          token: token,
          imageUrl: uri.toString(),
          bytes: bytes,
        ));
      } catch (_) {
        options.add(PortalCaptchaOption(
          token: token,
          imageUrl: uri.toString(),
          bytes: Uint8List(0),
        ));
      }
    }
    if (options.length < 2) return null;
    return PortalCaptchaChallenge(prompt: prompt, options: options);
  }

  Future<String> _request(
    Uri uri, {
    required String method,
    Map<String, String>? form,
  }) async {
    try {
      return await _send(uri, method: method, form: form);
    } on SocketException {
      // A stale/poisoned DNS answer can surface as a connect failure; retry on
      // the pinned address once before giving up.
      _pinnedIp = preferredIp;
      return _send(uri, method: method, form: form);
    }
  }

  Future<String> _send(
    Uri uri, {
    required String method,
    Map<String, String>? form,
  }) async {
    final HttpClientRequest request;
    if (method == 'POST') {
      request = await _http.postUrl(uri);
      request.headers.contentType =
          ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
    } else {
      request = await _http.getUrl(uri);
    }
    request.headers
      ..set(HttpHeaders.acceptHeader, 'text/html,application/json,*/*')
      ..set(HttpHeaders.acceptLanguageHeader, 'en-US,en;q=0.9')
      ..set('Referer', _clientPage)
      ..set('Origin', 'https://$_host')
      ..set('X-Requested-With', 'XMLHttpRequest');
    final cookie = _cookieHeader();
    if (cookie != null) request.headers.set(HttpHeaders.cookieHeader, cookie);
    if (method == 'POST') {
      final encoded = form ?? const <String, String>{};
      final body = encoded.entries
          .map((e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
          .join('&');
      request.add(utf8.encode(body));
    }
    final response =
        await request.close().timeout(const Duration(seconds: 30));
    _storeCookies(response);
    final bytes = await response
        .fold<List<int>>(<int>[], (out, chunk) => out..addAll(chunk))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode >= 400) {
      throw FlowPortalException('网页请求失败（HTTP ${response.statusCode}）');
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  Future<Uint8List> _requestBytes(Uri uri) async {
    final request = await _http.getUrl(uri);
    final cookie = _cookieHeader();
    if (cookie != null) request.headers.set(HttpHeaders.cookieHeader, cookie);
    request.headers.set('Referer', _clientPage);
    final response =
        await request.close().timeout(const Duration(seconds: 30));
    _storeCookies(response);
    final bytes = await response
        .fold<List<int>>(<int>[], (out, chunk) => out..addAll(chunk))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode >= 400) {
      throw FlowPortalException('验证码图片加载失败（HTTP ${response.statusCode}）');
    }
    return Uint8List.fromList(bytes);
  }

  void _storeCookies(HttpClientResponse response) {
    // Some FlowVPN cookie names contain `/`, which `response.cookies` refuses
    // to parse. Read the raw headers and keep the name/value pairs verbatim.
    for (final header
        in response.headers[HttpHeaders.setCookieHeader] ?? const <String>[]) {
      final first = header.split(';').first;
      final index = first.indexOf('=');
      if (index <= 0) continue;
      final name = first.substring(0, index).trim();
      final value = first.substring(index + 1).trim();
      if (name.isEmpty) continue;
      _cookies[name] = value;
    }
  }

  String? _cookieHeader() {
    if (_cookies.isEmpty) return null;
    return _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  Future<ConnectionTask<Socket>> _connectionFactory(
    Uri uri,
    String? proxyHost,
    int? proxyPort,
  ) async {
    final socket = await _connect(uri);
    return ConnectionTask.fromSocket(Future<Socket>.value(socket), () {});
  }

  Future<Socket> _connect(Uri uri) async {
    final port = uri.port == 0 ? (uri.scheme == 'https' ? 443 : 80) : uri.port;
    final pin = await _pinFor(uri.host);
    Socket socket = await Socket.connect(
      pin ?? uri.host,
      port,
      timeout: const Duration(seconds: 15),
    );
    if (uri.scheme == 'https') {
      socket = await SecureSocket.secure(
        socket,
        host: uri.host,
      );
    }
    return socket;
  }

  Future<String?> _pinFor(String host) async {
    if (host != _host) return null;
    if (_pinnedIp != null) return _pinnedIp;
    if (_resolved) return _pinnedIp;
    _resolved = true;
    try {
      final addresses = await InternetAddress.lookup(host)
          .timeout(const Duration(seconds: 5));
      final bad = addresses.any((a) => _looksPoisoned(a.address));
      if (addresses.isEmpty || bad) _pinnedIp = preferredIp;
    } catch (_) {
      _pinnedIp = preferredIp;
    }
    return _pinnedIp;
  }

  static bool _looksPoisoned(String address) {
    const prefixes = <String>[
      '31.13.',
      '69.171.',
      '66.220.',
      '157.240.',
      '179.60.',
      '185.60.',
      '102.132.',
      '2a03:2880:',
      '2606:4700:',
    ];
    return prefixes.any(address.toLowerCase().startsWith);
  }

  static String? _errorText(String html) {
    final lower = html.toLowerCase();
    for (final needle in const <String>[
      'invalid captcha',
      'incorrect captcha',
      'wrong captcha',
      'login failed',
      'invalid password',
      'incorrect password',
    ]) {
      final index = lower.indexOf(needle);
      if (index >= 0) {
        return _short(_plainText(html.substring(index, (index + 120).clamp(0, html.length))));
      }
    }
    return null;
  }

  static String _plainText(String html) => html
      .replaceAll(_tagPattern, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String _short(String text) =>
      text.length <= 90 ? text : '${text.substring(0, 90)}…';
}

class PortalCaptchaOption {
  const PortalCaptchaOption({
    required this.token,
    required this.imageUrl,
    required this.bytes,
  });

  final String token;
  final String imageUrl;
  final Uint8List bytes;
}

class PortalCaptchaChallenge {
  const PortalCaptchaChallenge({
    required this.prompt,
    required this.options,
  });

  /// English animal name as shown by the website (for example `owl`).
  final String prompt;
  final List<PortalCaptchaOption> options;
}

class WireGuardAccountConfig {
  const WireGuardAccountConfig({
    required this.privateKey,
    required this.address,
    this.peerPublicKey = defaultPeerPublicKey,
    this.dns = defaultDns,
    this.endpointPort = defaultEndpointPort,
    this.persistentKeepalive = defaultPersistentKeepalive,
  });

  static const String defaultPeerPublicKey =
      'At2LZAQx6+Cj2iNWp9QefLL9U/1WHEWqsnbtFw2HBhU=';
  static const String defaultDns = '1.1.1.1';
  static const int defaultEndpointPort = 443;
  static const int defaultPersistentKeepalive = 5;

  final String privateKey;
  final String address;
  final String peerPublicKey;
  final String dns;
  final int endpointPort;
  final int persistentKeepalive;

  static String normalizeAddress(String raw) {
    final trimmed = raw.trim();
    final slash = trimmed.indexOf('/');
    return slash > 0 ? trimmed.substring(0, slash).trim() : trimmed;
  }

  String get addressCidr {
    final trimmed = address.trim();
    return trimmed.contains('/') ? trimmed : '$trimmed/32';
  }

  WireGuardConfig toNodeConfig(String host) {
    return WireGuardConfig(
      privateKey: privateKey,
      addresses: <String>[addressCidr],
      dns: dns.trim().isEmpty ? const <String>[] : <String>[dns.trim()],
      peers: <WireGuardPeer>[
        WireGuardPeer(
          publicKey: peerPublicKey,
          endpointHost: host.trim(),
          endpointPort: endpointPort,
          allowedIPs: const <String>['0.0.0.0/0'],
          persistentKeepalive: persistentKeepalive,
        ),
      ],
    );
  }
}

sealed class PortalLoginOutcome {
  const PortalLoginOutcome();
}

class PortalLoginSuccess extends PortalLoginOutcome {
  const PortalLoginSuccess(this.vpnPassword, {this.wireGuard});

  final String vpnPassword;
  final WireGuardAccountConfig? wireGuard;
}

class PortalLoginCaptcha extends PortalLoginOutcome {
  const PortalLoginCaptcha(this.challenge, {this.message});

  final PortalCaptchaChallenge challenge;
  final String? message;
}

class FlowPortalException implements Exception {
  const FlowPortalException(this.message);

  final String message;

  @override
  String toString() => message;
}
