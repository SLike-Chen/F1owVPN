import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:f1ow/providers/app_providers.dart';
import 'package:f1ow/views/settings/avatar_crop_page.dart';

void main() {
  testWidgets('AvatarCropPage enables confirm button immediately by default', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AvatarCropPage(
            source: AvatarSource(path: 'dummy.jpg', width: 800, height: 600),
          ),
        ),
      ),
    );
    await tester.pump();
    final confirmButton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('完成'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(confirmButton.onPressed, isNotNull);
  });

  group('computeNormalizedCropRect', () {
    test('square image centered identity covers full [0, 1] box', () {
      const imageSize = Size(1000, 1000);
      const viewport = 300.0;
      final matrix = computeCenteredCropTransform(
        imageSize: imageSize,
        viewportSize: viewport,
      );
      final crop = computeNormalizedCropRect(
        imageSize: imageSize,
        viewportSize: viewport,
        transform: matrix,
      );
      expect(crop.left, closeTo(0.0, 1e-6));
      expect(crop.top, closeTo(0.0, 1e-6));
      expect(crop.right, closeTo(1.0, 1e-6));
      expect(crop.bottom, closeTo(1.0, 1e-6));
    });

    test('landscape image centers horizontally (0.25..0.75)', () {
      const imageSize = Size(2000, 1000);
      const viewport = 300.0;
      final matrix = computeCenteredCropTransform(
        imageSize: imageSize,
        viewportSize: viewport,
      );
      final crop = computeNormalizedCropRect(
        imageSize: imageSize,
        viewportSize: viewport,
        transform: matrix,
      );
      expect(crop.left, closeTo(0.25, 1e-6));
      expect(crop.right, closeTo(0.75, 1e-6));
      expect(crop.top, closeTo(0.0, 1e-6));
      expect(crop.bottom, closeTo(1.0, 1e-6));
    });

    test('portrait image centers vertically (0.25..0.75)', () {
      const imageSize = Size(1000, 2000);
      const viewport = 300.0;
      final matrix = computeCenteredCropTransform(
        imageSize: imageSize,
        viewportSize: viewport,
      );
      final crop = computeNormalizedCropRect(
        imageSize: imageSize,
        viewportSize: viewport,
        transform: matrix,
      );
      expect(crop.left, closeTo(0.0, 1e-6));
      expect(crop.right, closeTo(1.0, 1e-6));
      expect(crop.top, closeTo(0.25, 1e-6));
      expect(crop.bottom, closeTo(0.75, 1e-6));
    });

    test('zoomed and panned square maps inner sub-square accurately', () {
      const imageSize = Size(1000, 1000);
      const viewport = 300.0;
      final matrix = Matrix4.identity()
        ..translateByDouble(-150.0, -150.0, 0.0, 1.0)
        ..scaleByDouble(2.0, 2.0, 1.0, 1.0);
      final crop = computeNormalizedCropRect(
        imageSize: imageSize,
        viewportSize: viewport,
        transform: matrix,
      );
      expect(crop.left, closeTo(0.25, 1e-6));
      expect(crop.top, closeTo(0.25, 1e-6));
      expect(crop.right, closeTo(0.75, 1e-6));
      expect(crop.bottom, closeTo(0.75, 1e-6));
    });

    test('out-of-bounds transform clamps safely inside [0, 1]', () {
      const imageSize = Size(800, 800);
      const viewport = 300.0;
      final matrix = Matrix4.translationValues(40.0, 40.0, 0.0);
      final crop = computeNormalizedCropRect(
        imageSize: imageSize,
        viewportSize: viewport,
        transform: matrix,
      );
      expect(crop.left, inInclusiveRange(0.0, 1.0));
      expect(crop.top, inInclusiveRange(0.0, 1.0));
      expect(crop.right, inInclusiveRange(0.0, 1.0));
      expect(crop.bottom, inInclusiveRange(0.0, 1.0));
      expect(crop.right, greaterThan(crop.left));
      expect(crop.bottom, greaterThan(crop.top));
    });
  });
}
