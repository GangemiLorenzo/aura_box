import 'dart:math' as math;
import 'dart:ui' show clampDouble, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// How an [AuraSpot] combines with the spots below it in the same aura.
///
/// The content behind the aura is not affected.
enum AuraBlend {
  /// The spot covers the spots below it, like paint.
  normal,

  /// The spot lightens the spots below it, like two lights on a wall. The
  /// result is never darker than either of them. See [BlendMode.screen].
  screen,

  /// The colors are added up. Stronger than [screen], and it reaches white
  /// faster. See [BlendMode.plus].
  plus,
}

/// A single spot of an aura: a radial falloff of one [color], optionally
/// blurred.
///
/// A spot is plain immutable data. It is painted by an `AuraBox` or an
/// `AuraDecoration`, and it can be interpolated with [lerp].
///
/// ```dart
/// const AuraSpot(
///   color: Color(0xFF2196F3),
///   radius: 100,
///   blurRadius: 5,
///   fadeEnd: 0.5,
/// )
/// ```
///
/// The sizes are in logical pixels. Use [AuraSpot.relative] for a spot that
/// grows and shrinks with its box.
@immutable
class AuraSpot with Diagnosticable {
  /// Creates a spot with sizes in logical pixels.
  ///
  /// The [radius] and the [blurRadius] must be finite and not negative. The
  /// [fadeStart] must not be greater than the [fadeEnd], and both must be
  /// between 0 and 1.
  const AuraSpot({
    required Color color,
    required double radius,
    AlignmentGeometry alignment = Alignment.center,
    double blurRadius = 0,
    double fadeStart = 0,
    double fadeEnd = 1,
    double aspectRatio = 1,
    double rotation = 0,
    AuraBlend blend = AuraBlend.normal,
  }) : this._(
         color: color,
         radius: radius,
         relativeRadius: 0,
         alignment: alignment,
         blurRadius: blurRadius,
         relativeBlurRadius: 0,
         fadeStart: fadeStart,
         fadeEnd: fadeEnd,
         aspectRatio: aspectRatio,
         rotation: rotation,
         blend: blend,
       );

  /// Creates a spot with sizes relative to the box.
  ///
  /// The [radius] and the [blurRadius] are fractions of the shortest side of
  /// the box. A radius of `0.5` reaches the two nearest edges from the center.
  /// Everything else is the same as in [AuraSpot.new].
  const AuraSpot.relative({
    required Color color,
    required double radius,
    AlignmentGeometry alignment = Alignment.center,
    double blurRadius = 0,
    double fadeStart = 0,
    double fadeEnd = 1,
    double aspectRatio = 1,
    double rotation = 0,
    AuraBlend blend = AuraBlend.normal,
  }) : this._(
         color: color,
         radius: 0,
         relativeRadius: radius,
         alignment: alignment,
         blurRadius: 0,
         relativeBlurRadius: blurRadius,
         fadeStart: fadeStart,
         fadeEnd: fadeEnd,
         aspectRatio: aspectRatio,
         rotation: rotation,
         blend: blend,
       );

  const AuraSpot._({
    required this.color,
    required this.radius,
    required this.relativeRadius,
    required this.alignment,
    required this.blurRadius,
    required this.relativeBlurRadius,
    required this.fadeStart,
    required this.fadeEnd,
    required this.aspectRatio,
    required this.rotation,
    required this.blend,
  }) : assert(
         radius >= 0 &&
             radius < double.infinity &&
             relativeRadius >= 0 &&
             relativeRadius < double.infinity,
         'The radius must be finite and not negative',
       ),
       assert(
         blurRadius >= 0 &&
             blurRadius < double.infinity &&
             relativeBlurRadius >= 0 &&
             relativeBlurRadius < double.infinity,
         'The blur radius must be finite and not negative',
       ),
       assert(
         fadeStart >= 0 && fadeStart <= fadeEnd && fadeEnd <= 1,
         'The fade must be in ascending order, between 0 and 1',
       ),
       assert(
         aspectRatio > 0 && aspectRatio < double.infinity,
         'The aspect ratio must be finite and positive',
       ),
       assert(
         rotation > double.negativeInfinity && rotation < double.infinity,
         'The rotation must be finite',
       );

  /// The color at the center of the spot. It fades to transparent at the
  /// edge.
  final Color color;

  /// The part of the radius that does not depend on the box, in logical
  /// pixels.
  ///
  /// The radius of the spot is this value plus [relativeRadius] times the
  /// shortest side of the box. One of the two is zero, except halfway between
  /// a spot in pixels and a relative one.
  final double radius;

  /// The part of the radius that follows the box, as a fraction of its
  /// shortest side. See [radius].
  final double relativeRadius;

  /// The position of the center of the spot inside the box.
  ///
  /// Values outside the `-1.0..1.0` range place the center outside the box.
  final AlignmentGeometry alignment;

  /// The part of the blur that does not depend on the box, in logical pixels.
  ///
  /// The blur is the standard deviation of a Gaussian: this value plus
  /// [relativeBlurRadius] times the shortest side of the box.
  final double blurRadius;

  /// The part of the blur that follows the box, as a fraction of its shortest
  /// side. See [blurRadius].
  final double relativeBlurRadius;

  /// Where the fade starts, as a fraction of the radius.
  ///
  /// The spot is fully opaque up to here.
  final double fadeStart;

  /// Where the fade ends, as a fraction of the radius.
  ///
  /// The spot is fully transparent from here, before the blur.
  final double fadeEnd;

  /// The width of the spot divided by its height.
  ///
  /// The spot becomes an ellipse with the same area: an aspect ratio of `4`
  /// makes it twice as wide and half as high. The blur is stretched with the
  /// spot, so it is wider along the long side.
  final double aspectRatio;

