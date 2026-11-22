import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Dart-side bridge to the bundled strongSwan engine (the same charon build
/// the official app ships as `libcharon.so` / `libstrongswan.so`).
///
/// The `ikev2` plugin owns the native services and exposes the channels below.
/// We talk to them directly because the profile needs `remote_id = flow.host`
/// and permissive certificate handling (ss.php returns `revocation: false`
/// and no CA), which the plugin's convenience API does not forward.
class Ikev2Native {
  Ikev2Native({bool? isAndroid}) : _isAndroid = isAndroid ?? Platform.isAndroid;

  static const MethodChannel channel = MethodChannel('flutter_vpn');
  static const EventChannel stateChannel = EventChannel('flutter_vpn_states');
  static const EventChannel trafficChannel = EventChannel('flutter_vpn_traffic');

  final bool _isAndroid;
  bool _initialized = false;

  /// strongSwan is compiled into the APK, so Android always has the engine.
  Future<bool> isSupported() async {
    if (!_isAndroid) return false;
    if (_initialized) return true;
    try {
      await channel.invokeMethod<int>('getCurrentState');
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Shows the system VPN permission dialog when it has not been granted yet.
  Future<bool> prepare() async {
    if (!_isAndroid) return false;
    try {
      return await channel.invokeMethod<bool>('prepare') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isPrepared() async {
    if (!_isAndroid) return false;
    try {
      return await channel.invokeMethod<bool>('prepared') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Starts IKEv2-EAP. Returns 'ok' | 'denied' | 'unsupported' | 'error: ...'.
  Future<String> start({
    required String server,
    required String username,
    required String password,
    String? remoteId,
    String? localId,
    String? name,
    bool suppressCertReqs = false,
    bool disableCrl = true,
    bool disableOcsp = true,
    bool strictRevocation = false,
    String? ikeProposal,
    String? espProposal,
    int? mtu,
    int? port,
    int? natKeepAlive,
  }) async {
    if (!_isAndroid) return 'unsupported';
    try {
      final args = <String, dynamic>{
        'Type': 'IKEv2',
        'Server': server,
        'Username': username,
        'Password': password,
        'Name': name ?? 'F1ow',
        'RemoteId': (remoteId == null || remoteId.isEmpty) ? server : remoteId,
        'SuppressCertReqs': suppressCertReqs,
        'DisableCrl': disableCrl,
        'DisableOcsp': disableOcsp,
        'StrictRevocation': strictRevocation,
      };
      if (localId != null && localId.isNotEmpty) {
        args['LocalId'] = localId;
      }
      if (ikeProposal != null && ikeProposal.isNotEmpty) {
        args['IkeProposal'] = ikeProposal;
      }
      if (espProposal != null && espProposal.isNotEmpty) {
        args['EspProposal'] = espProposal;
      }
      if (mtu != null) args['MTU'] = mtu;
      if (port != null) args['Port'] = port;
      if (natKeepAlive != null) args['NATKeepAlive'] = natKeepAlive;
      final ok = await channel.invokeMethod<bool>('connect', args);
      return (ok ?? false) ? 'ok' : 'denied';
    } catch (e) {
      return 'error: $e';
    }
  }

  /// 0=disabled 1=connecting 2=connected 3=disconnecting 4=error
  Stream<int> get states => stateChannel
      .receiveBroadcastStream()
      .where((event) => event is int)
      .map((event) => event as int);

  /// Raw traffic map: uploadSpeed/downloadSpeed/totalUpload/totalDownload/duration.
  Stream<Map<String, int>> get traffic => trafficChannel
      .receiveBroadcastStream()
      .where((event) => event is Map)
      .map((event) => (event as Map).map(
            (key, value) => MapEntry(
              '$key',
              value is int ? value : int.tryParse('$value') ?? 0,
            ),
          ));

  Future<int?> charonError() async {
    if (!_isAndroid) return null;
    try {
      return await channel.invokeMethod<int>('getCharonErrorState');
    } catch (_) {
      return null;
    }
  }

  Future<String> charonLog() async {
    if (!_isAndroid) return '';
    try {
      return (await channel.invokeMethod<String>('getCharonLog')) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> stop() async {
    if (!_isAndroid) return;
    try {
      await channel.invokeMethod<void>('disconnect');
    } catch (_) {}
  }
}
