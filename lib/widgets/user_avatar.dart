import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/theme/design.dart';
import 'app_card.dart';
import 'app_icons.dart';

/// Circular user avatar that displays a locally stored photo when present
/// and falls back to an initial-letter gradient badge otherwise.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.email,
    this.avatarPath,
    this.size = 42,
    this.onTap,
    this.tooltip,
    this.showEditBadge = false,
  });

  final String email;
  final String? avatarPath;
  final double size;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool showEditBadge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = email.trim().isEmpty
        ? '?'
        : email.trim().characters.first.toUpperCase();

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: appSurfaceColor(context),
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
      ),
    );

    final path = avatarPath;
    final hasFile = path != null && path.isNotEmpty && File(path).existsSync();
    final cacheDim = (size * 3).round();

    Widget circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: appStrongBorder(context),
          width: 1.0,
        ),
      ),
      child: ClipOval(
        child: hasFile
            ? Image.file(
                File(path),
                width: size,
                height: size,
                fit: BoxFit.cover,
                cacheWidth: cacheDim,
                cacheHeight: cacheDim,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );

    if (showEditBadge) {
      circle = Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary,
                border: Border.all(color: appCardColor(context), width: 1.5),
              ),
              child: Center(
                child: AppIcon(
                  AppIconName.edit,
                  size: 10,
                  color: scheme.onPrimary,
                  muted: true,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (onTap == null) return circle;

    final interactive = Semantics(
      button: true,
      label: tooltip ?? '头像',
      child: PressableScale(
        pressedScale: 0.92,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: circle,
        ),
      ),
    );

    if (tooltip == null) return interactive;
    return Tooltip(message: tooltip!, child: interactive);
  }
}
