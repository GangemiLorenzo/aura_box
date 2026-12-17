import 'package:aura_box/src/aura_box.dart';
import 'package:aura_box/src/aura_color_mixing.dart';
import 'package:aura_box/src/aura_drift.dart';
import 'package:aura_box/src/aura_spot.dart';
import 'package:aura_box/src/aura_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// An [AuraBox] that animates when its [spots], [decoration] or [grain]
/// change.
///
/// Spots are matched by index. A spot that has no match in the other list
/// fades in or out.
///
/// ```dart
/// AnimatedAuraBox(
///   duration: const Duration(milliseconds: 600),
///   curve: Curves.easeInOut,
///   spots: selected ? warmSpots : coldSpots,
///   child: const SizedBox(width: 200, height: 200),
/// )
/// ```
///
/// A [curve] that overshoots moves the spots past their target. The
/// decoration and the grain stop at their target instead.
class AnimatedAuraBox extends ImplicitlyAnimatedWidget {
  /// Creates a box that animates its aura.
  const AnimatedAuraBox({
    required this.spots,
    required super.duration,
    this.child,
    this.decoration,
    this.clipBehavior = Clip.none,
    this.colorMixing = AuraColorMixing.srgb,
    this.grain = 0,
    this.animateGrain = false,
    this.drift,
    this.driftClock,
    this.cache = false,
    super.curve,
    super.onEnd,
    super.key,
  }) : assert(grain >= 0 && grain <= 1, 'The grain must be between 0 and 1');

  /// The spots to paint, layered in list order.
  final List<AuraSpot> spots;

  /// The content painted on top of the spots.
  final Widget? child;

  /// The decoration of the box. See [AuraBox.decoration].
  ///
  /// Prefer a [ShapeDecoration] to animate between different shapes. A
  /// [BoxDecoration] cannot turn a circle into a rectangle.
  final Decoration? decoration;

  /// How to clip the [child]. See [AuraBox.clipBehavior].
  final Clip clipBehavior;

  /// The color space in which the [spots] are mixed. It is not animated. See
  /// [AuraBox.colorMixing].
  final AuraColorMixing colorMixing;

  /// The strength of the film grain. See [AuraBox.grain].
  final double grain;

  /// Whether the pattern of the grain changes over time. See
  /// [AuraBox.animateGrain].
  final bool animateGrain;

  /// A continuous movement of the spots. See [AuraBox.drift].
  ///
  /// It eases in and out on its own, not with the [duration] and the [curve].
  final AuraDrift? drift;

  /// The time of the [drift]. See [AuraBox.driftClock].
  final ValueListenable<Duration>? driftClock;

  /// Whether to reuse an image of the aura when nothing moves. See
  /// [AuraBox.cache].
  final bool cache;

  AuraBox _box(Decoration? decoration) {
    return AuraBox(
      spots: spots,
      decoration: decoration,
      clipBehavior: clipBehavior,
      colorMixing: colorMixing,
      grain: grain,
      animateGrain: animateGrain,
      drift: drift,
      driftClock: driftClock,
      cache: cache,
      child: child,
    );
  }

  @override
  ImplicitlyAnimatedWidgetState<AnimatedAuraBox> createState() =>
      _AnimatedAuraBoxState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    _box(decoration).debugFillProperties(properties);
  }
}

class _AnimatedAuraBoxState
    extends ImplicitlyAnimatedWidgetState<AnimatedAuraBox> {
  _AuraSpotsTween? _spots;
  _AuraDecorationTween? _decoration;
  _AuraGrainTween? _grain;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    // The tweens are compared by identity for a list. Keep the old list when
    // the spots are the same, or every rebuild would start the animation.
    final target = _spots?.end;
    _spots =
        visitor(
              _spots,
              listEquals(target, widget.spots) ? target : widget.spots,
              (dynamic value) =>
                  _AuraSpotsTween(begin: value as List<AuraSpot>),
            )
            as _AuraSpotsTween?;
    _decoration =
        visitor(
              _decoration,
              widget.decoration,
              (dynamic value) =>
                  _AuraDecorationTween(begin: value as Decoration),
            )
            as _AuraDecorationTween?;
    _grain =
        visitor(
              _grain,
              widget.grain,
              (dynamic value) => _AuraGrainTween(begin: value as double),
            )
            as _AuraGrainTween?;
  }

  @override
  Widget build(BuildContext context) {
    final decoration = _decoration;
    return ListenableBuilder(
      // Only a decoration that changes needs a rebuild. The aura repaints on
      // its own.
      listenable: decoration?.begin == decoration?.end
          ? kAlwaysCompleteAnimation
          : animation,
      builder: (context, _) => AuraSurface(
        box: widget._box(decoration?.evaluate(animation)),
        spots: animation.drive(_spots!),
        grain: animation.drive(_grain!),
      ),
    );
  }
}

class _AuraSpotsTween extends Tween<List<AuraSpot>> {
  _AuraSpotsTween({super.begin});

  @override
  List<AuraSpot> lerp(double t) => AuraSpot.lerpList(begin, end, t);
}

/// Does not overshoot: a [BoxShadow] with a negative blur radius is an error.
class _AuraDecorationTween extends DecorationTween {
  _AuraDecorationTween({super.begin});

  @override
  Decoration lerp(double t) => super.lerp(clampDouble(t, 0, 1));
}

/// Does not overshoot: the grain must be between 0 and 1.
class _AuraGrainTween extends Tween<double> {
  _AuraGrainTween({super.begin});

  @override
  double lerp(double t) => super.lerp(clampDouble(t, 0, 1));
}
