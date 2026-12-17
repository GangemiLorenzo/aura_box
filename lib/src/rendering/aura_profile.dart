import 'dart:math' as math;
import 'dart:ui' show clampDouble;

/// `pi / 2 - 1`: the gap between the Rayleigh mean and the far-field mean of
/// the Rice distribution, in units of sigma squared.
const double _riceGap = math.pi / 2 - 1;

/// The largest blur that [auraNearFalloff] covers alone, as a fraction of the
/// outer radius.
///
/// The fragment shader paints spots up to this blur with a shorter loop.
const double auraNearBlur = 0.6;

/// The opacity of a spot at [distance] from its center.
///
/// The spot is a radial ramp: opaque inside the [inner] radius, fading
/// linearly to transparent at the [outer] radius, then blurred by a Gaussian
/// of standard deviation [sigma].
///
/// The result is exact for `sigma == 0`, within about 0.04 of the true blur
/// while the sigma is smaller than the outer radius, and within 0.01 above.
/// When the blur is large, the result is close to a Gaussian, with the volume
/// and the variance of the ramp. This form replaces [auraNearFalloff]
/// gradually, between a sigma of [auraNearBlur] and of 1 times the outer
/// radius.
///
/// This file is the Dart twin of the falloff functions in
/// `shaders/aura.frag`. Keep both in sync.
double auraFalloff(double distance, double inner, double outer, double sigma) {
  final far = clampDouble(2.5 * sigma / outer - 1.5, 0, 1);
  var result = 0.0;
  if (far < 1) {
    result = (1 - far) * auraNearFalloff(distance, inner, outer, sigma);
  }
  if (far > 0) {
    final product = outer * inner;
    final sum = outer * outer + inner * inner;
    final volume = sum + product;
    final variance = sigma * sigma + 0.15 * (sum - product * product / volume);
    result +=
        far *
        volume /
        (6 * variance) *
        math.exp(-0.5 * distance * distance / variance);
  }
  return result;
}

/// [auraFalloff] for a moderate blur.
///
/// Blurring a radially symmetric shape is the expected value of the ramp over
/// a Rice distribution. This function replaces that distribution with a
/// moment-matched normal distribution, which gives a closed form.
double auraNearFalloff(
  double distance,
  double inner,
  double outer,
  double sigma,
) {
  if (sigma <= 0) {
    return clampDouble((outer - distance) / (outer - inner), 0, 1);
  }
  final d2 = distance * distance;
  final s2 = sigma * sigma;
  final gap = _riceGap * s2 / (s2 + 0.5 * d2);
  final mean = math.sqrt(d2 + s2 * (1 + gap));
  final deviation = sigma * math.sqrt(1 - gap);
  final ramp =
      auraSoftRelu((outer - mean) / deviation) -
      auraSoftRelu((inner - mean) / deviation);
  return clampDouble(deviation * ramp / (outer - inner), 0, 1);
}

/// The expected value of `max(z + n, 0)`, where `n` is a standard normal
/// variable.
///
/// The closed form is `z * cdf(z) + pdf(z)`. The error function inside the cdf
/// is Abramowitz and Stegun 7.1.26, with an absolute error below `1.5e-7`.
double auraSoftRelu(double z) {
  final size = z.abs();
  final t = 1 / (1 + 0.23164190 * size);
  final poly =
      ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) *
              t +
          0.254829592) *
      t;
  return math.max(z, 0) +
      math.exp(-0.5 * z * z) * (0.39894228 - 0.5 * size * poly);
}
