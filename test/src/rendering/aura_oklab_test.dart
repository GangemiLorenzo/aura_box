import 'package:aura_box/src/rendering/aura_oklab.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectOklab(
    (double, double, double) srgb,
    (double, double, double) oklab,
  ) {
    final (l, a, b) = auraToOklab(srgb.$1, srgb.$2, srgb.$3);
    expect(l, closeTo(oklab.$1, 0.001));
    expect(a, closeTo(oklab.$2, 0.001));
    expect(b, closeTo(oklab.$3, 0.001));
  }

  test('auraToOklab matches known values', () {
    expectOklab((0, 0, 0), (0, 0, 0));
    expectOklab((1, 1, 1), (1, 0, 0));
    expectOklab((1, 0, 0), (0.628, 0.225, 0.126));
    expectOklab((0, 1, 0), (0.866, -0.234, 0.179));
    expectOklab((0, 0, 1), (0.452, -0.032, -0.312));
    // In the linear segment of the sRGB curve.
    expectOklab((0.02, 0.02, 0.02), (0.1157, 0, 0));
  });

  test('auraToOklab accepts colors outside of sRGB', () {
    // Display P3 green. The green axis goes further than in sRGB.
    final (l, a, b) = auraToOklab(-0.5116, 1.0183, -0.3107);

    expect(l, closeTo(0.849, 0.005));
    expect(a, lessThan(-0.234));
    expect(b, greaterThan(0.179));
  });
}
