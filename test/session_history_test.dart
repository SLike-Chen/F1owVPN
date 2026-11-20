import 'package:f1ow/providers/session_history_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('connection activity survives a JSON round-trip', () {
    final started = DateTime(2026, 11, 20, 13, 5);
    final ended = started.add(const Duration(minutes: 12, seconds: 8));
    final record = ConnectionActivity(
      startedAt: started,
      endedAt: ended,
      nodeName: '日本 91',
      protocol: 'TLS HTTPS',
      duration: const Duration(minutes: 12, seconds: 8),
      uploadBytes: 2 * 1024 * 1024,
      downloadBytes: 41 * 1024 * 1024,
    );

    final restored = ConnectionActivity.fromJson(record.toJson());

    expect(restored, isNotNull);
    expect(restored!.nodeName, '日本 91');
    expect(restored.protocol, 'TLS HTTPS');
    expect(restored.duration, const Duration(minutes: 12, seconds: 8));
    expect(restored.uploadBytes, 2 * 1024 * 1024);
    expect(restored.downloadBytes, 41 * 1024 * 1024);
    expect(restored.active, isFalse);
  });

  test('connection duration is labelled in Chinese units', () {
    expect(formatActivityDuration(const Duration(milliseconds: 400)), '不足 1 秒');
    expect(formatActivityDuration(const Duration(seconds: 42)), '42 秒');
    expect(
      formatActivityDuration(const Duration(minutes: 12, seconds: 8)),
      '12 分 08 秒',
    );
    expect(
      formatActivityDuration(const Duration(hours: 1, minutes: 3)),
      '1 小时 03 分',
    );
  });

  test('activity traffic switches units at realistic boundaries', () {
    expect(formatActivityBytes(800), '800 B');
    expect(formatActivityBytes(1536), '1.5 KB');
    expect(formatActivityBytes(3 * 1024 * 1024), '3.0 MB');
    expect(formatActivityBytes(128 * 1024 * 1024), '128 MB');
  });
}
