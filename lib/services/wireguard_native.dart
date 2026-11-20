import 'dart:io';

import 'package:flutter/services.dart';

/// Dart-side bridge to a native WireGuard backend (GoBackend / VpnService),
/// exposed over a MethodChannel implemented in Kotlin (`MainActivity`).
///
/// The native kernel is NOT integrated in this build; the Kotlin handler answers
/// `isSupported=false` / `unimplemented` so the UI stays honest (未验证).
class WireGuardNative {
  WireGuardNative({bool? isAndroid})
    : _isAndroid = isAndroid ?? Platform.isAndroid;

  static const MethodChannel channel = MethodChannel(
    'com.f1ow.slike.app/wireguard',
  );
  final bool _isAndroid;

  Future<bool> isSupported() async {
    if (!_isAndroid) return false;
    try {
      final v = await channel.invokeMethod<bool>('isSupported');
      return v ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns 'ok' | 'unimplemented' | 'unsupported' | 'error: ...'
  Future<String> up({required String name, required String uapi}) async {
    if (!_isAndroid) return 'unsupported';
    try {
      final v = await channel.invokeMethod<String>('up', {
        'name': name,
        'config': uapi,
      });
      return v ?? 'ok';
    } catch (e) {
      return 'error: $e';
    }
  }

  Future<void> down() async {
    if (!_isAndroid) return;
    try {
      await channel.invokeMethod<void>('down');
    } catch (_) {}
  }

  Future<String> status() async {
    if (!_isAndroid) return 'unsupported';
    try {
      final v = await channel.invokeMethod<String>('status');
      return v ?? 'unknown';
    } catch (_) {
      return 'error';
    }
  }
}
