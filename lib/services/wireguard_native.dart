import 'dart:io';

import 'package:flutter/services.dart';

/// Dart-side bridge to the official WireGuard Android `GoBackend`,
/// exposed over a MethodChannel implemented in Kotlin (`MainActivity`).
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

  Future<bool> isPrepared() async {
    if (!_isAndroid) return false;
    try {
      final v = await channel.invokeMethod<bool>('isPrepared');
      return v ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> prepare() async {
    if (!_isAndroid) return false;
    try {
      final v = await channel.invokeMethod<bool>('prepare');
      return v ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns 'ok' | 'denied' | 'unimplemented' | 'unsupported' | 'error: ...'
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

  Future<({int rxBytes, int txBytes})?> stats() async {
    if (!_isAndroid) return null;
    try {
      final raw = await channel.invokeMapMethod<String, dynamic>('stats');
      if (raw == null) return null;
      final rx = raw['rxBytes'];
      final tx = raw['txBytes'];
      return (
        rxBytes: rx is int ? rx : int.tryParse('$rx') ?? 0,
        txBytes: tx is int ? tx : int.tryParse('$tx') ?? 0,
      );
    } catch (_) {
      return null;
    }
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
