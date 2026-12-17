import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:aura_box/src/aura_color_mixing.dart';
import 'package:aura_box/src/aura_drift.dart';
import 'package:aura_box/src/aura_spot.dart';
import 'package:aura_box/src/rendering/aura_oklab.dart';
import 'package:aura_box/src/rendering/aura_profile.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:flutter/painting.dart';

/// The number of spots the fragment shader paints in one pass.
///
/// Must match `MAX_SPOTS` in `shaders/aura.frag`.
const int auraSpotsPerPass = 8;

/// The number of color stops of a blurred spot in the fallback rendering.
const int _fallbackStops = 24;

/// The longest side of a cached image, in device pixels. Not every GPU has
/// larger textures.
const int _maxImageSide = 8192;

/// Paints a list of [AuraSpot]s.
///
/// The spots are painted with the aura fragment shader, a single draw call
/// for every [auraSpotsPerPass] spots. While the shader is loading, or if it
/// cannot be loaded, each spot is painted as a plain radial gradient that
/// follows the same falloff curve, without dithering, grain and OKLab.
///
/// Use one renderer for each painted area, and call [dispose] when it is no
/// longer needed. On the web a picture does not copy the uniforms of its
/// shaders, so a shader can only serve one picture at a time.
final class AuraRenderer {
  final List<ui.FragmentShader> _shaders = [];
  ui.FragmentProgram? _program;

  /// Paints the [spots] inside [rect].
  ///
  /// Only the part of [rect] that the spots can reach is painted. When an
  /// [outline] is given, the spots are cut to it. It must be inside the [rect],
  /// and its origin is the top left corner of [rect].
  ///
  /// Each value of [grainFrame] gives a different [grain] pattern.
  ///
  /// The [drift] moves the spots as it would after [elapsed], multiplied by
  /// [driftStrength].
  ///
  /// With [cache], the aura is rasterized to an image of the painted area, and
  /// the canvas refers to the image. The engine can then replay the canvas
  /// without running the shader. It is meant for an aura that is rarely
  /// repainted: the image takes at least four bytes per device pixel, and each
  /// call makes a new one. It has no effect with the fallback.
  void paint(
    Canvas canvas,
    Rect rect, {
    required List<AuraSpot> spots,
    Path? outline,
    double grain = 0,
    int grainFrame = 0,
    AuraColorMixing colorMixing = AuraColorMixing.srgb,
    double devicePixelRatio = 1,
    TextDirection? textDirection,
    AuraDrift? drift,
    Duration elapsed = Duration.zero,
    double driftStrength = 1,
    bool cache = false,
  }) {
    if (rect.isEmpty || !rect.isFinite) {
      return;
    }
    // Paint in the coordinate space of the box, so the shader noise does not
    // depend on where the box is on the screen.
    final box = Offset.zero & rect.size;
    // The clip smooths the edges of an outline. If the rectangle ended there
    // too, an edge between two pixels would be smoothed twice.
    final limit = outline == null ? box : box.inflate(1);
    final visible = <_ResolvedSpot>[];
    for (final (index, spot) in spots.indexed) {
      var alignment = spot.alignment.resolve(textDirection);
      if (drift != null) {
        alignment += drift.offsetAt(index, elapsed) * driftStrength;
      }
      final resolved = _ResolvedSpot(
        spot,
        box,
        limit,
        alignment,
        1 / devicePixelRatio,
      );
      if (spot.color.a > 0 && spot.fadeEnd > 0 && !resolved.area.isEmpty) {
        visible.add(resolved);
      }
    }
    if (visible.isEmpty) {
      return;
    }

    final area = _union(visible);
    final program = AuraProgram.instance.program;
    final groups = _group(visible, program == null ? 1 : auraSpotsPerPass);
    if (program == null) {
      unawaited(AuraProgram.instance.ensureLoaded());
    } else {
      _prepareShaders(program, groups.length);
      final channels = [
        for (final _ResolvedSpot(:color) in visible) ...[
          color.r,
          color.g,
          color.b,
        ],
      ];
      for (final (i, group) in groups.indexed) {
        _Uniforms(_shaders[i], AuraProgram.instance.uniforms)
          ..set('uRange', channels.fold(0, math.min))
          ..set('uRange', channels.fold(1, math.max), 1)
          ..set('uGrain', grain)
          // Far enough to look like new noise, close enough to stay precise.
          ..set('uGrainOffset', grainFrame % 64 * 97)
          ..set('uPixelRatio', devicePixelRatio)
          ..setSpots(group, colorMixing);
      }
    }

    void draw(Canvas canvas) {
      if (outline != null) {
        canvas.clipPath(outline);
      }
      // A layer keeps the content behind the aura out of the blend.
      final layer = groups
          .skip(1)
          .any((group) => group.first.blend != AuraBlend.normal);
      if (layer) {
        canvas.saveLayer(area, Paint());
      }
      for (final (i, group) in groups.indexed) {
        final paint = Paint();
        if (i > 0) {
          paint.blendMode = switch (group.first.blend) {
            AuraBlend.normal => BlendMode.srcOver,
            AuraBlend.screen => BlendMode.screen,
            AuraBlend.plus => BlendMode.plus,
          };
        }
        if (program == null) {
          final gradient = _fallbackGradient(group.single);
          canvas.drawRect(_union(group), paint..shader = gradient);
          gradient.dispose();
        } else {
          canvas.drawRect(_union(group), paint..shader = _shaders[i]);
        }
      }
      if (layer) {
        canvas.restore();
      }
    }

    canvas
      ..save()
      ..translate(rect.left, rect.top);
    if (cache && program != null) {
      _drawCached(canvas, area, devicePixelRatio, draw);
    } else {
      draw(canvas);
    }
    canvas.restore();
  }

