#version 460 core

// Paints up to MAX_SPOTS blurred radial spots in a single pass.
//
// Each spot is a radial ramp: fully opaque inside the inner radius, fading
// linearly to transparent at the outer radius. The Gaussian blur is not a
// separate pass: the blurred ramp has a closed form, see nearFalloff below.
//
// Keep the math in sync with lib/src/rendering/aura_profile.dart.

#include <flutter/runtime_effect.glsl>

precision highp float;

#define MAX_SPOTS 8

// Number of active spots, 0..MAX_SPOTS.
uniform float uCount;
// Film grain amplitude. 0 disables grain, dithering stays on.
uniform float uGrain;
// Moves the noise by whole device pixels. A new value is a new grain.
uniform float uGrainOffset;
// Device pixels per logical pixel. Keeps the noise locked to device pixels.
uniform float uPixelRatio;
// Lowest and highest color channel of the spots: 0 and 1, or a bit more for
// colors outside of sRGB. Nothing is painted outside of this range.
uniform vec2 uRange;
// 1 to mix the normal spots in OKLab, 0 to mix them in sRGB.
uniform float uOklab;
// 1 when all the spots are circles with a normal blend and a moderate blur,
// mixed in sRGB. They are painted by a shorter loop, about 20% faster.
uniform float uPlain;
// Straight (not premultiplied) color of each spot. In OKLab for normal spots
// when uOklab is 1, in sRGB otherwise.
uniform vec4 uColor[MAX_SPOTS];
// Per spot: center.xy, inner radius, outer radius. Logical pixels.
uniform vec4 uGeom[MAX_SPOTS];
// Per spot: the rows of the matrix that maps the ellipse to a circle.
uniform vec4 uCircle[MAX_SPOTS];
// Per spot: blur sigma in logical pixels.
uniform float uSigma[MAX_SPOTS];
// Per spot: 0 normal, 1 screen, 2 plus.
uniform float uBlend[MAX_SPOTS];

out vec4 fragColor;

// pi / 2 - 1: the gap between the Rayleigh mean and the far-field mean.
const float kRiceGap = 0.57079633;

// The expected value of max(z + n, 0), where n is a standard normal variable.
//
// The closed form is z * cdf(z) + pdf(z). The error function inside the cdf is
// Abramowitz and Stegun 7.1.26 (absolute error below 1.5e-7). Its exponential
// is the same one the pdf needs, so each value costs a single exp.
vec2 softRelu(vec2 z) {
  vec2 size = abs(z);
  vec2 t = 1.0 / (1.0 + 0.23164190 * size);
  vec2 poly = ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t
      - 0.284496736) * t + 0.254829592) * t;
  return max(z, 0.0) + exp(-0.5 * z * z) * (0.39894228 - 0.5 * size * poly);
}

// Opacity of a spot with a moderate blur, at squared distance d2 from its
// center.
//
// For a radially symmetric shape, blurring is the expected value of the ramp
// over a Rice distribution. It is replaced by a moment-matched normal
// distribution, which gives a closed form.
float nearFalloff(float d2, float inner, float outer, float sigma) {
  if (sigma <= 0.0) {
    // No blur: the exact linear ramp.
    return clamp((outer - sqrt(d2)) / (outer - inner), 0.0, 1.0);
  }
  float s2 = sigma * sigma;
  float gap = kRiceGap * s2 / (s2 + 0.5 * d2);
  float mean = sqrt(d2 + s2 * (1.0 + gap));
  float deviation = sigma * sqrt(1.0 - gap);
  vec2 ramp = softRelu((vec2(outer, inner) - mean) / deviation);
  return clamp(deviation * (ramp.x - ramp.y) / (outer - inner), 0.0, 1.0);
}

// Opacity of a spot with any blur.
//
// When the blur is large, the result is close to a Gaussian, with the volume
// and the variance of the ramp. The two forms are mixed in between.
float falloff(float d2, float inner, float outer, float sigma) {
  float far = clamp(2.5 * sigma / outer - 1.5, 0.0, 1.0);
  float result = 0.0;
  if (far < 1.0) {
    result = (1.0 - far) * nearFalloff(d2, inner, outer, sigma);
  }
  if (far > 0.0) {
    float product = outer * inner;
    float sum = outer * outer + inner * inner;
    float volume = sum + product;
    float variance = sigma * sigma + 0.15 * (sum - product * product / volume);
    result += far * volume / (6.0 * variance) * exp(-0.5 * d2 / variance);
  }
  return result;
}

