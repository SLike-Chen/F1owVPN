import 'package:f1ow/widgets/speed_indicator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatBps keeps one decimal for every unit', () {
    expect(formatBps(0), '0.0 KB/s');
    expect(formatBps(-1), '0.0 KB/s');
    expect(formatBps(512), '0.5 KB/s');
    expect(formatBps(1536), '1.5 KB/s');
    expect(formatBps(1024 * 1024), '1.0 MB/s');
    expect(formatBps((1.5 * 1024 * 1024).round()), '1.5 MB/s');
  });
}
