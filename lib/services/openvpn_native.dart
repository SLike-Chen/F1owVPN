import 'dart:io';

import 'package:flutter/services.dart';

/// Dart-side bridge to a native OpenVPN kernel (ics-openvpn / OpenVPN3).
/// Kotlin `MainActivity` implements the channel; in this build it answers
/// honestly (`isSupported=false`), so the UI stays 未验证.
class OpenVpnNative {
  OpenVpnNative({bool? isAndroid})
    : _isAndroid = isAndroid ?? Platform.isAndroid;

  static const MethodChannel channel = MethodChannel(
    'com.f1ow.slike.app/openvpn',
  );
  final bool _isAndroid;

  Future<bool> isSupported() async {
    if (!_isAndroid) return false;
    try {
      return await channel.invokeMethod<bool>('isSupported') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns 'ok' | 'unimplemented' | 'unsupported' | 'error: ...'
  Future<String> start({required String name, required String config}) async {
    if (!_isAndroid) return 'unsupported';
    try {
      return await channel.invokeMethod<String>('start', {
            'name': name,
            'config': config,
          }) ??
          'ok';
    } catch (e) {
      return 'error: $e';
    }
  }

  Future<void> stop() async {
    if (!_isAndroid) return;
    try {
      await channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}
