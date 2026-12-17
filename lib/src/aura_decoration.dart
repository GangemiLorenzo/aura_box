import 'dart:math' as math;
import 'dart:ui' show clampDouble, lerpDouble;

import 'package:aura_box/src/aura_color_mixing.dart';
import 'package:aura_box/src/aura_spot.dart';
import 'package:aura_box/src/rendering/aura_outline.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:aura_box/src/rendering/aura_renderer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A [Decoration] that paints an aura: a list of blurred [AuraSpot]s inside a
/// [shape].
///
/// Use it wherever a decoration is accepted, for example in a `DecoratedBox`
/// or a `Container`. Two aura decorations interpolate smoothly, so an
/// `AnimatedContainer` animates between them.
///
/// It works like a [ShapeDecoration]. From back to front it paints the
/// [shadows], the [color], the [gradient], the [spots], and the border, which
/// is the side of the [shape].
///
/// ```dart
/// DecoratedBox(
///   decoration: AuraDecoration(
///     shape: RoundedRectangleBorder(
///       borderRadius: BorderRadius.circular(16),
///       side: const BorderSide(color: Color(0x33FFFFFF)),
///     ),
///     spots: const [
///       AuraSpot(color: Color(0xFF2196F3), radius: 200, blurRadius: 40),
///     ],
///   ),
///   child: const SizedBox(width: 200, height: 200),
/// )
/// ```
@immutable
class AuraDecoration extends Decoration {
  /// Creates an aura decoration.
  const AuraDecoration({
    required this.spots,
    this.color,
    this.gradient,
    this.shadows,
    this.shape = const RoundedRectangleBorder(),
    this.grain = 0,
    this.colorMixing = AuraColorMixing.srgb,
  }) : assert(grain >= 0 && grain <= 1, 'The grain must be between 0 and 1');

  /// The spots to paint, layered in list order.
  final List<AuraSpot> spots;

  /// The color painted behind the [gradient] and the spots.
  final Color? color;

  /// The gradient painted over the [color] and behind the spots.
  final Gradient? gradient;

  /// The shadows cast by the [shape].
  final List<BoxShadow>? shadows;

  /// The shape of the painted area, and its border.
  ///
  /// For example a [RoundedRectangleBorder], a [CircleBorder], or a
  /// [RoundedSuperellipseBorder] for the corners of iOS.
  final ShapeBorder shape;

  /// The strength of the film grain over the spots, from `0.0` (none) to
  /// `1.0`.
  ///
  /// The grain needs the fragment shader. It is not painted while the shader
  /// is loading.
  final double grain;

  /// The color space in which the [spots] are mixed.
  final AuraColorMixing colorMixing;

  /// The space taken by the border of the [shape].
  @override
  EdgeInsetsGeometry get padding => shape.dimensions;

  /// Returns a copy of this decoration with the opacity of the spots, of the
  /// [color] and of the [gradient], and the size of the border and of the
  /// [shadows], multiplied by [factor].
  ///
  /// A negative factor counts as zero.
  AuraDecoration scale(double factor) {
    final positive = math.max<double>(0, factor);
    return AuraDecoration(
      spots: [for (final spot in spots) spot.scale(positive)],
      color: Color.lerp(null, color, positive),
      gradient: gradient?.scale(positive),
      shadows: BoxShadow.lerpList(null, shadows, positive),
      shape: shape.scale(positive),
      grain: math.min(1, grain * positive),
      colorMixing: colorMixing,
    );
  }

  @override
  bool get isComplex => true;

  @override
  AuraDecoration? lerpFrom(Decoration? a, double t) {
    if (a == null) {
      return scale(t);
    }
    if (a is AuraDecoration) {
      return AuraDecoration.lerp(a, this, t);
    }
    return super.lerpFrom(a, t) as AuraDecoration?;
  }

  @override
  AuraDecoration? lerpTo(Decoration? b, double t) {
    if (b == null) {
      return scale(1 - t);
    }
    if (b is AuraDecoration) {
      return AuraDecoration.lerp(this, b, t);
    }
    return super.lerpTo(b, t) as AuraDecoration?;
  }

