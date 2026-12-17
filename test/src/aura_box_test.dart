import 'dart:ui' as ui;

import 'package:aura_box/aura_box.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/helpers.dart';

const _blue = Color(0xFF0000FF);
const _red = Color(0xFFFF0000);
const _transparent = Color(0x00000000);

const _spot = AuraSpot(color: _blue, radius: 20, fadeStart: 0.9);
const _child = SizedBox(width: 100, height: 100);

/// Covers the whole box with a flat color.
const _cover = AuraSpot(color: _blue, radius: 500, fadeStart: 0.9);

const _drifting = AuraBox(
  spots: [_spot],
  drift: AuraDrift(amplitude: 0.5),
  child: _child,
);

final GlobalKey _boundary = GlobalKey();

/// Runs for [duration]. A single long pump would count as a pause.
Future<void> _run(WidgetTester tester, Duration duration) async {
  const step = Duration(milliseconds: 100);
  for (var time = Duration.zero; time < duration; time += step) {
    await tester.pump(step);
  }
}

/// Paints [child] in place of the one before, which keeps its state.
Future<Pixels> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    Center(
      child: RepaintBoundary(key: _boundary, child: child),
    ),
  );
  return await capture(tester, _boundary);
}

/// Whether a tap at [position] in the box is caught by it, and not by the
/// content below.
Future<bool> _catches(WidgetTester tester, AuraBox box, Offset position) async {
  var caught = 0;
  var below = 0;
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => below++,
              ),
            ),
            GestureDetector(onTap: () => caught++, child: box),
          ],
        ),
      ),
    ),
  );
  await tester.tapAt(tester.getTopLeft(find.byType(AuraBox)) + position);
  expect(caught + below, 1);
  return caught == 1;
}

RenderObject _aura(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.byType(AuraBox),
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter != null,
    ),
  ),
);

/// Whether the aura is painted as an image.
bool _isCached(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  final context = TestRecordingPaintingContext(canvas);
  _aura(tester).paint(context, Offset.zero);
  return canvas.invocations.any(
    (call) => call.invocation.memberName == #drawImageRect,
  );
}

class _ImageProvider extends ImageProvider<_ImageProvider> {
  const _ImageProvider(this.image);

  final ui.Image image;

  @override
  Future<_ImageProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _ImageProvider key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    SynchronousFuture(ImageInfo(image: image.clone())),
  );
}

/// A subclass can paint anything, so it is not a known decoration.
class _PaddedDecoration extends BoxDecoration {
  const _PaddedDecoration() : super(color: _red);

  @override
  EdgeInsetsGeometry get padding => const EdgeInsets.all(10);
}