  /// The clockwise rotation of the spot around its center, in radians.
  ///
  /// It has no effect when the [aspectRatio] is `1`.
  final double rotation;

  /// How the spot combines with the spots below it in the same aura.
  final AuraBlend blend;

  /// Returns a copy of this spot with the given fields replaced.
  ///
  /// For a spot made with [AuraSpot.relative], replace [relativeRadius] and
  /// [relativeBlurRadius].
  AuraSpot copyWith({
    Color? color,
    double? radius,
    double? relativeRadius,
    AlignmentGeometry? alignment,
    double? blurRadius,
    double? relativeBlurRadius,
    double? fadeStart,
    double? fadeEnd,
    double? aspectRatio,
    double? rotation,
    AuraBlend? blend,
  }) {
    return AuraSpot._(
      color: color ?? this.color,
      radius: radius ?? this.radius,
      relativeRadius: relativeRadius ?? this.relativeRadius,
      alignment: alignment ?? this.alignment,
      blurRadius: blurRadius ?? this.blurRadius,
      relativeBlurRadius: relativeBlurRadius ?? this.relativeBlurRadius,
      fadeStart: fadeStart ?? this.fadeStart,
      fadeEnd: fadeEnd ?? this.fadeEnd,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      rotation: rotation ?? this.rotation,
      blend: blend ?? this.blend,
    );
  }

  /// Returns a copy of this spot with its opacity multiplied by [factor].
  ///
  /// The opacity stays between 0 and 1 for any factor.
  AuraSpot scale(double factor) {
    return copyWith(
      color: color.withValues(alpha: clampDouble(color.a * factor, 0, 1)),
    );
  }

  /// Linearly interpolates between two spots.
  ///
  /// A `null` spot is treated as a fully transparent copy of the other one,
  /// so a spot can fade in or out.
  ///
  /// The [blend] is not interpolated: it switches at the midpoint. The result
  /// is a valid spot for any [t], so curves that overshoot are safe.
  static AuraSpot? lerp(AuraSpot? a, AuraSpot? b, double t) {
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
    double positive(double a, double b) => math.max(0, lerpDouble(a, b, t)!);
    final fadeEnd = clampDouble(lerpDouble(a.fadeEnd, b.fadeEnd, t)!, 0, 1);
    return AuraSpot._(
      color: Color.lerp(a.color, b.color, t)!,
      radius: positive(a.radius, b.radius),
      relativeRadius: positive(a.relativeRadius, b.relativeRadius),
      alignment: AlignmentGeometry.lerp(a.alignment, b.alignment, t)!,
      blurRadius: positive(a.blurRadius, b.blurRadius),
      relativeBlurRadius: positive(a.relativeBlurRadius, b.relativeBlurRadius),
      fadeStart: clampDouble(
        lerpDouble(a.fadeStart, b.fadeStart, t)!,
        0,
        fadeEnd,
      ),
      fadeEnd: fadeEnd,
      // Geometric, so 1:2 and 2:1 meet at 1:1. It can never reach zero.
      aspectRatio:
          a.aspectRatio * math.pow(b.aspectRatio / a.aspectRatio, t).toDouble(),
      rotation: lerpDouble(a.rotation, b.rotation, t)!,
      blend: t < 0.5 ? a.blend : b.blend,
    );
  }

  /// Linearly interpolates between two lists of spots.
  ///
  /// Spots are matched by index. When the lists have different lengths, the
  /// extra spots fade in or out.
  static List<AuraSpot> lerpList(
    List<AuraSpot>? a,
    List<AuraSpot>? b,
    double t,
  ) {
    final from = a ?? const <AuraSpot>[];
    final to = b ?? const <AuraSpot>[];
    return [
      for (var i = 0; i < from.length || i < to.length; i++)
        lerp(
          i < from.length ? from[i] : null,
          i < to.length ? to[i] : null,
          t,
        )!,
    ];
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AuraSpot &&
        other.color == color &&
        other.radius == radius &&
        other.relativeRadius == relativeRadius &&
        other.alignment == alignment &&
        other.blurRadius == blurRadius &&
        other.relativeBlurRadius == relativeBlurRadius &&
        other.fadeStart == fadeStart &&
        other.fadeEnd == fadeEnd &&
        other.aspectRatio == aspectRatio &&
        other.rotation == rotation &&
        other.blend == blend;
  }

  @override
  int get hashCode => Object.hash(
    color,
    radius,
    relativeRadius,
    alignment,
    blurRadius,
    relativeBlurRadius,
    fadeStart,
    fadeEnd,
    aspectRatio,
    rotation,
    blend,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('color', color))
      ..add(DoubleProperty('radius', radius, defaultValue: 0.0))
      ..add(DoubleProperty('relativeRadius', relativeRadius, defaultValue: 0.0))
      ..add(DiagnosticsProperty<AlignmentGeometry>('alignment', alignment))
      ..add(DoubleProperty('blurRadius', blurRadius, defaultValue: 0.0))
      ..add(
        DoubleProperty(
          'relativeBlurRadius',
          relativeBlurRadius,
          defaultValue: 0.0,
        ),
      )
      ..add(DoubleProperty('fadeStart', fadeStart, defaultValue: 0.0))
      ..add(DoubleProperty('fadeEnd', fadeEnd, defaultValue: 1.0))
      ..add(DoubleProperty('aspectRatio', aspectRatio, defaultValue: 1.0))
      ..add(DoubleProperty('rotation', rotation, defaultValue: 0.0))
      ..add(
        EnumProperty<AuraBlend>('blend', blend, defaultValue: AuraBlend.normal),
      );
  }
}
