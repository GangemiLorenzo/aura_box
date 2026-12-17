import 'package:aura_box/aura_box.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/helpers.dart';

const _blue = Color(0xFF0000FF);
const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _transparent = Color(0x00000000);

const _rounded = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(30)),
);
const _side = BorderSide(color: _green, width: 10);

const _spot = AuraSpot(color: _blue, radius: 20, fadeStart: 0.9);

Widget _box(Decoration decoration) {
  return DecoratedBox(
    decoration: decoration,
    child: const SizedBox(width: 100, height: 100),
  );
}

void main() {
  setUp(useFallback);

  group('AuraDecoration', () {
    test('rejects a grain out of range', () {
      expect(
        () => AuraDecoration(spots: const [], grain: 1.5),
        throwsAssertionError,
      );
    });

    test('is complex', () {
      expect(const AuraDecoration(spots: []).isComplex, isTrue);
    });

    test('has the padding of its border', () {
      expect(const AuraDecoration(spots: []).padding, EdgeInsets.zero);
      expect(
        const AuraDecoration(
          spots: [],
          shape: CircleBorder(side: _side),
        ).padding,
        const EdgeInsets.all(10),
      );
    });

    group('scale', () {
      const decoration = AuraDecoration(
        spots: [_spot],
        color: _red,
        gradient: LinearGradient(colors: [_red, _blue]),
        shadows: [BoxShadow(blurRadius: 10)],
        shape: RoundedRectangleBorder(
          side: _side,
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        grain: 0.4,
        colorMixing: AuraColorMixing.oklab,
      );

      test('multiplies every value', () {
        final scaled = decoration.scale(0.5);

        expect(scaled.spots.single.color.a, closeTo(0.5, 0.01));
        expect(scaled.color!.a, closeTo(0.5, 0.01));
        expect(scaled.gradient!.colors.first.a, closeTo(0.5, 0.01));
        expect(scaled.shadows!.single.blurRadius, 5);
        expect(
          scaled.shape,
          RoundedRectangleBorder(
            side: _side.scale(0.5),
            borderRadius: const BorderRadius.all(Radius.circular(5)),
          ),
        );
        expect(scaled.grain, 0.2);
        expect(scaled.colorMixing, AuraColorMixing.oklab);
      });

      test('keeps the values valid for any factor', () {
        expect(decoration.scale(5).grain, 1);
        expect(decoration.scale(5).color!.a, 1);
        expect(decoration.scale(-1), decoration.scale(0));
      });
    });

    group('lerp', () {
      const a = AuraDecoration(
        spots: [_spot],
        color: _red,
        shadows: [BoxShadow(blurRadius: 10)],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      );
      const b = AuraDecoration(
        spots: [AuraSpot(color: _green, radius: 40)],
        color: _blue,
        gradient: LinearGradient(colors: [_red, _blue]),
        shape: _rounded,
        grain: 1,
        colorMixing: AuraColorMixing.oklab,
      );

      test('returns the ends untouched', () {
        expect(AuraDecoration.lerp(a, a, 0.5), same(a));
        expect(AuraDecoration.lerp(null, null, 0.5), isNull);
        expect(AuraDecoration.lerp(a, b, 0), same(a));
        expect(AuraDecoration.lerp(a, b, 1), same(b));
      });

      test('interpolates every field', () {
        final middle = AuraDecoration.lerp(a, b, 0.5)!;

        expect(middle.spots.single.radius, 30);
        expect(middle.color, Color.lerp(_red, _blue, 0.5));
        expect(middle.gradient!.colors.first.a, closeTo(0.5, 0.01));
        expect(middle.shadows!.single.blurRadius, 5);
        expect(
          middle.shape,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
        );
        expect(middle.grain, 0.5);
      });

      test('switches the color mixing at the midpoint', () {
        expect(
          AuraDecoration.lerp(a, b, 0.4)!.colorMixing,
          AuraColorMixing.srgb,
        );
        expect(
          AuraDecoration.lerp(a, b, 0.6)!.colorMixing,
          AuraColorMixing.oklab,
        );
      });

      test('morphs between different shapes', () {
        const circle = AuraDecoration(spots: [_spot], shape: CircleBorder());
        const rect = Rect.fromLTWH(0, 0, 100, 100);

        final path = AuraDecoration.lerp(
          const AuraDecoration(spots: [_spot]),
          circle,
          0.5,
        )!.getClipPath(rect, TextDirection.ltr);

        // Between the corner of the square and the one of the circle.
        expect(path.contains(const Offset(1, 1)), isFalse);
        expect(path.contains(const Offset(12, 12)), isTrue);
      });

      test('only the spots overshoot', () {
        final over = AuraDecoration.lerp(a, b, 1.2)!;
        final under = AuraDecoration.lerp(b, a, 1.2)!;

        expect(over.spots.single.radius, closeTo(44, 1e-9));
        expect(over.shape, b.shape);
        expect(over.grain, 1);
        expect(under.grain, 0);
        expect(under.shape, a.shape);
      });

      test('fades in from null and out to null', () {
        expect(AuraDecoration.lerp(null, a, 0.25), a.scale(0.25));
        expect(AuraDecoration.lerp(a, null, 0.25), a.scale(0.75));
      });

      test('works through lerpFrom and lerpTo', () {
        expect(b.lerpFrom(a, 0.5), AuraDecoration.lerp(a, b, 0.5));
        expect(a.lerpTo(b, 0.5), AuraDecoration.lerp(a, b, 0.5));
      });

      test('works through Decoration.lerp', () {
        expect(Decoration.lerp(a, b, 0.5), AuraDecoration.lerp(a, b, 0.5));
        expect(Decoration.lerp(null, a, 0.25), a.scale(0.25));
        expect(Decoration.lerp(a, null, 0.25), a.scale(0.75));
      });

      test('cross-fades with a decoration of another type', () {
        const other = BoxDecoration(color: _green);

        // No direct interpolation: Decoration.lerp fades the first one out,
        // then the second one in.
        expect(a.lerpFrom(other, 0.5), isNull);
        expect(a.lerpTo(other, 0.5), isNull);
        expect(Decoration.lerp(a, other, 0.2), a.scale(1 - 0.2 * 2));
        expect(Decoration.lerp(other, a, 0.8), a.scale((0.8 - 0.5) * 2));
      });
    });

    test('getClipPath is the outer path of the shape', () {
      const rect = Rect.fromLTWH(0, 0, 100, 50);
      Path clip(ShapeBorder shape) => AuraDecoration(
        spots: const [],
        shape: shape,
      ).getClipPath(rect, TextDirection.ltr);

      expect(
        clip(const RoundedRectangleBorder()).contains(const Offset(1, 1)),
        isTrue,
      );
      expect(clip(_rounded).contains(const Offset(1, 1)), isFalse);
      expect(clip(_rounded).contains(const Offset(50, 25)), isTrue);
      // The border is inside the shape.
      expect(
        clip(const CircleBorder(side: _side)).getBounds(),
        const Rect.fromLTWH(25, 0, 50, 50),
      );
    });

    test('hitTest follows the shape', () {
      const decoration = AuraDecoration(spots: [], shape: CircleBorder());
      const size = Size(100, 100);

      expect(decoration.hitTest(size, const Offset(50, 50)), isTrue);
      expect(decoration.hitTest(size, const Offset(2, 2)), isFalse);

      const directional = AuraDecoration(
        spots: [],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadiusDirectional.only(
            topStart: Radius.circular(30),
          ),
        ),
      );
      bool hitsLeft(TextDirection textDirection) => directional.hitTest(
        size,
        const Offset(2, 2),
        textDirection: textDirection,
      );
      expect(hitsLeft(TextDirection.ltr), isFalse);
      expect(hitsLeft(TextDirection.rtl), isTrue);
    });

    test('supports value equality', () {
      AuraDecoration build({
        List<AuraSpot> spots = const [_spot],
        Color? color = _red,
        Gradient? gradient,
        List<BoxShadow>? shadows,
        ShapeBorder shape = const RoundedRectangleBorder(),
        double grain = 0,
        AuraColorMixing colorMixing = AuraColorMixing.srgb,
      }) => AuraDecoration(
        spots: spots,
        color: color,
        gradient: gradient,
        shadows: shadows,
        shape: shape,
        grain: grain,
        colorMixing: colorMixing,
      );
      final decoration = build(shadows: const [BoxShadow()]);
      // The lists are compared by content, not by identity.
      final same = build(
        spots: [_spot.copyWith()],
        shadows: [const BoxShadow()],
      );

      expect(decoration, same);
      expect(decoration.hashCode, same.hashCode);
      expect(decoration == decoration, isTrue);
      for (final other in [
        build(spots: const []),
        build(color: null),
        build(gradient: const LinearGradient(colors: [_red, _blue])),
        build(shadows: const [BoxShadow()]),
        build(shape: const CircleBorder()),
        build(grain: 0.1),
        build(colorMixing: AuraColorMixing.oklab),
      ]) {
        expect(other, isNot(build()));
      }
      expect(build(), isNot(const BoxDecoration(color: _red)));
    });

    test('describes itself', () {
      final builder = DiagnosticPropertiesBuilder();

      const AuraDecoration(spots: [_spot]).debugFillProperties(builder);

      expect(builder.properties.map((property) => property.name), [
        'spots',
        'color',
        'gradient',
        'shadows',
        'shape',
        'grain',
        'colorMixing',
      ]);
    });

    testWidgets('paints the spots over the color', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        _box(const AuraDecoration(spots: [_spot], color: _red)),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(2, 2), _red);
    });

    testWidgets('paints without a color', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        _box(const AuraDecoration(spots: [_spot])),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(2, 2), _transparent);
    });

    testWidgets('cuts the color to a circle', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        _box(
          const AuraDecoration(
            spots: [_spot],
            color: _red,
            shape: CircleBorder(),
          ),
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(50, 5), _red);
      expectColor(pixels.at(3, 3), _transparent);
    });

    testWidgets('cuts the color to a rounded shape', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        _box(
          const AuraDecoration(spots: [_spot], color: _red, shape: _rounded),
        ),
      );

      expectColor(pixels.at(50, 2), _red);
      expectColor(pixels.at(3, 3), _transparent);
    });

    testWidgets('paints a gradient over the color and under the spots', (
      tester,
    ) async {
      final pixels = await pumpAndCapture(
        tester,
        _box(
          const AuraDecoration(
            spots: [_spot],
            color: _red,
            gradient: LinearGradient(
              colors: [_transparent, _green],
              stops: [0.5, 0.5],
            ),
          ),
        ),
      );

      expectColor(pixels.at(5, 50), _red);
      expectColor(pixels.at(95, 50), _green);
      expectColor(pixels.at(50, 50), _blue);
    });

    for (final (name, shape) in const [
      ('rounded', _rounded),
      // Not painted directly, but with a path.
      (
        'beveled',
        BeveledRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
      ),
    ]) {
      testWidgets('paints the shadows of a $name shape', (tester) async {
        final pixels = await pumpAndCapture(
          tester,
          Padding(
            padding: const EdgeInsets.all(20),
            child: _box(
              AuraDecoration(
                spots: const [],
                color: _red,
                shadows: const [
                  BoxShadow(color: _green, offset: Offset(0, 10)),
                  BoxShadow(color: _blue, spreadRadius: 5),
                ],
                shape: shape,
              ),
            ),
          ),
        );

        expectColor(pixels.at(70, 70), _red);
        expectColor(pixels.at(70, 127), _green);
        expectColor(pixels.at(70, 17), _blue);
        expectColor(pixels.at(18, 18), _transparent);
      });
    }

    testWidgets('paints the border over the spots, without a gap', (
      tester,
    ) async {
      for (final shape in const <OutlinedBorder>[
        RoundedRectangleBorder(
          side: _side,
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
        RoundedSuperellipseBorder(
          side: _side,
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
        CircleBorder(side: _side),
      ]) {
        final pixels = await pumpAndCapture(
          tester,
          _box(
            AuraDecoration(
              spots: const [
                AuraSpot(color: _blue, radius: 500, fadeStart: 0.9),
              ],
              shape: shape,
            ),
          ),
        );

        expectColor(pixels.at(50, 50), _blue);
        expectColor(pixels.at(50, 5), _green);
        expectColor(pixels.at(1, 1), _transparent);
        final inside = shape.getInnerPath(const Rect.fromLTWH(4, 4, 92, 92));
        for (var y = 0; y < 100; y++) {
          for (var x = 0; x < 100; x++) {
            if (inside.contains(Offset(x + 0.5, y + 0.5))) {
              expect(pixels.at(x, y).a, 1, reason: '$shape at $x, $y');
            }
          }
        }
      }
    });

    // A spot that covers the box has the same edges as a color in Flutter.
    group('has the edges of a plain color', () {
      const cover = AuraSpot(color: _blue, radius: 900, fadeStart: 0.9);
      const radius = BorderRadius.all(Radius.circular(30));
      const opaque = Color(0xFFFF0000);
      const translucent = Color(0x80FF0000);

      Future<void> expectSame(
        WidgetTester tester,
        Widget actual,
        Decoration expected, {
        TextDirection textDirection = TextDirection.ltr,
      }) async {
        // Like the captured image.
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final offset in [0.0, 0.4]) {
          Future<Pixels> paint(Widget child) => pumpAndCapture(
            tester,
            Directionality(
              textDirection: textDirection,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Padding(
                  padding: EdgeInsets.all(10 + offset),
                  child: SizedBox(width: 100, height: 100, child: child),
                ),
              ),
            ),
          );

          final pixels = await paint(actual);
          expect(
            pixels.maxDifference(
              await paint(DecoratedBox(decoration: expected)),
            ),
            // Skia smooths a clip in steps of a quarter pixel in tests.
            lessThanOrEqualTo(26),
            reason: '$expected at $offset',
          );
        }
      }

      for (final MapEntry(key: name, value: border) in <String, BoxBorder?>{
        'no border': null,
        for (final width in [1.0, 1.5, 8.0]) ...{
          'an opaque side of $width': Border.all(color: opaque, width: width),
          'a translucent side of $width': Border.all(
            color: translucent,
            width: width,
          ),
        },
        'a centered side': Border.all(
          color: opaque,
          width: 8,
          strokeAlign: BorderSide.strokeAlignCenter,
        ),
      }.entries) {
        testWidgets('in an AuraBox with $name', (tester) async {
          for (final borderRadius in [null, radius]) {
            await expectSame(
              tester,
              AuraBox(
                spots: const [cover],
                decoration: BoxDecoration(
                  border: border,
                  borderRadius: borderRadius,
                ),
              ),
              BoxDecoration(
                color: _blue,
                border: border,
                borderRadius: borderRadius,
              ),
            );
          }
        });
      }

      testWidgets('in an AuraBox with one opaque side', (tester) async {
        const border = BorderDirectional(
          start: BorderSide(color: opaque, width: 2),
        );
        for (final textDirection in TextDirection.values) {
          await expectSame(
            tester,
            const AuraBox(
              spots: [cover],
              decoration: BoxDecoration(border: border),
            ),
            const BoxDecoration(color: _blue, border: border),
            textDirection: textDirection,
          );
        }
      });

      for (final side in const [
        BorderSide.none,
        BorderSide(color: opaque),
        BorderSide(color: opaque, width: 8),
        BorderSide(color: translucent, width: 8),
      ]) {
        for (final shape in [
          RoundedRectangleBorder(side: side, borderRadius: radius),
          CircleBorder(side: side),
          StadiumBorder(side: side),
          BeveledRectangleBorder(side: side, borderRadius: radius),
          Border.fromBorderSide(side),
        ]) {
          final name =
              '${shape.runtimeType} and a side of ${side.width} '
              'with opacity ${side.color.a.toStringAsFixed(1)} ${side.style}';
          testWidgets('with a $name', (tester) async {
            final expected = shape is Border
                ? BoxDecoration(color: _blue, border: shape)
                : ShapeDecoration(color: _blue, shape: shape);

            await expectSame(
              tester,
              DecoratedBox(
                decoration: AuraDecoration(spots: const [cover], shape: shape),
              ),
              expected,
            );
            await expectSame(
              tester,
              DecoratedBox(
                decoration: AuraDecoration(
                  spots: const [],
                  color: _blue,
                  shape: shape,
                ),
              ),
              expected,
            );
            await expectSame(
              tester,
              AuraBox(
                spots: const [cover],
                decoration: ShapeDecoration(shape: shape),
              ),
              expected,
            );
          });
        }
      }
    });

    testWidgets('mixes the colors in the given space', (tester) async {
      await useShader(tester);
      Future<Pixels> paint(AuraColorMixing colorMixing) => pumpAndCapture(
        tester,
        _box(
          AuraDecoration(
            spots: const [
              AuraSpot(color: _blue, radius: 500, fadeStart: 0.9),
              AuraSpot(color: Color(0xFFFFFF00), radius: 50),
            ],
            colorMixing: colorMixing,
          ),
        ),
      );

      final srgb = await paint(AuraColorMixing.srgb);
      final oklab = await paint(AuraColorMixing.oklab);

      expect(oklab.difference(srgb), greaterThan(2));
    });

    testWidgets('insets the child of a Container by the border', (
      tester,
    ) async {
      await tester.pumpWidget(
        Center(
          child: Container(
            decoration: const AuraDecoration(
              spots: [_spot],
              shape: CircleBorder(side: _side),
            ),
            child: const SizedBox(width: 50, height: 50),
          ),
        ),
      );

      expect(tester.getSize(find.byType(Container)), const Size(70, 70));
    });

    testWidgets('paints at the offset of the box', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        Padding(
          padding: const EdgeInsets.only(left: 100),
          child: _box(const AuraDecoration(spots: [_spot])),
        ),
      );

      expectColor(pixels.at(150, 50), _blue);
      expectColor(pixels.at(50, 50), _transparent);
    });

    testWidgets('animates inside an AnimatedContainer', (tester) async {
      Widget build(Color color) {
        return AnimatedContainer(
          duration: const Duration(seconds: 1),
          width: 100,
          height: 100,
          decoration: AuraDecoration(
            spots: [AuraSpot(color: color, radius: 500, fadeStart: 0.9)],
          ),
        );
      }

      await pumpAndCapture(tester, build(_blue));
      final key = find.byType(RepaintBoundary).evaluate().first.widget.key!;
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(key: key, child: build(_red)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final pixels = await capture(tester, key as GlobalKey);

      expectColor(pixels.at(50, 50), Color.lerp(_blue, _red, 0.5)!);
    });

    testWidgets('repaints when the shader becomes available', (tester) async {
      useProgram(AuraProgram());
      var changes = 0;
      final painter = const AuraDecoration(
        spots: [_spot],
      ).createBoxPainter(() => changes++);

      await tester.runAsync(AuraProgram.instance.ensureLoaded);
      expect(changes, 1);

      painter.dispose();
      AuraProgram.instance.notifyListeners();
      expect(changes, 1);
    });

    test('creates a painter without a change callback', () {
      const AuraDecoration(spots: [_spot]).createBoxPainter().dispose();
    });
  });
}
