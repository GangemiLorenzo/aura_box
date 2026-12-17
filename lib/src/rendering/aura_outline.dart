import 'dart:math' as math;

import 'package:aura_box/src/aura_decoration.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Returns [decoration] without its border, or `null` when its type is not
/// known.
///
/// An aura is painted between the two, and [auraPaintBorder] paints the
/// border. A subclass can paint anything, so it is not a known type.
Decoration? auraBackground(
  Decoration? decoration, {
  TextDirection? textDirection,
}) {
  return switch (decoration) {
    BoxDecoration(runtimeType: == BoxDecoration) => BoxDecoration(
      color: decoration.color,
      image: decoration.image,
      border: _HiddenBorder.of(decoration.border, textDirection),
      borderRadius: decoration.borderRadius,
      boxShadow: decoration.boxShadow,
      gradient: decoration.gradient,
      backgroundBlendMode: decoration.backgroundBlendMode,
      shape: decoration.shape,
    ),
    ShapeDecoration(runtimeType: == ShapeDecoration) => ShapeDecoration(
      color: decoration.color,
      image: decoration.image,
      gradient: decoration.gradient,
      shadows: decoration.shadows,
      shape: AuraHiddenShape(decoration.shape),
    ),
    AuraDecoration(runtimeType: == AuraDecoration) => AuraDecoration(
      spots: decoration.spots,
      color: decoration.color,
      gradient: decoration.gradient,
      shadows: decoration.shadows,
      shape: AuraHiddenShape(decoration.shape),
      grain: decoration.grain,
      colorMixing: decoration.colorMixing,
    ),
    _ => null,
  };
}

/// Paints only the border of a [decoration] known to [auraBackground].
void auraPaintBorder(
  Canvas canvas,
  Rect rect,
  Decoration decoration, {
  TextDirection? textDirection,
}) {
  switch (decoration) {
    case BoxDecoration(:final border, :final borderRadius, :final shape):
      border?.paint(
        canvas,
        rect,
        shape: shape,
        borderRadius: borderRadius?.resolve(textDirection),
        textDirection: textDirection,
      );
    case ShapeDecoration(:final shape) || AuraDecoration(:final shape):
      shape.paint(canvas, rect, textDirection: textDirection);
  }
}

/// The part of [rect] to fill under the border of a [decoration].
///
/// The outer edge of a border is smooth, and what is below shows through it.
/// Under an opaque side the fill ends a bit earlier, like in a
/// [BoxDecoration].
Rect auraFillRect(
  Decoration decoration,
  Rect rect, {
  TextDirection? textDirection,
  double devicePixelRatio = 1,
}) {
  var shape = switch (decoration) {
    BoxDecoration(:final border) => border,
    ShapeDecoration(:final shape) || AuraDecoration(:final shape) => shape,
    _ => null,
  };
  if (shape is AuraHiddenShape) {
    shape = shape.border;
  }
  final sides = switch (shape) {
    BoxBorder() => _HiddenBorder.of(shape, textDirection),
    // The other shapes can have a stroke that does not follow a smaller rect.
    OutlinedBorder(:final side, preferPaintInterior: true) =>
      Border.fromBorderSide(side),
    _ => null,
  };
  if (sides == null) {
    return rect;
  }
  double inset(BorderSide side) =>
      side.style == BorderStyle.solid && side.color.a == 1
      ? math.min(side.strokeInset / 2, 1 / devicePixelRatio)
      : 0;
  return EdgeInsets.fromLTRB(
    inset(sides.left),
    inset(sides.top),
    inset(sides.right),
    inset(sides.bottom),
  ).deflateRect(rect);
}

/// The sides of a border, not painted.
///
/// A [BoxDecoration] uses them to keep its color away from the outer edge of
/// an opaque border, where it would show through.
class _HiddenBorder extends Border {
  const _HiddenBorder({super.top, super.right, super.bottom, super.left});

  static _HiddenBorder? of(BoxBorder? border, TextDirection? textDirection) {
    switch (border) {
      case Border(:final top, :final right, :final bottom, :final left):
        return _HiddenBorder(
          top: top,
          right: right,
          bottom: bottom,
          left: left,
        );
      case BorderDirectional(
        :final top,
        :final start,
        :final end,
        :final bottom,
      ):
        final rtl = textDirection == TextDirection.rtl;
        return _HiddenBorder(
          top: top,
          right: rtl ? start : end,
          bottom: bottom,
          left: rtl ? end : start,
        );
      default:
        return null;
    }
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {}
}

/// The shape of [border], without the border itself.
///
/// It keeps the side, for the same reason as a hidden box border.
@immutable
class AuraHiddenShape extends OutlinedBorder {
  /// Hides [border].
  AuraHiddenShape(this.border)
    : super(side: border is OutlinedBorder ? border.side : BorderSide.none);

  /// The hidden border.
  final ShapeBorder border;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      border.getInnerPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      border.getOuterPath(rect, textDirection: textDirection);

  @override
  bool get preferPaintInterior => border.preferPaintInterior;

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) => border.paintInterior(canvas, rect, paint, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  AuraHiddenShape copyWith({BorderSide? side}) => this;

  @override
  AuraHiddenShape scale(double t) => AuraHiddenShape(border.scale(t));

  @override
  bool operator ==(Object other) =>
      other is AuraHiddenShape && other.border == border;

  @override
  int get hashCode => border.hashCode;
}

/// The area inside the border of a [decoration], or `null` when it is the
/// whole [rect].
///
/// The [rect] is the content of the decoration: its box without the
/// [Decoration.padding]. The result clips the child of a box.
///
/// For a [ShapeBorder] it is the [ShapeBorder.getInnerPath], which does not
/// match the border that some shapes paint, for example
/// [ContinuousRectangleBorder], [BeveledRectangleBorder] and [StarBorder].
///
/// A decoration of any type other than [BoxDecoration], [ShapeDecoration] and
/// [AuraDecoration] has no known shape, and the result is `null`.
Path? auraInnerOutline(
  Decoration? decoration,
  Rect rect, {
  TextDirection? textDirection,
}) {
  switch (decoration) {
    case BoxDecoration(shape: BoxShape.circle):
      return Path()..addOval(
        Rect.fromCircle(center: rect.center, radius: rect.shortestSide / 2),
      );
    case BoxDecoration(:final borderRadius?, :final padding):
      final insets = padding.resolve(textDirection);
      final radius = borderRadius.resolve(textDirection);
      Radius deflate(Radius outer, double x, double y) =>
          (outer - Radius.elliptical(x, y)).clamp(minimum: Radius.zero);
      return Path()..addRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: deflate(radius.topLeft, insets.left, insets.top),
          topRight: deflate(radius.topRight, insets.right, insets.top),
          bottomLeft: deflate(radius.bottomLeft, insets.left, insets.bottom),
          bottomRight: deflate(radius.bottomRight, insets.right, insets.bottom),
        ),
      );
    case ShapeDecoration(:final shape, :final padding) ||
        AuraDecoration(:final shape, :final padding):
      return shape.getInnerPath(
        padding.resolve(textDirection).inflateRect(rect),
        textDirection: textDirection,
      );
    default:
      return null;
  }
}