  /// Makes at least [count] shaders available.
  void _prepareShaders(ui.FragmentProgram program, int count) {
    if (!identical(program, _program)) {
      dispose();
      _program = program;
    }
    while (_shaders.length < count) {
      _shaders.add(program.fragmentShader());
    }
  }

  /// Releases the native resources held by this renderer.
  void dispose() {
    for (final shader in _shaders) {
      shader.dispose();
    }
    _shaders.clear();
  }
}

/// Splits [spots] into groups that are painted by one draw call each.
///
/// The first group is painted over nothing, so the shader can mix any blends
/// in it. The canvas blends a later group with the ones below, with a single
/// blend mode, so all its spots must have the same blend.
List<List<_ResolvedSpot>> _group(List<_ResolvedSpot> spots, int size) {
  final groups = <List<_ResolvedSpot>>[];
  for (var start = 0; start < spots.length;) {
    final limit = math.min(start + size, spots.length);
    var end = start + 1;
    while (end < limit &&
        (start == 0 || spots[end].blend == spots[start].blend)) {
      end++;
    }
    groups.add(spots.sublist(start, end));
    start = end;
  }
  return groups;
}

Rect _union(List<_ResolvedSpot> spots) {
  return spots
      .map((spot) => spot.area)
      .reduce((area, other) => area.expandToInclude(other));
}

/// Writes the uniforms of a shader by name.
class _Uniforms {
  const _Uniforms(this.shader, this.positions);

  final ui.FragmentShader shader;
  final Map<String, int> positions;

  void set(String name, double value, [int index = 0]) {
    shader.setFloat(positions[name]! + index, value);
  }

  void setVec4(String name, int i, double x, double y, double z, double w) {
    set(name, x, 4 * i);
    set(name, y, 4 * i + 1);
    set(name, z, 4 * i + 2);
    set(name, w, 4 * i + 3);
  }

  void setSpots(List<_ResolvedSpot> spots, AuraColorMixing colorMixing) {
    final oklab = colorMixing == AuraColorMixing.oklab;
    final plain =
        !oklab &&
        spots.every(
          (spot) =>
              spot.blend == AuraBlend.normal &&
              spot.stretch == 1 &&
              spot.sigma <= auraNearBlur * spot.outer,
        );
    set('uOklab', oklab ? 1 : 0);
    set('uPlain', plain ? 1 : 0);
    set('uCount', spots.length.toDouble());
    for (final (i, spot) in spots.indexed) {
      final _ResolvedSpot(:color, :center, :cos, :sin, :stretch) = spot;
      final (r, g, b) = oklab && spot.blend == AuraBlend.normal
          ? auraToOklab(color.r, color.g, color.b)
          : (color.r, color.g, color.b);
      setVec4('uColor', i, r, g, b, color.a);
      setVec4('uGeom', i, center.dx, center.dy, spot.inner, spot.outer);
      // Undo the rotation, then the stretch.
      setVec4(
        'uCircle',
        i,
        cos / stretch,
        sin / stretch,
        -sin * stretch,
        cos * stretch,
      );
      set('uSigma', spot.sigma, i);
      set('uBlend', spot.blend.index.toDouble(), i);
    }
  }
}

