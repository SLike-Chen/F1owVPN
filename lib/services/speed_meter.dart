/// Converts cumulative byte counters into per-second rates, using actual elapsed
/// time between samples. Used to drive the dashboard speed indicator honestly.
class SpeedMeter {
  int _lastUp = 0;
  int _lastDown = 0;
  DateTime? _lastTime;

  ({int upBps, int downBps}) sample(int up, int down, DateTime now) {
    if (_lastTime == null) {
      _lastTime = now;
      _lastUp = up;
      _lastDown = down;
      return (upBps: 0, downBps: 0);
    }
    final dtMs = now.difference(_lastTime!).inMilliseconds;
    if (dtMs <= 0) return (upBps: 0, downBps: 0);
    final dt = dtMs / 1000.0;
    final upBps = ((up - _lastUp) / dt).round().clamp(0, 0x7fffffff);
    final downBps = ((down - _lastDown) / dt).round().clamp(0, 0x7fffffff);
    _lastUp = up;
    _lastDown = down;
    _lastTime = now;
    return (upBps: upBps, downBps: downBps);
  }

  void reset() {
    _lastUp = 0;
    _lastDown = 0;
    _lastTime = null;
  }
}
