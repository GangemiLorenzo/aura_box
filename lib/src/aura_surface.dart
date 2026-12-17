import 'package:aura_box/src/aura_box.dart';
import 'package:aura_box/src/aura_motion.dart';
import 'package:aura_box/src/aura_spot.dart';
import 'package:aura_box/src/rendering/aura_outline.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:aura_box/src/rendering/aura_renderer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The content of an [AuraBox].
///
/// It repaints, without a rebuild, when the [spots] or the [grain] animate.
class AuraSurface extends StatefulWidget {
  /// Creates the content of [box], painted with the given [spots] and [grain].
  const AuraSurface({
    required this.box,
    required this.spots,
    required this.grain,
    super.key,
  });

  /// The configuration. Its spots and its grain are the ones at the end of
  /// the animation.
  final AuraBox box;

  /// The spots to paint.
  final Animation<List<AuraSpot>> spots;

  /// The strength of the grain to paint.
  final Animation<double> grain;

  @override
  State<AuraSurface> createState() => _AuraSurfaceState();
}

class _AuraSurfaceState extends State<AuraSurface>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final AuraRenderer _renderer = AuraRenderer();
  late final AuraMotion _motion = AuraMotion(this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The grain only moves with the shader.
    AuraProgram.instance.addListener(_updateMotion);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void didUpdateWidget(AuraSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateMotion();
  }

  @override
  void didChangeAccessibilityFeatures() => _updateMotion();

  void _updateMotion() {
    final AuraBox(:spots, :grain, :animateGrain, :drift, :driftClock) =
        widget.box;
    // iOS does not set `disableAnimations` for its Reduce Motion setting, and
    // `MediaQueryData` has no `reduceMotion` in the oldest supported Flutter.
    final still =
        spots.isEmpty ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .reduceMotion;
    _motion.update(
      drift: still ? null : drift,
      clock: driftClock,
      animateGrain:
          !still &&
          animateGrain &&
          grain > 0 &&
          AuraProgram.instance.program != null,
    );
  }

  @override
  void dispose() {
    AuraProgram.instance.removeListener(_updateMotion);
    WidgetsBinding.instance.removeObserver(this);
    _motion.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AuraBox(:child, :decoration, :clipBehavior) = widget.box;
    final textDirection = Directionality.maybeOf(context);

    // The border goes over the spots. When it cannot be separated from the
    // decoration, the spots stay inside it.
    final background = auraBackground(decoration, textDirection: textDirection);
    final padding = decoration?.padding ?? EdgeInsets.zero;

    var content =
        child ??
        LimitedBox(
          maxWidth: 0,
          maxHeight: 0,
          child: ConstrainedBox(constraints: const BoxConstraints.expand()),
        );
    if (clipBehavior != Clip.none) {
      content = ClipPath(
        clipper: _InnerClipper(decoration, textDirection),
        clipBehavior: clipBehavior,
        child: content,
      );
    }

    content = Padding(padding: padding, child: content);

    Widget result = Stack(
      // A non-directional alignment: no Directionality ancestor needed.
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: Padding(
            padding: background == null ? padding : EdgeInsets.zero,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _AuraPainter(
                  renderer: _renderer,
                  motion: _motion,
                  box: widget.box,
                  shape: background == null ? null : decoration,
                  spots: widget.spots,
                  grain: widget.grain,
                  devicePixelRatio:
                      MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
                  textDirection: textDirection,
                ),
              ),
            ),
          ),
        ),
        content,
      ],
    );

    if (decoration != null) {
      result = DecoratedBox(
        decoration: background ?? decoration,
        child: result,
      );
    }
    return result;
  }
}

/// Clips to the area inside the border of a decoration.
class _InnerClipper extends CustomClipper<Path> {
  const _InnerClipper(this.decoration, this.textDirection);

  final Decoration? decoration;
  final TextDirection? textDirection;

  @override
  Path getClip(Size size) {
    final rect = Offset.zero & size;
    return auraInnerOutline(decoration, rect, textDirection: textDirection) ??
        (Path()..addRect(rect));
  }

  @override
  bool shouldReclip(_InnerClipper oldClipper) =>
      oldClipper.decoration != decoration ||
      oldClipper.textDirection != textDirection;
}

class _AuraPainter extends CustomPainter {
  _AuraPainter({
    required this.renderer,
    required this.motion,
    required this.box,
    required this.shape,
    required this.spots,
    required this.grain,
    required this.devicePixelRatio,
    required this.textDirection,
  }) : super(
         repaint: Listenable.merge([
           spots,
           grain,
           motion,
           AuraProgram.instance,
         ]),
       );

  final AuraRenderer renderer;
  final AuraMotion motion;
  final AuraBox box;

  /// The decoration that cuts the spots and paints its border over them.
  final Decoration? shape;
  final Animation<List<AuraSpot>> spots;
  final Animation<double> grain;
  final double devicePixelRatio;
  final TextDirection? textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = this.shape;
    renderer.paint(
      canvas,
      rect,
      spots: spots.value,
      outline: shape?.getClipPath(
        auraFillRect(
          shape,
          rect,
          textDirection: textDirection,
          devicePixelRatio: devicePixelRatio,
        ),
        textDirection ?? TextDirection.ltr,
      ),
      grain: grain.value,
      grainFrame: motion.grainFrame,
      colorMixing: box.colorMixing,
      devicePixelRatio: devicePixelRatio,
      textDirection: textDirection,
      drift: motion.drift,
      elapsed: motion.elapsed,
      driftStrength: motion.strength,
      // Every paint makes a new image, so only when it is the last one.
      cache: box.cache && !motion.isMoving && !spots.isAnimating,
    );
    if (shape != null) {
      auraPaintBorder(canvas, rect, shape, textDirection: textDirection);
    }
  }

  /// The decoration catches the taps, if there is one.
  @override
  bool hitTest(Offset position) =>
      box.decoration == null && spots.value.isNotEmpty;

  @override
  bool shouldRepaint(_AuraPainter oldDelegate) {
    return !listEquals(oldDelegate.spots.value, spots.value) ||
        oldDelegate.grain.value != grain.value ||
        oldDelegate.box.decoration != box.decoration ||
        oldDelegate.box.colorMixing != box.colorMixing ||
        oldDelegate.box.cache != box.cache ||
        oldDelegate.devicePixelRatio != devicePixelRatio ||
        oldDelegate.textDirection != textDirection;
  }
}
