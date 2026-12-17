import 'package:aura_box/src/aura_color_mixing.dart';
import 'package:aura_box/src/aura_drift.dart';
import 'package:aura_box/src/aura_spot.dart';
import 'package:aura_box/src/aura_surface.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A box that paints an aura, a list of blurred [AuraSpot]s, behind its
/// [child].
///
/// ```dart
/// AuraBox(
///   spots: const [
///     AuraSpot(
///       color: Color(0xFF2196F3),
///       radius: 100,
///       alignment: Alignment.center,
///       blurRadius: 5,
///       fadeEnd: 0.5,
///     ),
///     AuraSpot(
///       color: Color(0xFFF44336),
///       radius: 150,
///       alignment: Alignment.bottomRight,
///       blurRadius: 10,
///       fadeEnd: 0.7,
///     ),
///   ],
///   decoration: BoxDecoration(
///     borderRadius: BorderRadius.circular(10),
///   ),
///   child: const SizedBox(width: 100, height: 100),
/// )
/// ```
///
/// The box takes the size of its [child]. Without a child it expands to fill
/// its parent, like a `Container`.
///
/// With a [decoration], the decoration decides which taps the box catches, so
/// a tap outside a rounded corner goes through. Without one, the box catches
/// every tap inside it, unless the [spots] are empty.
///
/// The spots are painted by a fragment shader, in one pass for every eight
/// spots. After the first eight, a change of [AuraSpot.blend] also starts a new
/// pass.
///
/// The shader loads asynchronously the first time an aura is painted, and
/// until then the spots are painted as plain gradients. Call [precache] before
/// `runApp` to skip that first fallback frame.
///
/// See also:
///
///  * `AnimatedAuraBox`, which animates changes of its spots.
///  * `AuraDecoration`, to paint an aura wherever a `Decoration` is accepted.
class AuraBox extends StatelessWidget {
  /// Creates a box that paints [spots] behind its [child].
  const AuraBox({
    required this.spots,
    this.child,
    this.decoration,
    this.clipBehavior = Clip.none,
    this.colorMixing = AuraColorMixing.srgb,
    this.grain = 0,
    this.animateGrain = false,
    this.drift,
    this.driftClock,
    this.cache = false,
    super.key,
  }) : assert(grain >= 0 && grain <= 1, 'The grain must be between 0 and 1');

  /// The spots to paint, layered in list order.
  final List<AuraSpot> spots;

  /// The content painted on top of the spots.
  final Widget? child;

  /// The decoration of the box, with its border painted over the spots.
  ///
  /// From back to front the box paints the background of the decoration, the
  /// spots, the border and the [child]. The spots fill the whole box, and they
  /// are cut to its outer shape, so they show under a translucent border, like
  /// the color of a [BoxDecoration]. The border insets only the child, like in
  /// a `Container`.
  ///
  /// This works with a [BoxDecoration], a [ShapeDecoration] and an
  /// `AuraDecoration`. Any other type, also a subclass of these, is painted
  /// behind the spots as a whole. The spots then fill the box inside its
  /// [Decoration.padding], without being cut.
  final Decoration? decoration;

  /// How to clip the [child] to the shape of the [decoration], inside its
  /// border.
  ///
  /// The spots are always cut to the shape. The child is not, like in a
  /// `Container`, because a clip has a cost.
  ///
  /// The clip of a [ShapeBorder] is its [ShapeBorder.getInnerPath]. For some
  /// shapes, such as [ContinuousRectangleBorder], [BeveledRectangleBorder] and
  /// [StarBorder], it is not exactly the inner edge of the border they paint.
  /// With a thick border, the child can then cover a part of the border or
  /// leave a gap.
  final Clip clipBehavior;

  /// The color space in which the [spots] are mixed.
  final AuraColorMixing colorMixing;

  /// The strength of the film grain over the spots, from `0.0` (none) to
  /// `1.0`.
  ///
  /// The grain needs the fragment shader. It is not painted while the shader
  /// is loading.
  final double grain;

  /// Whether the [grain] changes about 12 times per second, like in a
  /// film.
  ///
  /// It stops when the platform asks to reduce motion, like the [drift].
  /// Nothing moves without the fragment shader.
  final bool animateGrain;

  /// A continuous movement of the spots. No movement when `null`.
  ///
  /// The movement eases in when a drift is added later, and eases out when it
  /// is removed. A new period goes on from the same point of the path. A new
  /// amplitude or seed applies at once.
  ///
  /// The spots ease back to their place when the platform asks to reduce
  /// motion, see [MediaQueryData.disableAnimations] and the Reduce Motion
  /// setting of iOS.
  ///
  /// After a pause, such as a disabled [TickerMode] or an app in the
  /// background, the movement goes on from where it was.
  ///
  /// The box does not know whether it is visible. Inside a scroll view that
  /// keeps all its children, such as a [SingleChildScrollView], it keeps
  /// moving after it is scrolled away. Use a [ListView], or a [TickerMode] to
  /// stop it.
  final AuraDrift? drift;

  /// The time of the [drift], in place of the clock of the box.
  ///
  /// Use it to pause the drift, or to tie it to a scroll position, to audio or
  /// to the pointer. The spots move when the value changes, and
  /// [AuraDrift.maxFrameRate] has no effect on it. It is ignored without a
  /// [drift], and the spots stay still when the platform asks to reduce
  /// motion.
  final ValueListenable<Duration>? driftClock;

  /// Whether to paint a still aura once to an image, and reuse it.
  ///
  /// Without it, the shader runs again on every frame in which something on
  /// the screen changes. Turn it on for a large still aura behind content that
  /// moves, such as a list.
  ///
  /// The image needs memory: at least four bytes for each device pixel that
  /// the spots can reach, about 10 MB for a full phone screen. It is made
  /// again when the aura or the size of the box changes, so do not use it in a
  /// box that is resized on every frame. It has no effect while the aura
  /// moves.
  final bool cache;

  /// Loads the aura fragment shader ahead of time.
  ///
  /// Optional. Await it before `runApp` to make the very first frame use the
  /// shader instead of the gradient fallback. Never throws.
  ///
  /// When the shader could not be loaded, call it again to retry.
  static Future<void> precache() =>
      AuraProgram.instance.ensureLoaded(retry: true);

  @override
  Widget build(BuildContext context) {
    return AuraSurface(
      box: this,
      spots: kAlwaysCompleteAnimation.drive(ConstantTween(spots)),
      grain: kAlwaysCompleteAnimation.drive(ConstantTween(grain)),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<AuraSpot>('spots', spots))
      ..add(
        DiagnosticsProperty<Decoration>(
          'decoration',
          decoration,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<Clip>(
          'clipBehavior',
          clipBehavior,
          defaultValue: Clip.none,
        ),
      )
      ..add(
        EnumProperty<AuraColorMixing>(
          'colorMixing',
          colorMixing,
          defaultValue: AuraColorMixing.srgb,
        ),
      )
      ..add(DoubleProperty('grain', grain, defaultValue: 0.0))
      ..add(
        FlagProperty(
          'animateGrain',
          value: animateGrain,
          ifTrue: 'animated grain',
        ),
      )
      ..add(DiagnosticsProperty<AuraDrift>('drift', drift, defaultValue: null))
      ..add(
        DiagnosticsProperty<ValueListenable<Duration>>(
          'driftClock',
          driftClock,
          defaultValue: null,
        ),
      )
      ..add(FlagProperty('cache', value: cache, ifTrue: 'cached'));
  }
}
