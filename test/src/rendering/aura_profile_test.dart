import 'dart:math' as math;

import 'package:aura_box/src/rendering/aura_profile.dart';
import 'package:flutter_test/flutter_test.dart';

/// The blurred ramp by numerical integration, in polar coordinates.
double _trueFalloff(double distance, double inner, double outer, double sigma) {
  const rings = 150;
  const angles = 60;
  var total = 0.0;
  for (var i = 0; i < rings; i++) {
    final r = (i + 0.5) * outer / rings;
    final ramp = r < inner ? 1.0 : (outer - r) / (outer - inner);
    for (var j = 0; j < angles; j++) {
      final cos = math.cos((j + 0.5) * math.pi / angles);
      final d2 = r * r + distance * distance - 2 * r * distance * cos;
      total += ramp * r * math.exp(-0.5 * d2 / (sigma * sigma));
    }
  }
  final cell = outer / rings * 2 * math.pi / angles;
  return total * cell / (2 * math.pi * sigma * sigma);
}

void main() {
  group('auraSoftRelu', () {
    test('matches the closed form', () {
      // pdf(0), then cdf(1) + pdf(1) and its mirror.
      expect(auraSoftRelu(0), closeTo(0.3989423, 1e-6));
      expect(auraSoftRelu(1), closeTo(1.0833155, 1e-6));
      expect(auraSoftRelu(-1), closeTo(0.0833155, 1e-6));
    });

    test('converges to max(z, 0) far from zero', () {
      expect(auraSoftRelu(20), closeTo(20, 1e-9));
      expect(auraSoftRelu(-20), closeTo(0, 1e-9));
    });
  });

  group('auraFalloff', () {
    test('is the exact linear ramp without blur', () {
      expect(auraFalloff(0, 20, 100, 0), 1);
      expect(auraFalloff(20, 20, 100, 0), 1);
      expect(auraFalloff(60, 20, 100, 0), closeTo(0.5, 1e-9));
      expect(auraFalloff(100, 20, 100, 0), 0);
      expect(auraFalloff(150, 20, 100, 0), 0);
    });

    test('stays close to the true blur', () {
      for (final inner in [0.0, 50.0, 99.0]) {
        for (final sigma in [20.0, 60.0, 80.0, 100.0, 150.0, 200.0, 600.0]) {
          for (var distance = 0.0; distance <= 3 * sigma; distance += sigma) {
            expect(
              auraFalloff(distance, inner, 100, sigma),
              closeTo(
                _trueFalloff(distance, inner, 100, sigma),
                sigma < 100 ? 0.041 : 0.01,
              ),
              reason: 'inner $inner, sigma $sigma, distance $distance',
            );
          }
        }
      }
    });

    test('fades out when the blur keeps growing', () {
      expect(auraFalloff(0, 0, 100, 400), closeTo(0.0104, 0.0005));
      expect(auraFalloff(0, 0, 100, 600), closeTo(0.0046, 0.0005));
    });

    test('does not jump between the two forms', () {
      for (final inner in [0.0, 99.0]) {
        var previous = auraFalloff(0, inner, 100, 50);
        for (var sigma = 50.5; sigma <= 110; sigma += 0.5) {
          final value = auraFalloff(0, inner, 100, sigma);
          expect(value, closeTo(previous, 0.01));
          expect(value, lessThan(previous));
          previous = value;
        }
      }
    });

    test('decreases with the distance from the center', () {
      for (final sigma in [0.0, 5.0, 30.0, 80.0, 100.0, 150.0]) {
        var previous = double.infinity;
        for (var distance = 0.0; distance <= 600; distance += 5) {
          final value = auraFalloff(distance, 30, 100, sigma);
          expect(value, lessThanOrEqualTo(previous + 1e-9));
          expect(value, inInclusiveRange(0, 1));
          previous = value;
        }
      }
    });

    test('is negligible three sigmas after the outer radius', () {
      expect(auraFalloff(100 + 3 * 40, 0, 100, 40), lessThan(0.005));
    });
  });
}
