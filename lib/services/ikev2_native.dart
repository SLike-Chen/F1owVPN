import 'dart:io';

import 'package:flutter/services.dart';

/// Dart-side bridge to the Android system IKEv2 profile (API 30+) or a bundled
/// strongSwan backend. Kotlin `MainActivity` implements the channel; in this
/// build it answers honestly (`isSupported=false`) so the UI stays 未验证.
class Ikev2Native {
  Ikev2Native({bool? isAndroid}) : _isAndroid = isAndroid ?? Platform.isAndroid;

  static const MethodChannel channel = MethodChannel('com.f1pw.slike.app/ikev2');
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
  Future<String> start(Map<String, dynamic> profile) async {
    if (!_isAndroid) return 'unsupported';
    try {
      return await channel.invokeMethod<String>('start', profile) ?? 'ok';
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
