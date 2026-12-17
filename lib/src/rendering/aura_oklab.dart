import 'dart:math' as math;

/// Converts a color from extended sRGB to OKLab.
///
/// The result is the lightness, the green to red axis and the blue to yellow
/// axis. Channels outside of `0.0..1.0` are valid: they are colors outside of
/// sRGB.
///
/// This is the Dart twin of `toOklab` in `shaders/aura.frag`. Keep both in
/// sync.
(double, double, double) auraToOklab(double red, double green, double blue) {
  final r = _toLinear(red);
  final g = _toLinear(green);
  final b = _toLinear(blue);
  final l = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return (
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

double _toLinear(double value) {
  final size = value.abs();
  return value.sign *
      (size < 0.04045
          ? size / 12.92
          : math.pow((size + 0.055) / 1.055, 2.4).toDouble());
}

double _cbrt(double value) =>
    value.sign * math.pow(value.abs(), 1 / 3).toDouble();
