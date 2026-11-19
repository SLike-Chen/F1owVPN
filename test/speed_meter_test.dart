import 'package:flutter_test/flutter_test.dart';
import 'package:flowvpn/services/speed_meter.dart';

void main() {
  test('SpeedMeter computes real per-second deltas', () {
    final m = SpeedMeter();
    final t0 = DateTime(2026, 1, 1, 0, 0, 0);

    var r = m.sample(0, 0, t0);
    expect(r.upBps, 0);
    expect(r.downBps, 0);

    r = m.sample(1000, 2000, t0.add(const Duration(seconds: 1)));
    expect(r.upBps, 1000);
    expect(r.downBps, 2000);

    r = m.sample(3000, 6000, t0.add(const Duration(seconds: 2)));
    expect(r.upBps, 2000);
    expect(r.downBps, 4000);

    // no time progression -> no bogus rate
    r = m.sample(9000, 9000, t0.add(const Duration(seconds: 2)));
    expect(r.upBps, 0);
    expect(r.downBps, 0);
  });
}
