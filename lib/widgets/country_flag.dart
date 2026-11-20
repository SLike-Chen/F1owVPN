import 'package:material_ui/material_ui.dart';

/// Renders an ISO-3166 alpha-2 country code as a flag emoji. The server returns
/// localized country names (e.g. 阿尔巴尼亚), so the host-derived code is the
/// only stable key for the flag.
class CountryFlag extends StatelessWidget {
  const CountryFlag({
    super.key,
    required this.code,
    this.size = 42,
    this.radius = 13,
  });

  final String code;
  final double size;
  final double radius;

  static const _codeAliases = <String, String>{'UK': 'GB', 'EL': 'GR'};

  static String emojiFor(String code) {
    var normalized = code.trim().toUpperCase();
    normalized = _codeAliases[normalized] ?? normalized;
    if (normalized.startsWith('UK') && normalized.length <= 3) {
      normalized = 'GB';
    }
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(normalized)) return '';
    return String.fromCharCodes(
      normalized.codeUnits.map((unit) => 0x1F1E6 + (unit - 0x41)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final normalized = code.trim().toUpperCase();
    final emoji = emojiFor(normalized);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
      ),
      alignment: Alignment.center,
      child: Text(
        emoji.isNotEmpty
            ? emoji
            : (normalized.length > 3 ? normalized.substring(0, 3) : normalized),
        style: TextStyle(
          fontSize: emoji.isNotEmpty ? size * 0.52 : size * 0.24,
          fontWeight: FontWeight.w800,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