ui.Gradient _fallbackGradient(_ResolvedSpot spot) {
  final _ResolvedSpot(:color, :center, :cos, :sin, :stretch) = spot;
  // From a circle around the center to the ellipse, column by column.
  final xx = cos * stretch;
  final yx = sin * stretch;
  final xy = -sin / stretch;
  final yy = cos / stretch;
  final matrix = Float64List.fromList([
    ...[xx, yx, 0, 0],
    ...[xy, yy, 0, 0],
    ...[0, 0, 1, 0],
    center.dx - xx * center.dx - xy * center.dy,
    center.dy - yx * center.dx - yy * center.dy,
    ...[0, 1],
  ]);
  if (spot.sigma <= 0) {
    return ui.Gradient.radial(
      center,
      spot.outer,
      [color, color.withValues(alpha: 0)],
      [spot.inner / spot.outer, 1],
      TileMode.clamp,
      matrix,
    );
  }
  // Sample the blurred falloff curve. It is negligible three sigmas after
  // the outer radius.
  final extent = spot.outer + 3 * spot.sigma;
  final colors = <Color>[];
  final stops = <double>[];
  for (var i = 0; i < _fallbackStops; i++) {
    final stop = i / (_fallbackStops - 1);
    final opacity = i == _fallbackStops - 1
        ? 0.0
        : auraFalloff(stop * extent, spot.inner, spot.outer, spot.sigma);
    colors.add(color.withValues(alpha: color.a * opacity));
    stops.add(stop);
  }
  return ui.Gradient.radial(
    center,
    extent,
    colors,
    stops,
    TileMode.clamp,
    matrix,
  );
}

/// Draws [area] as an image made with [draw].
void _drawCached(
  Canvas canvas,
  Rect area,
  double devicePixelRatio,
  void Function(Canvas canvas) draw,
) {
  // Whole device pixels, so the image is not resampled.
  final left = (area.left * devicePixelRatio).floorToDouble();
  final top = (area.top * devicePixelRatio).floorToDouble();
  final width = (area.right * devicePixelRatio - left).ceil();
  final height = (area.bottom * devicePixelRatio - top).ceil();
  if (math.max(width, height) > _maxImageSide) {
    draw(canvas);
    return;
  }
  final pixels = Rect.fromLTWH(left, top, width.toDouble(), height.toDouble());
  final recorder = ui.PictureRecorder();
  draw(
    Canvas(recorder)
      ..translate(-left, -top)
      ..scale(devicePixelRatio),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  canvas
    ..scale(1 / devicePixelRatio)
    ..drawImageRect(
      image,
      Offset.zero & pixels.size,
      pixels,
      Paint()..filterQuality = FilterQuality.low,
    );
  // The canvas holds its own reference.
  image.dispose();
}

/// A spot laid out in a box, with the sizes in logical pixels.
class _ResolvedSpot {
  factory _ResolvedSpot(
    AuraSpot spot,
    Rect box,
    Rect limit,
    Alignment alignment,
    double devicePixel,
  ) {
    final radius = spot.radius + spot.relativeRadius * box.shortestSide;
    final stretch = math.sqrt(spot.aspectRatio);
    final inner = radius * spot.fadeStart;
    // A fade without a width would alias. Keep it one device pixel wide, also
    // on the short side of an ellipse.
    final outer = math.max(
      radius * spot.fadeEnd,
      inner + devicePixel * math.max(stretch, 1 / stretch),
    );
    final sigma = spot.blurRadius + spot.relativeBlurRadius * box.shortestSide;
    final center = alignment.withinRect(box);
    final cos = math.cos(spot.rotation);
    final sin = math.sin(spot.rotation);
    // Same limit as in the shader.
    final reach = radius == 0 ? 0 : outer + 4 * sigma;
    Offset extent(double x, double y) => Offset(x * stretch, y / stretch);
    final bounds = Rect.fromCenter(
      center: center,
      width: 2 * reach * extent(cos, sin).distance,
      height: 2 * reach * extent(sin, cos).distance,
    );
    return _ResolvedSpot._(
      color: spot.color.withValues(colorSpace: ui.ColorSpace.extendedSRGB),
      blend: spot.blend,
      center: center,
      inner: inner,
      outer: outer,
      sigma: sigma,
      stretch: stretch,
      cos: cos,
      sin: sin,
      area: bounds.intersect(limit),
    );
  }

  const _ResolvedSpot._({
    required this.color,
    required this.blend,
    required this.center,
    required this.inner,
    required this.outer,
    required this.sigma,
    required this.stretch,
    required this.cos,
    required this.sin,
    required this.area,
  });

  final Color color;
  final AuraBlend blend;
  final Offset center;
  final double inner;
  final double outer;
  final double sigma;

  /// The ellipse is this many times wider and lower than the circle.
  final double stretch;
  final double cos;
  final double sin;

  /// The part of the painted area that the spot can reach. Empty when it is
  /// outside.
  final Rect area;
}