void main() {
  setUp(useFallback);

  group('AuraBox', () {
    test('rejects a grain out of range', () {
      expect(() => AuraBox(spots: const [], grain: -0.1), throwsAssertionError);
    });

    testWidgets('paints the spots behind the child', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const AuraBox(
          spots: [_spot],
          child: SizedBox(
            width: 100,
            height: 100,
            child: Align(
              alignment: Alignment.topLeft,
              child: ColoredBox(
                color: _red,
                child: SizedBox(width: 10, height: 10),
              ),
            ),
          ),
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(5, 5), _red);
      expectColor(pixels.at(90, 90), _transparent);
    });

    testWidgets('works without a Directionality', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: AuraBox(spots: [_spot], child: _child),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(AuraBox), findsOneWidget);
    });

    testWidgets('reads the device pixel ratio from the MediaQuery', (
      tester,
    ) async {
      final pixels = await pumpAndCapture(
        tester,
        const MediaQuery(
          data: MediaQueryData(devicePixelRatio: 2),
          child: AuraBox(spots: [_spot], child: _child),
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
    });

    testWidgets('takes the size of its child', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: AuraBox(
            spots: [_spot],
            child: SizedBox(width: 80, height: 40),
          ),
        ),
      );

      expect(tester.getSize(find.byType(AuraBox)), const Size(80, 40));
    });

    testWidgets('fills its parent without a child', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: SizedBox(
            width: 120,
            height: 60,
            child: AuraBox(spots: [_spot]),
          ),
        ),
      );

      expect(tester.getSize(find.byType(AuraBox)), const Size(120, 60));
    });

    testWidgets('collapses without a child in an unbounded parent', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              AuraBox(spots: [_spot]),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AuraBox)).height, 0);
    });

    testWidgets('does not throw with a zero or tiny size', (tester) async {
      for (final size in const [Size.zero, Size(0.5, 0.5), Size(100, 0)]) {
        await tester.pumpWidget(
          Center(
            child: AuraBox(
              spots: const [_spot],
              child: SizedBox.fromSize(size: size),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('paints the decoration behind the spots', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const AuraBox(
          spots: [_spot],
          decoration: BoxDecoration(color: _red),
          child: _child,
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(5, 5), _red);
    });

    testWidgets('cuts the spots to the border radius of the decoration', (
      tester,
    ) async {
      final pixels = await pumpAndCapture(
        tester,
        const AuraBox(
          spots: [AuraSpot(color: _blue, radius: 500, fadeStart: 0.9)],
          decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(30)),
          ),
          child: _child,
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(3, 3), _transparent);
    });

    testWidgets('cuts the spots to a circle decoration', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const AuraBox(
          spots: [AuraSpot(color: _blue, radius: 500, fadeStart: 0.9)],
          decoration: BoxDecoration(shape: BoxShape.circle),
          child: _child,
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(3, 3), _transparent);
    });

    testWidgets('insets the spots and the child by the border', (tester) async {
      final key = GlobalKey();

      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: key,
            child: AuraBox(
              spots: const [
                AuraSpot(color: _blue, radius: 500, fadeStart: 0.9),
              ],
              decoration: BoxDecoration(
                border: Border.all(color: _red, width: 10),
              ),
              child: _child,
            ),
          ),
        ),
      );
      final pixels = await capture(tester, key);

      expect(tester.getSize(find.byType(AuraBox)), const Size(120, 120));
      expectColor(pixels.at(5, 5), _red);
      expectColor(pixels.at(60, 60), _blue);
    });

    testWidgets('repaints when the spots change', (tester) async {
      await pumpAndCapture(
        tester,
        const AuraBox(spots: [_spot], child: _child),
      );
      final pixels = await pumpAndCapture(
        tester,
        const AuraBox(
          spots: [AuraSpot(color: _red, radius: 20, fadeStart: 0.9)],
          child: _child,
        ),
      );

      expectColor(pixels.at(50, 50), _red);
    });

    testWidgets('switches to the shader when it is loaded', (tester) async {
      useProgram(AuraProgram());
      final key = GlobalKey();
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: key,
            child: const AuraBox(
              spots: [AuraSpot(color: Color(0xFF808080), radius: 500)],
              grain: 1,
              child: _child,
            ),
          ),
        ),
      );
      // The first frame uses the fallback, which has no grain.
      final fallback = await capture(tester, key);

      await tester.runAsync(AuraBox.precache);
      await tester.pump();
      final shader = await capture(tester, key);

      expect(shader.difference(fallback), greaterThan(2));
    });

    group('border', () {
      const side = BorderSide(color: _red, width: 14);
      const radius = BorderRadius.all(Radius.circular(30));
      final decorations = <String, Decoration>{
        for (final width in [0.5, 1.5, 2.25, 15.0])
          'a side of $width': BoxDecoration(
            border: Border.all(color: _red, width: width),
            borderRadius: radius,
          ),
        'straight edges': BoxDecoration(
          border: Border.all(color: _red, width: 1.5),
        ),
        'different sides': const BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: _red, width: 7.5),
            bottom: BorderSide(color: _red, width: 1.5),
          ),
        ),
        for (final align in [
          BorderSide.strokeAlignInside,
          BorderSide.strokeAlignCenter,
        ])
          'a circle with a stroke at $align': BoxDecoration(
            border: Border.all(color: _red, width: 5, strokeAlign: align),
            shape: BoxShape.circle,
          ),
        for (final shape in const <ShapeBorder>[
          ContinuousRectangleBorder(side: side, borderRadius: radius),
          BeveledRectangleBorder(side: side, borderRadius: radius),
          StarBorder(side: side),
          RoundedSuperellipseBorder(side: side, borderRadius: radius),
        ]) ...{
          'a ${shape.runtimeType}': ShapeDecoration(shape: shape),
          'an AuraDecoration with a ${shape.runtimeType}': AuraDecoration(
            spots: const [],
            shape: shape,
          ),
        },
      };
      for (final MapEntry(key: name, value: decoration)
          in decorations.entries) {
        testWidgets('has no gap to the spots, with $name', (tester) async {
          final pixels = await pumpAndCapture(
            tester,
            Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox(
                width: 130,
                height: 130,
                child: AuraBox(spots: const [_cover], decoration: decoration),
              ),
            ),
          );

          final outline = decoration.getClipPath(
            const Rect.fromLTWH(0, 0, 130, 130),
            TextDirection.ltr,
          );
          var checked = 0;
          for (var y = 0; y < 130; y++) {
            for (var x = 0; x < 130; x++) {
              // Leave the smooth outer edge out.
              final around = {
                for (final dx in [-1.0, 0.5, 2.0])
                  for (final dy in [-1.0, 0.5, 2.0])
                    outline.contains(Offset(x + dx, y + dy)),
              };
              if (!around.contains(true)) {
                // No spot outside the shape.
                expect(pixels.at(x, y).b, 0, reason: '$x, $y');
              }
              if (!around.contains(false)) {
                checked++;
                expect(pixels.at(x, y).a, greaterThan(0.995), reason: '$x, $y');
              }
            }
          }
          expect(checked, greaterThan(3000));
          expectColor(pixels.at(65, 65), _blue);
        });
      }

      testWidgets('is over the spots and painted once', (tester) async {
        const translucent = BorderSide(color: Color(0x80FF0000), width: 20);
        for (final decoration in const <Decoration>[
          BoxDecoration(border: Border.fromBorderSide(translucent)),
          ShapeDecoration(shape: RoundedRectangleBorder(side: translucent)),
          AuraDecoration(
            spots: [],
            shape: RoundedRectangleBorder(side: translucent),
          ),
        ]) {
          Future<Pixels> paint(List<AuraSpot> spots) => pumpAndCapture(
            tester,
            AuraBox(spots: spots, decoration: decoration, child: _child),
          );

          expectColor((await paint([])).at(10, 70), const Color(0x80FF0000));
          expectColor(
            (await paint([_cover])).at(10, 70),
            const Color(0xFF80007F),
          );
        }
      });

      testWidgets('does not move the spots', (tester) async {
        final pixels = await pumpAndCapture(
          tester,
          const SizedBox(
            width: 100,
            height: 100,
            child: AuraBox(
              spots: [
                AuraSpot(
                  color: _blue,
                  radius: 10,
                  fadeStart: 0.9,
                  alignment: Alignment.centerLeft,
                ),
              ],
              decoration: BoxDecoration(
                border: Border(left: BorderSide(width: 2)),
              ),
            ),
          ),
        );

        // The center is at the edge of the box, under the border.
        expectColor(pixels.at(5, 50), _blue);
        expectColor(pixels.at(11, 50), _transparent);
      });
    });

    group('decoration', () {
      late ui.Image image;
      setUp(() async {
        image = await createTestImage(width: 4, height: 2);
      });
      tearDown(() {
        imageCache.clear();
        image.dispose();
      });

      const radius = BorderRadius.all(Radius.circular(30));
      const opaque = BorderSide(color: _red, width: 5);
      const gradient = LinearGradient(colors: [_blue, _red]);
      const shadows = [
        BoxShadow(color: _red, offset: Offset(4, 4), spreadRadius: 3),
      ];
      const mixed = Border(
        left: BorderSide(color: _blue, width: 7),
        bottom: BorderSide(color: _red, width: 3),
      );

      testWidgets('looks the same as in a DecoratedBox', (tester) async {
        final photo = DecorationImage(
          image: _ImageProvider(image),
          fit: BoxFit.fill,
        );
        for (final decoration in <Decoration>[
          const BoxDecoration(
            color: _blue,
            border: Border.fromBorderSide(opaque),
            borderRadius: radius,
          ),
          const BoxDecoration(
            color: _blue,
            border: Border.fromBorderSide(opaque),
            shape: BoxShape.circle,
          ),
          BoxDecoration(
            image: photo,
            border: Border.all(width: 3),
            borderRadius: radius,
          ),
          const BoxDecoration(
            gradient: gradient,
            boxShadow: shadows,
            border: mixed,
          ),
          const BoxDecoration(
            color: _red,
            backgroundBlendMode: BlendMode.difference,
            borderRadius: radius,
          ),
          const BoxDecoration(
            color: _blue,
            border: BorderDirectional(start: opaque, top: opaque),
          ),
          ShapeDecoration(
            image: photo,
            shadows: shadows,
            shape: const BeveledRectangleBorder(
              side: opaque,
              borderRadius: radius,
            ),
          ),
          const ShapeDecoration(
            color: _blue,
            shape: RoundedRectangleBorder(side: opaque, borderRadius: radius),
          ),
          const ShapeDecoration(gradient: gradient, shape: mixed),
          const AuraDecoration(
            spots: [_spot],
            color: _red,
            shadows: shadows,
            shape: CircleBorder(side: opaque),
          ),
          const FlutterLogoDecoration(),
        ]) {
          for (final textDirection in TextDirection.values) {
            Widget build(Widget child) => Directionality(
              textDirection: textDirection,
              child: Padding(
                // Smooth edges on all sides.
                padding: const EdgeInsets.all(10.25),
                child: ColoredBox(
                  color: const Color(0xFF80FF80),
                  child: SizedBox(width: 100, height: 100, child: child),
                ),
              ),
            );
            final expected = await pumpAndCapture(
              tester,
              build(DecoratedBox(decoration: decoration)),
            );
            final actual = await pumpAndCapture(
              tester,
              build(AuraBox(spots: const [], decoration: decoration)),
            );

            // The border is in its own layer, which rounds a few pixels.
            expect(
              actual.difference(expected),
              lessThan(0.01),
              reason: '$decoration $textDirection',
            );
          }
        }
      });

      testWidgets('of an unknown type is painted behind the spots', (
        tester,
      ) async {
        final pixels = await pumpAndCapture(
          tester,
          const AuraBox(
            spots: [_cover],
            decoration: _PaddedDecoration(),
            child: _child,
          ),
        );

        expect(pixels.width, 120);
        expectColor(pixels.at(5, 5), _red);
        expectColor(pixels.at(11, 11), _blue);
        expectColor(pixels.at(60, 60), _blue);
      });
    });

    testWidgets('mixes the colors in the given space', (tester) async {
      await useShader(tester);
      Future<Pixels> paint(AuraColorMixing colorMixing) => pumpAndCapture(
        tester,
        AuraBox(
          spots: const [
            _cover,
            AuraSpot(color: Color(0xFFFFFF00), radius: 50),
          ],
          colorMixing: colorMixing,
          child: _child,
        ),
      );

      final srgb = await paint(AuraColorMixing.srgb);
      final oklab = await paint(AuraColorMixing.oklab);

      expect(oklab.difference(srgb), greaterThan(2));
    });

    group('clipBehavior', () {
      const child = ColoredBox(color: _red, child: _child);
      const decoration = BoxDecoration(
        border: Border.fromBorderSide(BorderSide(width: 10)),
        borderRadius: BorderRadius.all(Radius.circular(40)),
      );

      testWidgets('does not clip the child by default', (tester) async {
        final pixels = await pumpAndCapture(
          tester,
          const AuraBox(spots: [], decoration: decoration, child: child),
        );

        expectColor(pixels.at(15, 15), _red);
      });

      testWidgets('clips the child inside the border', (tester) async {
        final pixels = await pumpAndCapture(
          tester,
          const AuraBox(
            spots: [],
            decoration: decoration,
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        );

        expectColor(pixels.at(15, 15), const Color(0xFF000000));
        expectColor(pixels.at(60, 12), _red);
        expectColor(pixels.at(60, 60), _red);
      });

      testWidgets('clips the child to the box without a shape', (tester) async {
        Widget build(Decoration? decoration) => AuraBox(
          spots: const [],
          decoration: decoration,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: 100,
            height: 100,
            child: Transform.translate(
              offset: const Offset(50, 0),
              child: child,
            ),
          ),
        );

        var pixels = await _pump(tester, build(null));
        expectColor(pixels.at(25, 50), _transparent);
        expectColor(pixels.at(98, 2), _red);

        pixels = await _pump(tester, build(const BoxDecoration()));
        expectColor(pixels.at(98, 2), _red);

        // A new shape clips again.
        pixels = await _pump(
          tester,
          build(const BoxDecoration(shape: BoxShape.circle)),
        );
        expectColor(pixels.at(98, 2), _transparent);
        expectColor(pixels.at(98, 50), _red);
      });

      testWidgets('follows the text direction', (tester) async {
        Widget build(TextDirection textDirection) => Directionality(
          textDirection: textDirection,
          child: const AuraBox(
            spots: [],
            decoration: BoxDecoration(
              borderRadius: BorderRadiusDirectional.only(
                topStart: Radius.circular(40),
              ),
            ),
            clipBehavior: Clip.hardEdge,
            child: child,
          ),
        );

        var pixels = await _pump(tester, build(TextDirection.ltr));
        expectColor(pixels.at(2, 2), _transparent);
        expectColor(pixels.at(97, 2), _red);

        pixels = await _pump(tester, build(TextDirection.rtl));
        expectColor(pixels.at(2, 2), _red);
        expectColor(pixels.at(97, 2), _transparent);
      });
    });

    group('hit testing', () {
      const corner = Offset(3, 3);
      const center = Offset(50, 50);

      testWidgets('catches every tap with spots', (tester) async {
        const box = AuraBox(spots: [_spot], child: _child);

        expect(await _catches(tester, box, corner), isTrue);
        expect(await _catches(tester, box, center), isTrue);
      });

      testWidgets('lets taps through without spots', (tester) async {
        const box = AuraBox(spots: [], child: _child);

        expect(await _catches(tester, box, center), isFalse);
      });

      testWidgets('follows the decoration', (tester) async {
        for (final decoration in const <Decoration>[
          BoxDecoration(shape: BoxShape.circle),
          ShapeDecoration(shape: CircleBorder()),
          AuraDecoration(spots: [], shape: CircleBorder()),
        ]) {
          for (final spots in const [
            [_spot],
            <AuraSpot>[],
          ]) {
            final box = AuraBox(
              spots: spots,
              decoration: decoration,
              child: _child,
            );

            expect(await _catches(tester, box, corner), isFalse);
            expect(await _catches(tester, box, center), isTrue);
          }
        }
      });
    });

    group('drift', () {
      const still = AuraBox(spots: [_spot], child: _child);

      testWidgets('moves the spots over time', (tester) async {
        final start = await _pump(tester, _drifting);
        expect(tester.hasRunningAnimations, isTrue);

        await _run(tester, const Duration(seconds: 2));

        expect(
          (await capture(tester, _boundary)).difference(start),
          greaterThan(1),
        );
      });

      testWidgets('keeps running when the widget updates', (tester) async {
        await _pump(tester, _drifting);
        await _pump(
          tester,
          const AuraBox(
            spots: [_spot],
            grain: 0.1,
            drift: AuraDrift(amplitude: 0.5),
            child: _child,
          ),
        );

        expect(tester.hasRunningAnimations, isTrue);
      });

      testWidgets('starts and stops without a jump', (tester) async {
        final before = await _pump(tester, still);
        expect((await _pump(tester, _drifting)).difference(before), 0);

        await tester.pumpFrames(_drifting, const Duration(seconds: 2));
        final moving = await _pump(tester, _drifting);
        expect(moving.difference(before), greaterThan(1));
        expect((await _pump(tester, still)).difference(moving), 0);

        await tester.pumpAndSettle();
        expect((await capture(tester, _boundary)).difference(before), 0);
      });

      testWidgets('asks for no frame when nothing can move', (tester) async {
        for (final box in const [
          still,
          AuraBox(spots: [_spot], drift: AuraDrift(amplitude: 0)),
          AuraBox(
            spots: [_spot],
            drift: AuraDrift(period: Duration.zero),
          ),
          AuraBox(spots: [], drift: AuraDrift(), grain: 1, animateGrain: true),
          AuraBox(spots: [_spot], animateGrain: true),
        ]) {
          await tester.pumpWidget(Center(child: box));
          expect(tester.binding.hasScheduledFrame, isFalse);
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox());
        }
      });

      testWidgets('is muted by a TickerMode', (tester) async {
        for (final maxFrameRate in [null, 30.0]) {
          Future<Pixels> build({required bool enabled}) => _pump(
            tester,
            TickerMode(
              enabled: enabled,
              child: AuraBox(
                spots: const [_spot],
                drift: AuraDrift(amplitude: 0.5, maxFrameRate: maxFrameRate),
                child: _child,
              ),
            ),
          );
          await build(enabled: true);
          await tester.pump(const Duration(milliseconds: 16));

          final muted = await build(enabled: false);
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
            expect(tester.binding.hasScheduledFrame, isFalse);
          }
          expect((await capture(tester, _boundary)).difference(muted), 0);

          await build(enabled: true);
          await tester.pump(const Duration(milliseconds: 16));
          // It goes on from where it was.
          expect(
            (await capture(tester, _boundary)).difference(muted),
            lessThan(0.5),
          );
          await _run(tester, const Duration(seconds: 2));
          expect(
            (await capture(tester, _boundary)).difference(muted),
            greaterThan(1),
          );
          await tester.pumpWidget(const SizedBox());
        }
      });

      testWidgets('follows the clock', (tester) async {
        final clock = ValueNotifier(Duration.zero);
        addTearDown(clock.dispose);
        final start = await _pump(
          tester,
          AuraBox(
            spots: const [_spot],
            drift: const AuraDrift(amplitude: 0.5),
            driftClock: clock,
            child: _child,
          ),
        );
        expect(tester.binding.hasScheduledFrame, isFalse);

        clock.value = const Duration(seconds: 2);
        await tester.pump();
        final later = await capture(tester, _boundary);
        expect(later.difference(start), greaterThan(1));
        expect(tester.binding.hasScheduledFrame, isFalse);

        // The clock can outlive the box.
        await tester.pumpWidget(const SizedBox());
        clock.value = const Duration(seconds: 3);
        expect(tester.takeException(), isNull);
      });

      group('with reduced motion', () {
        /// The two ways in which a platform asks for it.
        final settings = {
          'disableAnimations': const FakeAccessibilityFeatures(
            disableAnimations: true,
          ),
          'reduceMotion': const FakeAccessibilityFeatures(reduceMotion: true),
        };
        for (final MapEntry(key: name, value: features) in settings.entries) {
          testWidgets('does not move ($name)', (tester) async {
            final dispatcher = tester.platformDispatcher;
            addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
            final rest = await _pump(tester, still);
            await tester.pumpWidget(const SizedBox());
            dispatcher.accessibilityFeaturesTestValue = features;

            final reduced = await _pump(tester, _drifting);

            expect(tester.hasRunningAnimations, isFalse);
            expect(reduced.difference(rest), 0);
          });

          testWidgets('follows the setting at runtime ($name)', (tester) async {
            final dispatcher = tester.platformDispatcher;
            addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
            final rest = await _pump(tester, still);
            await tester.pumpWidget(const SizedBox());
            await _pump(tester, _drifting);
            await _run(tester, const Duration(seconds: 2));

            dispatcher.accessibilityFeaturesTestValue = features;
            await tester.pumpAndSettle();
            expect((await capture(tester, _boundary)).difference(rest), 0);

            dispatcher.clearAccessibilityFeaturesTestValue();
            await _run(tester, const Duration(seconds: 3));
            expect(tester.hasRunningAnimations, isTrue);
            expect(
              (await capture(tester, _boundary)).difference(rest),
              greaterThan(1),
            );
          });
        }

        testWidgets('does not animate the grain', (tester) async {
          await tester.pumpWidget(
            const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: AuraBox(spots: [_spot], grain: 1, animateGrain: true),
            ),
          );

          expect(tester.binding.hasScheduledFrame, isFalse);
        });
      });
    });

    testWidgets('animates the grain', (tester) async {
      await useShader(tester);
      final start = await pumpAndCapture(
        tester,
        const AuraBox(
          spots: [AuraSpot(color: Color(0xFF808080), radius: 500)],
          grain: 1,
          animateGrain: true,
          child: _child,
        ),
      );

      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 100));
      final key = find.byType(RepaintBoundary).evaluate().first.widget.key!;
      final later = await capture(tester, key as GlobalKey);

      expect(later.difference(start), greaterThan(2));
    });

    testWidgets('does not animate the grain without the shader', (
      tester,
    ) async {
      const box = AuraBox(spots: [_spot], grain: 1, animateGrain: true);

      // The shader fails to load.
      await tester.pumpWidget(box);
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await tester.binding.delayed(const Duration(milliseconds: 100));
        expect(tester.binding.hasScheduledFrame, isFalse);
      }
      await tester.pumpWidget(const SizedBox());

      // It starts as soon as the shader is there.
      useProgram(AuraProgram());
      await tester.pumpWidget(box);
      await tester.runAsync(AuraBox.precache);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump();
      await tester.binding.delayed(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    group('cache', () {
      testWidgets('is off by default', (tester) async {
        await useShader(tester);
        await tester.pumpWidget(const AuraBox(spots: [_spot]));

        expect(_isCached(tester), isFalse);
      });

      testWidgets('paints a still aura to an image', (tester) async {
        await useShader(tester);
        await tester.pumpWidget(const AuraBox(spots: [_spot], cache: true));

        expect(_isCached(tester), isTrue);
      });

      testWidgets('is ignored while something moves', (tester) async {
        await useShader(tester);
        final clock = ValueNotifier(Duration.zero);
        addTearDown(clock.dispose);
        for (final box in [
          const AuraBox(spots: [_spot], cache: true, drift: AuraDrift()),
          AuraBox(
            spots: const [_spot],
            cache: true,
            drift: const AuraDrift(),
            driftClock: clock,
          ),
          const AuraBox(
            spots: [_spot],
            cache: true,
            grain: 1,
            animateGrain: true,
          ),
        ]) {
          await tester.pumpWidget(box);
          expect(_isCached(tester), isFalse);

          // The last repaint, after the movement, makes the image.
          await tester.pumpWidget(const AuraBox(spots: [_spot], cache: true));
          await tester.pumpAndSettle();
          expect(_aura(tester).debugNeedsPaint, isFalse);
          expect(_isCached(tester), isTrue);
        }
      });
    });

    test('describes itself', () {
      final clock = ValueNotifier(Duration.zero);
      addTearDown(clock.dispose);
      List<String> describe(AuraBox box) {
        final builder = DiagnosticPropertiesBuilder();
        box.debugFillProperties(builder);
        return [
          for (final property in builder.properties)
            if (!property.isFiltered(DiagnosticLevel.info)) property.name!,
        ];
      }

      expect(describe(const AuraBox(spots: [_spot])), ['spots']);
      expect(
        describe(
          AuraBox(
            spots: const [_spot],
            decoration: const BoxDecoration(),
            clipBehavior: Clip.hardEdge,
            colorMixing: AuraColorMixing.oklab,
            grain: 0.5,
            animateGrain: true,
            drift: const AuraDrift(),
            driftClock: clock,
            cache: true,
          ),
        ),
        [
          'spots',
          'decoration',
          'clipBehavior',
          'colorMixing',
          'grain',
          'animateGrain',
          'drift',
          'driftClock',
          'cache',
        ],
      );
    });
  });
}
