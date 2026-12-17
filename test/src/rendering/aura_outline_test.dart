import 'package:aura_box/aura_box.dart';
import 'package:aura_box/src/rendering/aura_outline.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rect = Rect.fromLTWH(0, 0, 100, 60);

  group('auraBackground', () {
    test('is null for an unknown decoration', () {
      expect(auraBackground(null), isNull);
      expect(auraBackground(const FlutterLogoDecoration()), isNull);
    });

    test('is equal for equal decorations', () {
      for (final decoration in [
        BoxDecoration(border: Border.all()),
        const ShapeDecoration(shape: StadiumBorder()),
        const AuraDecoration(spots: [], shape: CircleBorder()),
      ]) {
        final background = auraBackground(decoration);

        expect(background, auraBackground(decoration));
        expect(background.hashCode, auraBackground(decoration).hashCode);
        expect(background, isNot(decoration));
      }
    });

    test('keeps a shape hidden in a copy', () {
      final shape = AuraHiddenShape(const CircleBorder(side: BorderSide()));

      expect(shape.copyWith(side: BorderSide.none), shape);
      expect(
        shape.scale(2),
        AuraHiddenShape(const CircleBorder(side: BorderSide(width: 2))),
      );
    });
  });

  group('auraInnerOutline', () {
    test('is null when the area is the whole rect', () {
      expect(auraInnerOutline(null, rect), isNull);
      expect(auraInnerOutline(const BoxDecoration(), rect), isNull);
      // Not a decoration with a known shape.
      expect(auraInnerOutline(const FlutterLogoDecoration(), rect), isNull);
    });

    test('is the inscribed circle for a circle', () {
      final path = auraInnerOutline(
        BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 10)),
        rect,
      )!;

      expect(path.getBounds(), const Rect.fromLTWH(20, 0, 60, 60));
    });

    test('keeps the border radius without a border', () {
      final path = auraInnerOutline(
        const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        rect,
      )!;

      // The corner of the curve is at 20 * (1 - sqrt(1 / 2)) = 5.86.
      expect(path.contains(const Offset(5.5, 5.5)), isFalse);
      expect(path.contains(const Offset(6.5, 6.5)), isTrue);
    });

    test('has the inner radius of the border', () {
      final path = auraInnerOutline(
        BoxDecoration(
          border: Border.all(width: 15),
          borderRadius: BorderRadius.circular(20),
        ),
        rect,
      )!;

      // An inner radius of 5: the corner of the curve is at 1.46.
      expect(path.contains(const Offset(1, 1)), isFalse);
      expect(path.contains(const Offset(2, 2)), isTrue);
    });

    test('has square corners when the border is wider than the radius', () {
      final path = auraInnerOutline(
        BoxDecoration(
          border: Border.all(width: 15),
          borderRadius: BorderRadius.circular(10),
        ),
        rect,
      )!;

      expect(path.contains(const Offset(0.1, 0.1)), isTrue);
    });

    test('deflates each corner by its own sides', () {
      Path outline(TextDirection textDirection) => auraInnerOutline(
        const BoxDecoration(
          border: BorderDirectional(start: BorderSide(width: 30)),
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
        rect,
        textDirection: textDirection,
      )!;

      final ltr = outline(TextDirection.ltr);
      expect(ltr.contains(const Offset(0.5, 0.5)), isTrue);
      expect(ltr.contains(const Offset(99.5, 0.5)), isFalse);
      final rtl = outline(TextDirection.rtl);
      expect(rtl.contains(const Offset(0.5, 0.5)), isFalse);
      expect(rtl.contains(const Offset(99.5, 0.5)), isTrue);
    });

    test('is the inner path of a shape', () {
      for (final shape in const [
        RoundedSuperellipseBorder(
          side: BorderSide(width: 10),
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
        StadiumBorder(side: BorderSide(width: 10)),
        BeveledRectangleBorder(
          side: BorderSide(width: 10),
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
      ]) {
        for (final decoration in [
          ShapeDecoration(shape: shape),
          AuraDecoration(spots: const [], shape: shape),
        ]) {
          final path = auraInnerOutline(decoration, rect)!;

          expect(path.getBounds(), rectMoreOrLessEquals(rect, epsilon: 0.01));
          expect(path.contains(const Offset(1, 1)), isFalse, reason: '$shape');
          expect(path.contains(rect.center), isTrue);
        }
      }
    });
  });
}