  /// Linearly interpolates between two aura decorations.
  ///
  /// The [colorMixing] is not interpolated: it switches at the midpoint.
  ///
  /// The result is valid for any [t]. With a curve that overshoots only the
  /// spots move past their target.
  static AuraDecoration? lerp(AuraDecoration? a, AuraDecoration? b, double t) {
    if (identical(a, b)) {
      return a;
    }
    if (a == null) {
      return b!.scale(t);
    }
    if (b == null) {
      return a.scale(1 - t);
    }
    if (t == 0) {
      return a;
    }
    if (t == 1) {
      return b;
    }
    // A shadow with a negative blur radius is an error, for example.
    final inside = clampDouble(t, 0, 1);
    return AuraDecoration(
      spots: AuraSpot.lerpList(a.spots, b.spots, t),
      color: Color.lerp(a.color, b.color, inside),
      gradient: Gradient.lerp(a.gradient, b.gradient, inside),
      shadows: BoxShadow.lerpList(a.shadows, b.shadows, inside),
      shape: ShapeBorder.lerp(a.shape, b.shape, inside)!,
      grain: lerpDouble(a.grain, b.grain, inside)!,
      colorMixing: t < 0.5 ? a.colorMixing : b.colorMixing,
    );
  }

  @override
  Path getClipPath(Rect rect, TextDirection textDirection) =>
      shape.getOuterPath(rect, textDirection: textDirection);

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) {
    return shape
        .getOuterPath(Offset.zero & size, textDirection: textDirection)
        .contains(position);
  }

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _AuraBoxPainter(this, onChanged);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AuraDecoration &&
        listEquals(other.spots, spots) &&
        other.color == color &&
        other.gradient == gradient &&
        listEquals(other.shadows, shadows) &&
        other.shape == shape &&
        other.grain == grain &&
        other.colorMixing == colorMixing;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(spots),
    color,
    gradient,
    Object.hashAll(shadows ?? const []),
    shape,
    grain,
    colorMixing,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<AuraSpot>('spots', spots))
      ..add(ColorProperty('color', color, defaultValue: null))
      ..add(
        DiagnosticsProperty<Gradient>('gradient', gradient, defaultValue: null),
      )
      ..add(IterableProperty<BoxShadow>('shadows', shadows, defaultValue: null))
      ..add(DiagnosticsProperty<ShapeBorder>('shape', shape))
      ..add(DoubleProperty('grain', grain, defaultValue: 0.0))
      ..add(
        EnumProperty<AuraColorMixing>(
          'colorMixing',
          colorMixing,
          defaultValue: AuraColorMixing.srgb,
        ),
      );
  }
}

class _AuraBoxPainter extends BoxPainter {
  _AuraBoxPainter(this._decoration, super.onChanged) {
    // Repaint with the shader as soon as it is available.
    if (onChanged != null) {
      AuraProgram.instance.addListener(onChanged!);
    }
  }

  final AuraDecoration _decoration;
  final AuraRenderer _renderer = AuraRenderer();

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final rect = offset & configuration.size!;
    final textDirection = configuration.textDirection;
    final AuraDecoration(:shape, :color, :gradient, :shadows) = _decoration;

    void fill(Rect rect, Paint paint) {
      if (shape.preferPaintInterior) {
        shape.paintInterior(canvas, rect, paint, textDirection: textDirection);
      } else {
        canvas.drawPath(
          shape.getOuterPath(rect, textDirection: textDirection),
          paint,
        );
      }
    }

    for (final shadow in shadows ?? const <BoxShadow>[]) {
      fill(
        rect.shift(shadow.offset).inflate(shadow.spreadRadius),
        shadow.toPaint(),
      );
    }
    final devicePixelRatio = configuration.devicePixelRatio ?? 1;
    final inside = auraFillRect(
      _decoration,
      rect,
      textDirection: textDirection,
      devicePixelRatio: devicePixelRatio,
    );
    if (color != null) {
      fill(inside, Paint()..color = color);
    }
    if (gradient != null) {
      fill(
        inside,
        Paint()
          ..shader = gradient.createShader(rect, textDirection: textDirection),
      );
    }
    // Under the border, so nothing shows between the border and the spots.
    _renderer.paint(
      canvas,
      rect,
      spots: _decoration.spots,
      outline: shape.getOuterPath(
        inside.shift(-offset),
        textDirection: textDirection,
      ),
      grain: _decoration.grain,
      colorMixing: _decoration.colorMixing,
      devicePixelRatio: devicePixelRatio,
      textDirection: textDirection,
    );
    shape.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  void dispose() {
    if (onChanged != null) {
      AuraProgram.instance.removeListener(onChanged!);
    }
    _renderer.dispose();
    super.dispose();
  }
}