// Premultiplied OKLab to premultiplied sRGB. Negative values are valid: they
// are colors outside of sRGB.
vec4 toSrgb(vec4 color) {
  if (color.a <= 0.0) {
    return vec4(0.0);
  }
  vec3 lab = color.rgb / color.a;
  vec3 lms = vec3(
      lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z,
      lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z,
      lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z);
  lms = lms * lms * lms;
  vec3 light = vec3(
      4.0767416621 * lms.x - 3.3077115913 * lms.y + 0.2309699292 * lms.z,
      -1.2684380046 * lms.x + 2.6097574011 * lms.y - 0.3413193965 * lms.z,
      -0.0041960863 * lms.x - 0.7034186147 * lms.y + 1.7076147010 * lms.z);
  vec3 size = abs(light);
  vec3 encoded = mix(12.92 * size, 1.055 * pow(size, vec3(1.0 / 2.4)) - 0.055,
      step(0.0031308, size));
  return vec4(clamp(sign(light) * encoded, uRange.x, uRange.y) * color.a, color.a);
}

// Premultiplied sRGB to premultiplied OKLab.
vec4 toOklab(vec4 color) {
  if (color.a <= 0.0) {
    return vec4(0.0);
  }
  vec3 encoded = color.rgb / color.a;
  vec3 size = abs(encoded);
  vec3 light = sign(encoded) * mix(size / 12.92,
      pow((size + 0.055) / 1.055, vec3(2.4)), step(0.04045, size));
  vec3 lms = vec3(
      0.4122214708 * light.r + 0.5363325363 * light.g + 0.0514459929 * light.b,
      0.2119034982 * light.r + 0.6806995451 * light.g + 0.1073969566 * light.b,
      0.0883024619 * light.r + 0.2817188376 * light.g + 0.6299787005 * light.b);
  lms = sign(lms) * pow(abs(lms), vec3(1.0 / 3.0));
  vec3 lab = vec3(
      0.2104542553 * lms.x + 0.7936177850 * lms.y - 0.0040720468 * lms.z,
      1.9779984951 * lms.x - 2.4285922050 * lms.y + 0.4505937099 * lms.z,
      0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757660 * lms.z);
  return vec4(lab * color.a, color.a);
}

// Hash without sine, by Dave Hoskins. Stable across GPUs.
float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

// The spots, when uPlain is 1. Premultiplied sRGB.
vec4 mixPlain(vec2 position) {
  vec4 result = vec4(0.0);
  for (int i = 0; i < MAX_SPOTS; i++) {
    if (float(i) >= uCount) {
      break;
    }
    vec2 delta = position - uGeom[i].xy;
    float d2 = dot(delta, delta);
    // Four sigmas past the outer radius the spot is invisible. Skip the math.
    float reach = uGeom[i].w + 4.0 * uSigma[i];
    if (d2 > reach * reach) {
      continue;
    }
    float alpha = uColor[i].a
        * nearFalloff(d2, uGeom[i].z, uGeom[i].w, uSigma[i]);
    // Source-over, premultiplied.
    result = vec4(uColor[i].rgb * alpha, alpha) + result * (1.0 - alpha);
  }
  return result;
}

// Any spots. Premultiplied sRGB.
vec4 mixAll(vec2 position) {
  vec4 result = vec4(0.0);
  for (int i = 0; i < MAX_SPOTS; i++) {
    if (float(i) >= uCount) {
      break;
    }
    vec2 delta = position - uGeom[i].xy;
    delta = vec2(dot(uCircle[i].xy, delta), dot(uCircle[i].zw, delta));
    float d2 = dot(delta, delta);
    // Four sigmas past the outer radius the spot is invisible. Skip the math.
    float reach = uGeom[i].w + 4.0 * uSigma[i];
    if (d2 > reach * reach) {
      continue;
    }
    float alpha = uColor[i].a
        * falloff(d2, uGeom[i].z, uGeom[i].w, uSigma[i]);
    vec4 spot = vec4(uColor[i].rgb * alpha, alpha);
    if (uBlend[i] < 0.5) {
      result = spot + result * (1.0 - alpha);
    } else {
      // Light adds up in sRGB, whatever the normal spots are mixed in.
      if (uOklab > 0.5) {
        result = toSrgb(result);
      }
      result = uBlend[i] < 1.5
          ? spot + result - spot * result
          : spot + result;
      result.a = min(result.a, 1.0);
      result.rgb = min(result.rgb, uRange.y * result.a);
      if (uOklab > 0.5) {
        result = toOklab(result);
      }
    }
  }
  return uOklab > 0.5 ? toSrgb(result) : result;
}

void main() {
  vec2 position = FlutterFragCoord().xy;
  vec4 result;
  if (uPlain > 0.5) {
    result = mixPlain(position);
  } else {
    result = mixAll(position);
  }

  // One noise value per device pixel. Half a step of an 8-bit channel hides
  // the banding (dither). The grain is the same noise, scaled by the opacity.
  float noise = hash12(floor(position * uPixelRatio) + uGrainOffset) - 0.5;
  vec4 color = result + noise / 255.0;
  color.rgb += noise * uGrain * result.a;
  color.a = clamp(color.a, 0.0, 1.0);
  fragColor = vec4(clamp(color.rgb, uRange.x * color.a, uRange.y * color.a), color.a);
}
