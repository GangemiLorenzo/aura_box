import 'package:aura_box/aura_box.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _blue = Color(0xFF0000FF);
const _red = Color(0xFFFF0000);

void main() {
  group('AuraSpot', () {
    test('can be const and has sensible defaults', () {
      const spot = AuraSpot(color: _blue, radius: 100);

      expect(spot.relativeRadius, 0);
      expect(spot.alignment, Alignment.center);
      expect(spot.blurRadius, 0);
      expect(spot.relativeBlurRadius, 0);
      expect(spot.fadeStart, 0);
      expect(spot.fadeEnd, 1);
      expect(spot.aspectRatio, 1);
      expect(spot.rotation, 0);
      expect(spot.blend, AuraBlend.normal);
    });

    test('relative stores the sizes as fractions', () {
      const spot = AuraSpot.relative(
        color: _blue,
        radius: 0.5,
        blurRadius: 0.1,
        alignment: Alignment.topLeft,
        fadeStart: 0.2,
        fadeEnd: 0.8,
        aspectRatio: 2,
        rotation: 1,
        blend: AuraBlend.plus,
      );

      expect(spot.radius, 0);
      expect(spot.relativeRadius, 0.5);
      expect(spot.blurRadius, 0);
      expect(spot.relativeBlurRadius, 0.1);
      expect(spot.alignment, Alignment.topLeft);
      expect(spot.fadeStart, 0.2);
      expect(spot.fadeEnd, 0.8);
      expect(spot.aspectRatio, 2);
      expect(spot.rotation, 1);
      expect(spot.blend, AuraBlend.plus);
    });

    test('rejects values that cannot be painted', () {
      for (final bad in [-1.0, double.infinity, double.nan]) {
        expect(() => AuraSpot(color: _blue, radius: bad), throwsAssertionError);
        expect(
          () => AuraSpot(color: _blue, radius: 1, blurRadius: bad),
          throwsAssertionError,
        );
        expect(
          () => AuraSpot(color: _blue, radius: 1, aspectRatio: bad),
          throwsAssertionError,
        );
        expect(
          () => AuraSpot.relative(color: _blue, radius: bad),
          throwsAssertionError,
        );
        expect(
          () => AuraSpot.relative(color: _blue, radius: 1, blurRadius: bad),
          throwsAssertionError,
        );
      }
      expect(
        () => AuraSpot(color: _blue, radius: 1, aspectRatio: 0),
        throwsAssertionError,
      );
      expect(
        () => AuraSpot(color: _blue, radius: 1, rotation: double.infinity),
        throwsAssertionError,
      );
    });

    test('rejects a fade out of order or out of range', () {
      for (final (start, end) in [(0.8, 0.2), (-0.1, 1.0), (0.0, 1.5)]) {
        expect(
          () => AuraSpot(
            color: _blue,
            radius: 100,
            fadeStart: start,
            fadeEnd: end,
          ),
          throwsAssertionError,
        );
      }
    });

    test('copyWith replaces only the given fields', () {
      const spot = AuraSpot(color: _blue, radius: 100, blurRadius: 5);

      expect(spot.copyWith(), spot);
      final copy = spot.copyWith(
        color: _red,
        radius: 50,
        relativeRadius: 0.5,
        alignment: Alignment.topLeft,
        blurRadius: 1,
        relativeBlurRadius: 0.1,
        fadeStart: 0.1,
        fadeEnd: 0.9,
        aspectRatio: 2,
        rotation: 1,
        blend: AuraBlend.screen,
      );
      expect(copy.color, _red);
      expect(copy.radius, 50);
      expect(copy.relativeRadius, 0.5);
      expect(copy.alignment, Alignment.topLeft);
      expect(copy.blurRadius, 1);
      expect(copy.relativeBlurRadius, 0.1);
      expect(copy.fadeStart, 0.1);
      expect(copy.fadeEnd, 0.9);
      expect(copy.aspectRatio, 2);
      expect(copy.rotation, 1);
      expect(copy.blend, AuraBlend.screen);
    });

    test('scale multiplies the opacity', () {
      const spot = AuraSpot(color: Color(0x800000FF), radius: 100);

      final scaled = spot.scale(0.5);

      expect(scaled.color.a, closeTo(0.25, 0.01));
      expect(scaled.radius, 100);
    });

    test('scale keeps the opacity valid for any factor', () {
      const spot = AuraSpot(color: _blue, radius: 100);

      expect(spot.scale(1.3).color.a, 1);
      expect(spot.scale(-0.3).color.a, 0);
    });

    group('lerp', () {
      const a = AuraSpot(
        color: _blue,
        radius: 100,
        alignment: Alignment.topLeft,
        fadeEnd: 0.5,
      );
      const b = AuraSpot(
        color: _red,
        radius: 200,
        alignment: Alignment.bottomRight,
        blurRadius: 20,
        aspectRatio: 4,
        rotation: 1,
        blend: AuraBlend.screen,
      );

      test('returns the same instance at the ends', () {
        expect(AuraSpot.lerp(a, a, 0.3), same(a));
        expect(AuraSpot.lerp(null, null, 0.3), isNull);
        expect(AuraSpot.lerp(a, b, 0), same(a));
        expect(AuraSpot.lerp(a, b, 1), same(b));
      });

      test('interpolates every field', () {
        final middle = AuraSpot.lerp(a, b, 0.5)!;

        expect(middle.color, Color.lerp(_blue, _red, 0.5));
        expect(middle.radius, 150);
        expect(middle.alignment, Alignment.center);
        expect(middle.blurRadius, 10);
        expect(middle.fadeStart, 0);
        expect(middle.fadeEnd, 0.75);
        // Halfway between 1:1 and 4:1.
        expect(middle.aspectRatio, closeTo(2, 1e-9));
        expect(middle.rotation, 0.5);
      });

      test('switches the blend at the midpoint', () {
        expect(AuraSpot.lerp(a, b, 0.49)!.blend, AuraBlend.normal);
        expect(AuraSpot.lerp(a, b, 0.5)!.blend, AuraBlend.screen);
      });

      test('moves from pixels to relative sizes without a jump', () {
        const relative = AuraSpot.relative(
          color: _blue,
          radius: 0.5,
          blurRadius: 0.1,
        );

        final spot = AuraSpot.lerp(a, relative, 0.25)!;

        expect(spot.radius, 75);
        expect(spot.relativeRadius, 0.125);
        expect(spot.blurRadius, 0);
        expect(spot.relativeBlurRadius, 0.025);
      });

      test('fades a spot in from null', () {
        final spot = AuraSpot.lerp(null, b, 0.25)!;

        expect(spot.color.a, closeTo(0.25, 0.01));
        expect(spot.radius, b.radius);
      });

      test('fades a spot out to null', () {
        final spot = AuraSpot.lerp(a, null, 0.25)!;

        expect(spot.color.a, closeTo(0.75, 0.01));
        expect(spot.radius, a.radius);
      });

      test('stays valid with curves that overshoot', () {
        const big = AuraSpot(
          color: _blue,
          radius: 40,
          blurRadius: 40,
          aspectRatio: 8,
        );
        const small = AuraSpot(
          color: _red,
          radius: 0,
          fadeStart: 0.2,
          fadeEnd: 0.9,
          aspectRatio: 0.1,
        );
        const relative = AuraSpot.relative(
          color: _red,
          radius: 0.2,
          blurRadius: 0.2,
          fadeStart: 1,
        );
        for (final curve in [
          Curves.easeInBack,
          Curves.easeOutBack,
          Curves.elasticOut,
          Curves.elasticIn,
        ]) {
          for (var t = 0.0; t <= 1; t += 0.01) {
            final value = curve.transform(t);
            for (final (from, to) in const [
              (big, small),
              (small, big),
              (big, relative),
              (relative, small),
              (null, big),
              (big, null),
            ]) {
              // The constructor asserts that every value is valid.
              final spot = AuraSpot.lerp(from, to, value)!;
              expect(spot.color.a, inInclusiveRange(0, 1));
            }
          }
        }
      });
    });

    group('lerpList', () {
      const a = AuraSpot(color: _blue, radius: 100);
      const b = AuraSpot(color: _red, radius: 200);

      test('matches spots by index', () {
        final list = AuraSpot.lerpList([a], [b], 0.5);

        expect(list, [AuraSpot.lerp(a, b, 0.5)]);
      });

      test('fades extra spots in and out', () {
        final growing = AuraSpot.lerpList([a], [a, b], 0.5);
        final shrinking = AuraSpot.lerpList([a, b], [a], 0.5);

        expect(growing, hasLength(2));
        expect(growing[1].color.a, closeTo(0.5, 0.01));
        expect(shrinking, hasLength(2));
        expect(shrinking[1].color.a, closeTo(0.5, 0.01));
      });

      test('treats null as an empty list', () {
        expect(AuraSpot.lerpList(null, null, 0.5), isEmpty);
        expect(AuraSpot.lerpList(null, [a], 1), [a]);
      });
    });

    test('supports value equality', () {
      const spot = AuraSpot(color: _blue, radius: 100, fadeStart: 0.1);
      final same = spot.copyWith();

      expect(spot, same);
      expect(spot.hashCode, same.hashCode);
      expect(spot == spot, isTrue);
      for (final other in [
        spot.copyWith(color: _red),
        spot.copyWith(radius: 101),
        spot.copyWith(relativeRadius: 0.1),
        spot.copyWith(alignment: Alignment.topLeft),
        spot.copyWith(blurRadius: 1),
        spot.copyWith(relativeBlurRadius: 0.1),
        spot.copyWith(fadeStart: 0.2),
        spot.copyWith(fadeEnd: 0.9),
        spot.copyWith(aspectRatio: 2),
        spot.copyWith(rotation: 1),
        spot.copyWith(blend: AuraBlend.plus),
      ]) {
        expect(spot, isNot(other));
      }
      expect(spot, isNot('a spot'));
    });

    test('describes itself', () {
      const spot = AuraSpot(color: _blue, radius: 100, blurRadius: 5);
      final builder = DiagnosticPropertiesBuilder();

      spot.debugFillProperties(builder);

      expect(builder.properties.map((property) => property.name), [
        'color',
        'radius',
        'relativeRadius',
        'alignment',
        'blurRadius',
        'relativeBlurRadius',
        'fadeStart',
        'fadeEnd',
        'aspectRatio',
        'rotation',
        'blend',
      ]);
      expect(spot.toString(), contains('radius: 100.0, '));
      // Only what is not a default.
      expect(spot.toString(), isNot(contains('rotation')));
    });
  });
}
