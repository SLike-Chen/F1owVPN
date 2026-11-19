import 'package:material_ui/material_ui.dart';

String formatBps(int bytesPerSec) {
  if (bytesPerSec <= 0) return '0 KB/s';
  final kb = bytesPerSec / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB/s';
  return '${(kb / 1024).toStringAsFixed(2)} MB/s';
}

String formatDuration(Duration d) {
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

class SpeedIndicator extends StatelessWidget {
  final int uploadBytesPerSec;
  final int downloadBytesPerSec;
  final Duration duration;
  const SpeedIndicator({
    super.key,
    required this.uploadBytesPerSec,
    required this.downloadBytesPerSec,
    required this.duration,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _metric(context, Icons.arrow_upward_rounded, '上传', formatBps(uploadBytesPerSec), scheme.tertiary),
        _divider(scheme),
        _metric(context, Icons.arrow_downward_rounded, '下载', formatBps(downloadBytesPerSec), scheme.primary),
        _divider(scheme),
        _metric(context, Icons.timer_outlined, '时长', formatDuration(duration), scheme.secondary),
      ],
    );
  }

  Widget _divider(ColorScheme scheme) =>
      Container(width: 1, height: 30, color: scheme.outlineVariant.withValues(alpha: 0.5));

  Widget _metric(BuildContext context, IconData icon, String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ]),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}
