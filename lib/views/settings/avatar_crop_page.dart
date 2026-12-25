import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/design.dart';

import '../../providers/app_providers.dart';
import '../../widgets/app_icons.dart';

/// Normalized `[0..1]` rectangle within the oriented image bounds.
class NormalizedCropRect {
  const NormalizedCropRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;
}

/// Computes the base cover-fit child size so an image of [imageSize] always
/// fills the square [viewportSize] without margins.
Size computeCropChildSize({
  required Size imageSize,
  required double viewportSize,
}) {
  if (imageSize.width <= 0 || imageSize.height <= 0 || viewportSize <= 0) {
    return Size.square(viewportSize > 0 ? viewportSize : 1);
  }
  final coverScale = math.max(
    viewportSize / imageSize.width,
    viewportSize / imageSize.height,
  );
  return Size(
    math.max(viewportSize, imageSize.width * coverScale),
    math.max(viewportSize, imageSize.height * coverScale),
  );
}

/// Computes the initial centered transform matrix for [InteractiveViewer].
Matrix4 computeCenteredCropTransform({
  required Size imageSize,
  required double viewportSize,
}) {
  final childSize = computeCropChildSize(
    imageSize: imageSize,
    viewportSize: viewportSize,
  );
  final dx = (viewportSize - childSize.width) / 2.0;
  final dy = (viewportSize - childSize.height) / 2.0;
  return Matrix4.translationValues(dx, dy, 0.0);
}

/// Converts the visible square `[0, viewportSize]` crop window after applying
/// [transform] back into normalized `[0..1]` image coordinates relative to
/// the oriented [imageSize].
NormalizedCropRect computeNormalizedCropRect({
  required Size imageSize,
  required double viewportSize,
  required Matrix4 transform,
}) {
  final childSize = computeCropChildSize(
    imageSize: imageSize,
    viewportSize: viewportSize,
  );
  final s = transform.storage;
  final sx = s[0].abs() > 1e-6 ? s[0] : 1.0;
  final sy = s[5].abs() > 1e-6 ? s[5] : 1.0;
  final tx = s[12];
  final ty = s[13];

  final childLeft = -tx / sx;
  final childTop = -ty / sy;
  final childRight = (viewportSize - tx) / sx;
  final childBottom = (viewportSize - ty) / sy;

  var normLeft = (childLeft / childSize.width).clamp(0.0, 1.0);
  var normTop = (childTop / childSize.height).clamp(0.0, 1.0);
  var normRight = (childRight / childSize.width).clamp(0.0, 1.0);
  var normBottom = (childBottom / childSize.height).clamp(0.0, 1.0);

  if (normRight <= normLeft) {
    normLeft = 0.0;
    normRight = 1.0;
  }
  if (normBottom <= normTop) {
    normTop = 0.0;
    normBottom = 1.0;
  }

  return NormalizedCropRect(
    left: normLeft,
    top: normTop,
    right: normRight,
    bottom: normBottom,
  );
}

/// Full-screen interactive 1:1 avatar cropper supporting drag, pinch zoom, and
/// 90° rotation with a circular avatar guide overlay.
class AvatarCropPage extends ConsumerStatefulWidget {
  const AvatarCropPage({super.key, required this.source});

  final AvatarSource source;

  @override
  ConsumerState<AvatarCropPage> createState() => _AvatarCropPageState();
}

class _AvatarCropPageState extends ConsumerState<AvatarCropPage> {
  final TransformationController _controller = TransformationController();
  int _quarterTurns = 0;
  bool _saving = false;
  double? _lastViewportSize;
  int? _lastResetTurns;

  Size get _orientedSize {
    final w = widget.source.width.toDouble();
    final h = widget.source.height.toDouble();
    return _quarterTurns.isOdd ? Size(h, w) : Size(w, h);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _ensureCenteredTransform(double viewportSize) {
    if (_lastViewportSize == viewportSize && _lastResetTurns == _quarterTurns) {
      return;
    }
    _lastViewportSize = viewportSize;
    _lastResetTurns = _quarterTurns;
    _controller.value = computeCenteredCropTransform(
      imageSize: _orientedSize,
      viewportSize: viewportSize,
    );
  }

  void _rotate90() {
    if (_saving) return;
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
      _lastResetTurns = null;
    });
  }

  void _resetTransform() {
    if (_saving) return;
    final vp = _lastViewportSize ?? 280.0;
    setState(() {
      _controller.value = computeCenteredCropTransform(
        imageSize: _orientedSize,
        viewportSize: vp,
      );
    });
  }

  Future<void> _confirmCrop([double? viewportSize]) async {
    if (_saving) return;
    final effectiveViewport = viewportSize ?? _lastViewportSize ?? 280.0;
    final transform = _lastViewportSize != null
        ? _controller.value
        : computeCenteredCropTransform(
            imageSize: _orientedSize,
            viewportSize: effectiveViewport,
          );
    setState(() => _saving = true);
    final crop = computeNormalizedCropRect(
      imageSize: _orientedSize,
      viewportSize: effectiveViewport,
      transform: transform,
    );
    final res = await ref
        .read(avatarPathProvider.notifier)
        .cropAndSave(
          sourcePath: widget.source.path,
          crop: crop,
          quarterTurns: _quarterTurns,
        );
    if (!mounted) return;
    Navigator.of(context).pop(res);
  }

  Future<void> _cancel() async {
    if (_saving) return;
    Navigator.of(context).pop(const AvatarPickResult.cancelled());
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: AppColors.pageDark,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: '取消',
                          onPressed: _saving ? null : _cancel,
                          icon: const AppIcon(
                            AppIconName.close,
                            size: 22,
                            color: Colors.white,
                            muted: true,
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            '裁剪头像 (1:1)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '双指缩放或拖动以自由调整 · 虚线圆为头像显示区域',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final side =
                        math.min(constraints.maxWidth, constraints.maxHeight) -
                        36;
                    final viewportSize = math.max(160.0, side);
                    _ensureCenteredTransform(viewportSize);

                    final oriented = _orientedSize;
                    final childSize = computeCropChildSize(
                      imageSize: oriented,
                      viewportSize: viewportSize,
                    );
                    final rawW = _quarterTurns.isOdd
                        ? childSize.height
                        : childSize.width;
                    final rawH = _quarterTurns.isOdd
                        ? childSize.width
                        : childSize.height;

                    return ClipRect(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.square(
                            dimension: viewportSize,
                            child: InteractiveViewer(
                              transformationController: _controller,
                              constrained: false,
                              clipBehavior: Clip.none,
                              minScale: 1.0,
                              maxScale: 5.0,
                              boundaryMargin: EdgeInsets.zero,
                              child: SizedBox(
                                width: childSize.width,
                                height: childSize.height,
                                child: RotatedBox(
                                  quarterTurns: _quarterTurns,
                                  child: SizedBox(
                                    width: rawW,
                                    height: rawH,
                                    child: Image.file(
                                      File(widget.source.path),
                                      fit: BoxFit.fill,
                                      filterQuality: FilterQuality.medium,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _CropOverlayPainter(
                                  viewportSize: viewportSize,
                                ),
                              ),
                            ),
                          ),
                          if (_saving)
                            Positioned.fill(
                              child: ColoredBox(
                                color: Colors.black.withValues(alpha: 0.45),
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.8,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                decoration: BoxDecoration(
                  color: AppColors.cardDark,
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: _saving ? null : _cancel,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white.withValues(alpha: 0.85),
                      ),
                      child: const Text('取消'),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _saving ? null : _rotate90,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white.withValues(alpha: 0.9),
                      ),
                      icon: const AppIcon(
                        AppIconName.refresh,
                        size: 18,
                        color: Colors.white,
                        muted: true,
                      ),
                      label: const Text('旋转'),
                    ),
                    const SizedBox(width: 4),
                    TextButton(
                      onPressed: _saving ? null : _resetTransform,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white.withValues(alpha: 0.78),
                      ),
                      child: const Text('重置'),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _saving
                          ? null
                          : () => _confirmCrop(_lastViewportSize),
                      icon: const AppIcon(
                        AppIconName.check,
                        size: 18,
                        color: Colors.white,
                        muted: true,
                      ),
                      label: const Text('完成'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter({required this.viewportSize});

  final double viewportSize;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final cropRect = Rect.fromCenter(
      center: center,
      width: viewportSize,
      height: viewportSize,
    );

    final scrimPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRect(cropRect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      scrimPath,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );

    // Subtle 3x3 rule-of-thirds grid inside the 1:1 frame.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final dx = cropRect.left + cropRect.width * i / 3;
      final dy = cropRect.top + cropRect.height * i / 3;
      canvas.drawLine(
        Offset(dx, cropRect.top),
        Offset(dx, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, dy),
        Offset(cropRect.right, dy),
        gridPaint,
      );
    }

    // Crisp 1:1 square outline.
    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Subtle circular avatar guide inside the 1:1 square.
    canvas.drawCircle(
      center,
      viewportSize / 2,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.viewportSize != viewportSize;
}
