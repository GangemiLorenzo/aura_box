import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:aura_box/aura_box.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:aura_box/src/rendering/aura_renderer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/helpers.dart';

const _blue = Color(0xFF0000FF);
const _red = Color(0xFFFF0000);
const _grey = Color(0xFF808080);
const _transparent = Color(0x00000000);

/// Paints with an [AuraRenderer] through a [CustomPaint].
class _Harness extends StatefulWidget {
  const _Harness({
    required this.spots,
    this.outline,
    this.grain = 0,
    this.grainFrame = 0,
    this.colorMixing = AuraColorMixing.srgb,
    this.textDirection,
    this.drift,
    this.elapsed = Duration.zero,
    this.driftStrength = 1,
    this.origin = Offset.zero,
    this.cache = false,
  });

  final List<AuraSpot> spots;
  final Path? outline;
  final double grain;
  final int grainFrame;
  final AuraColorMixing colorMixing;
  final TextDirection? textDirection;
  final AuraDrift? drift;
  final Duration elapsed;
  final double driftStrength;
  final Offset origin;
  final bool cache;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final renderer = AuraRenderer();

  @override
  void dispose() {
    renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(100, 100),
      painter: _HarnessPainter(renderer, widget),
    );
  }
}

class _HarnessPainter extends CustomPainter {
  _HarnessPainter(this.renderer, this.config);

  final AuraRenderer renderer;
  final _Harness config;

  @override
  void paint(Canvas canvas, Size size) {
    renderer.paint(
      canvas,
      config.origin & (size - config.origin as Size),
      spots: config.spots,
      outline: config.outline,
      grain: config.grain,
      grainFrame: config.grainFrame,
      colorMixing: config.colorMixing,
      textDirection: config.textDirection,
      drift: config.drift,
      elapsed: config.elapsed,
      driftStrength: config.driftStrength,
      cache: config.cache,
    );
  }

  @override
  bool shouldRepaint(_HarnessPainter oldDelegate) => true;
}

/// A disc of a flat color that covers the whole harness.
AuraSpot _flat(Color color, {AuraBlend blend = AuraBlend.normal}) =>
    AuraSpot(color: color, radius: 500, fadeStart: 0.9, blend: blend);

/// Runs [body] once with the gradient fallback and once with the shader.
void testBothPaths(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets('$description (fallback)', (tester) async {
    useFallback();
    await body(tester);
  });
  testWidgets('$description (shader)', (tester) async {
    await useShader(tester);
    await body(tester);
  });
}

void main() {
  final original = AuraProgram.instance;
  late AuraRenderer renderer;
  setUp(() => renderer = AuraRenderer());
  tearDown(() {
    renderer.dispose();
    AuraProgram.instance = original;
  });

  group('AuraRenderer', () {
    testBothPaths('paints the color of a spot at its center', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(spots: [AuraSpot(color: _blue, radius: 40)]),
      );

      expectColor(pixels.at(50, 50), _blue, tolerance: 8);
    });

    testBothPaths('fades a spot linearly to transparent', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(spots: [AuraSpot(color: _blue, radius: 40)]),
      );

      expectColor(
        pixels.at(70, 50),
        _blue.withValues(alpha: 0.5),
        tolerance: 6,
      );
      expectColor(pixels.at(95, 50), _transparent);
      expectColor(pixels.at(2, 2), _transparent);
    });

    testBothPaths('keeps a spot opaque up to the start of the fade', (
      tester,
    ) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          spots: [AuraSpot(color: _blue, radius: 40, fadeStart: 0.5)],
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(65, 50), _blue);
      expectColor(
        pixels.at(80, 50),
        _blue.withValues(alpha: 0.5),
        tolerance: 8,
      );
    });

    testBothPaths('paints a disc when the fade has no width', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          spots: [
            AuraSpot(color: _blue, radius: 40, fadeStart: 0.5, fadeEnd: 0.5),
          ],
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(65, 50), _blue);
      expectColor(pixels.at(75, 50), _transparent);
    });

    testBothPaths('blurs a spot', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          spots: [
            AuraSpot(color: _blue, radius: 30, blurRadius: 10, fadeStart: 0.99),
          ],
        ),
      );

      // The blur lowers the center and spreads past the radius. On the edge
      // of a disc the value is below one half, because the edge is curved.
      expect(pixels.at(50, 50).a, inInclusiveRange(0.85, 0.999));
      expect(pixels.at(80, 50).a, inInclusiveRange(0.35, 0.5));
      expect(pixels.at(90, 50).a, inInclusiveRange(0.02, 0.3));
    });

    testBothPaths('layers the spots in list order', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          spots: [
            AuraSpot(color: _blue, radius: 200, fadeStart: 0.9),
            AuraSpot(color: _red, radius: 20, fadeStart: 0.9),
          ],
        ),
      );

      expectColor(pixels.at(50, 50), _red);
      expectColor(pixels.at(90, 50), _blue);
    });

    testBothPaths('positions a spot with its alignment', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          spots: [
            AuraSpot(
              color: _blue,
              radius: 20,
              alignment: Alignment.bottomRight,
              fadeStart: 0.9,
            ),
          ],
        ),
      );

      expectColor(pixels.at(98, 98), _blue);
      expectColor(pixels.at(50, 50), _transparent);
    });

    testBothPaths('resolves a directional alignment', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          textDirection: TextDirection.rtl,
          spots: [
            AuraSpot(
              color: _blue,
              radius: 20,
              alignment: AlignmentDirectional.centerStart,
              fadeStart: 0.9,
            ),
          ],
        ),
      );

      expectColor(pixels.at(98, 50), _blue);
      expectColor(pixels.at(2, 50), _transparent);
    });

    testBothPaths('cuts the spots to the outline', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        _Harness(
          outline: Path()..addOval(const Rect.fromLTWH(0, 0, 100, 100)),
          spots: [_flat(_blue)],
        ),
      );

      expectColor(pixels.at(50, 50), _blue);
      expectColor(pixels.at(50, 2), _blue);
      expectColor(pixels.at(3, 3), _transparent);
    });

    testBothPaths('places the outline at the origin of the rect', (
      tester,
    ) async {
      final pixels = await pumpAndCapture(
        tester,
        _Harness(
          origin: const Offset(50, 50),
          outline: Path()..addRect(const Rect.fromLTWH(0, 0, 25, 25)),
          spots: [_flat(_blue)],
        ),
      );

      expectColor(pixels.at(60, 60), _blue);
      expectColor(pixels.at(90, 90), _transparent);
    });

    testBothPaths('paints relative to the origin of the rect', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          origin: Offset(50, 50),
          spots: [AuraSpot(color: _blue, radius: 500, fadeStart: 0.9)],
        ),
      );

      expectColor(pixels.at(75, 75), _blue);
      expectColor(pixels.at(25, 25), _transparent);
    });

    testBothPaths('moves the spots with a drift', (tester) async {
      const spots = [AuraSpot(color: _blue, radius: 30, fadeStart: 0.9)];
      final still = await pumpAndCapture(tester, const _Harness(spots: spots));
      final moved = await pumpAndCapture(
        tester,
        const _Harness(
          spots: spots,
          drift: AuraDrift(amplitude: 0.5),
          elapsed: Duration(seconds: 2),
        ),
      );

      expect(moved.difference(still), greaterThan(1));
    });

    testBothPaths('paints more spots than one pass holds', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        _Harness(
          spots: [
            for (var i = 0; i < auraSpotsPerPass * 2 + 1; i++)
              AuraSpot(
                color: i == auraSpotsPerPass * 2 ? _red : _blue,
                radius: 30,
                alignment: Alignment(i.isEven ? -0.5 : 0.5, 0),
                fadeStart: 0.9,
              ),
          ],
        ),
      );

      // The last spot is painted by the third pass, on top of the others.
      expectColor(pixels.at(25, 50), _red);
      expectColor(pixels.at(75, 50), _blue);
    });

    testBothPaths('skips invisible spots', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          spots: [
            AuraSpot(color: _transparent, radius: 40),
            AuraSpot(color: _blue, radius: 0),
          ],
        ),
      );

      expectColor(pixels.at(50, 50), _transparent);
    });

    testBothPaths('paints nothing without spots', (tester) async {
      final pixels = await pumpAndCapture(tester, const _Harness(spots: []));

      expectColor(pixels.at(50, 50), _transparent);
    });

    testWidgets('paints nothing in an empty or infinite rect', (tester) async {
      await useShader(tester);

      for (final rect in const [
        Rect.zero,
        Rect.fromLTWH(0, 0, 10, 0),
        Rect.fromLTWH(0, 0, double.infinity, 10),
      ]) {
        final canvas = TestRecordingCanvas();
        renderer.paint(canvas, rect, spots: [_flat(_blue)]);
        expect(canvas.invocations, isEmpty);
      }
    });

    testWidgets('the shader matches the fallback', (tester) async {
      const harness = _Harness(
        spots: [
          AuraSpot(
            color: _blue,
            radius: 60,
            alignment: Alignment.topLeft,
            blurRadius: 15,
          ),
          AuraSpot(
            color: _red,
            radius: 50,
            alignment: Alignment.bottomRight,
            blurRadius: 40,
            fadeStart: 0.2,
            fadeEnd: 0.8,
          ),
          AuraSpot(color: Color(0x8000FF00), radius: 30),
        ],
      );
      useFallback();
      final fallback = await pumpAndCapture(tester, harness);
      await tester.pumpWidget(const SizedBox());
      await useShader(tester);
      final shader = await pumpAndCapture(tester, harness);

      expect(shader.difference(fallback), lessThan(1.5));
    });

    testWidgets('the shader matches the fallback with any blur and shape', (
      tester,
    ) async {
      for (final sigma in [0.0, 10.0, 24.0, 30.0, 60.0]) {
        final harness = _Harness(
          spots: [
            AuraSpot(
              color: _blue,
              radius: 30,
              blurRadius: sigma,
              fadeStart: 0.5,
              aspectRatio: 2,
              rotation: 0.5,
            ),
          ],
        );
        useFallback();
        final fallback = await pumpAndCapture(tester, harness);
        await tester.pumpWidget(const SizedBox());
        await useShader(tester);
        final shader = await pumpAndCapture(tester, harness);

        expect(shader.difference(fallback), lessThan(1), reason: '$sigma');
      }
    });

    testWidgets('the grain adds noise with the shader', (tester) async {
      await useShader(tester);
      const spots = [AuraSpot(color: Color(0xFF808080), radius: 500)];
      final clean = await pumpAndCapture(tester, const _Harness(spots: spots));
      final grainy = await pumpAndCapture(
        tester,
        const _Harness(spots: spots, grain: 0.5),
      );

      expect(grainy.difference(clean), greaterThan(2));
      // The grain is noise around the same color, not a tint.
      expect(grainy.difference(clean), lessThan(40));
    });

    testWidgets('paints two auras in one frame', (tester) async {
      await useShader(tester);
      final pixels = await pumpAndCapture(
        tester,
        Stack(
          alignment: Alignment.topLeft,
          children: [
            _Harness(
              outline: Path()..addRect(const Rect.fromLTWH(0, 0, 50, 100)),
              spots: [_flat(_blue)],
            ),
            _Harness(
              outline: Path()..addRect(const Rect.fromLTWH(50, 0, 50, 100)),
              spots: [_flat(_red)],
            ),
          ],
        ),
      );

      expectColor(pixels.at(25, 50), _blue);
      expectColor(pixels.at(75, 50), _red);
    });

    testWidgets('switches to the shader when a new program is set', (
      tester,
    ) async {
      const harness = _Harness(spots: [AuraSpot(color: _blue, radius: 40)]);
      await useShader(tester);
      await pumpAndCapture(tester, harness);

      // A new program: the shaders of the previous one are disposed.
      await useShader(tester);
      final pixels = await pumpAndCapture(tester, harness);

      expectColor(pixels.at(50, 50), _blue, tolerance: 8);
    });

    group('painted area', () {
      List<Rect> drawnRects(List<AuraSpot> spots, {AuraDrift? drift}) {
        final canvas = TestRecordingCanvas();
        renderer.paint(
          canvas,
          const Rect.fromLTWH(0, 0, 100, 100),
          spots: spots,
          drift: drift,
        );
        return [
          for (final call in canvas.invocations)
            if (call.invocation.memberName == #drawRect)
              call.invocation.positionalArguments.first as Rect,
        ];
      }

      testWidgets('is only what the spots can reach', (tester) async {
        await useShader(tester);

        expect(
          drawnRects(const [AuraSpot(color: _blue, radius: 10, blurRadius: 5)]),
          [const Rect.fromLTRB(20, 20, 80, 80)],
        );
        expect(
          drawnRects(const [
            AuraSpot(color: _blue, radius: 10, alignment: Alignment.topLeft),
            AuraSpot(color: _blue, radius: 10),
          ]),
          [const Rect.fromLTRB(0, 0, 60, 60)],
        );
      });

      testWidgets('follows an ellipse', (tester) async {
        await useShader(tester);
        Rect area(double rotation) => drawnRects([
          AuraSpot(
            color: _blue,
            radius: 20,
            aspectRatio: 4,
            rotation: rotation,
          ),
        ]).single;

        expect(
          area(0),
          rectMoreOrLessEquals(const Rect.fromLTRB(10, 40, 90, 60)),
        );
        expect(
          area(math.pi / 2),
          rectMoreOrLessEquals(const Rect.fromLTRB(40, 10, 60, 90)),
        );
      });

      testWidgets('skips the spots outside of the box', (tester) async {
        await useShader(tester);
        const outside = AuraSpot(
          color: _red,
          radius: 10,
          blurRadius: 5,
          alignment: Alignment(3, 0),
        );

        expect(drawnRects(const [outside]), isEmpty);
        // They do not cause a second pass.
        expect(
          drawnRects([
            for (var i = 0; i < auraSpotsPerPass; i++) outside,
            const AuraSpot(color: _blue, radius: 10),
          ]),
          hasLength(1),
        );
      });
    });

    testBothPaths('scales a relative spot with the box', (tester) async {
      final pixels = await pumpAndCapture(
        tester,
        const _Harness(
          // A box of 50 by 100.
          origin: Offset(50, 0),
          spots: [
            AuraSpot.relative(color: _blue, radius: 0.4, fadeStart: 0.95),
          ],
        ),
      );

      expectColor(pixels.at(75, 67), _blue);
      expectColor(pixels.at(75, 73), _transparent);
    });

    testBothPaths('paints an ellipse', (tester) async {
      Future<Pixels> paint(double rotation) => pumpAndCapture(
        tester,
        _Harness(
          spots: [
            AuraSpot(
              color: _blue,
              radius: 20,
              fadeStart: 0.9,
              aspectRatio: 4,
              rotation: rotation,
            ),
          ],
        ),
      );

      final wide = await paint(0);
      expectColor(wide.at(80, 50), _blue);
      expectColor(wide.at(20, 50), _blue);
      expectColor(wide.at(50, 65), _transparent);

      // Clockwise: the long side goes from the top left to the bottom right.
      final rotated = await paint(math.pi / 4);
      expectColor(rotated.at(70, 70), _blue);
      expectColor(rotated.at(30, 30), _blue);
      expectColor(rotated.at(70, 30), _transparent);
    });

    testBothPaths('blends the spots', (tester) async {
      const below = Color(0xFF804000);
      const above = Color(0xFF404080);
      Future<Color> blend(AuraBlend blend) async {
        final pixels = await pumpAndCapture(
          tester,
          _Harness(
            spots: [
              _flat(below),
              _flat(above, blend: blend),
            ],
          ),
        );
        return pixels.at(50, 50);
      }

      expectColor(await blend(AuraBlend.normal), above);
      // 1 - (1 - a) * (1 - b)
      expectColor(await blend(AuraBlend.screen), const Color(0xFFA07080));
      // a + b
      expectColor(
        await blend(AuraBlend.plus),
        const Color(0xFFC08080),
        tolerance: 5,
      );
    });

    testBothPaths('keeps the content behind out of the blend', (tester) async {
      // Enough spots on the left to leave the last two to the canvas.
      final pixels = await pumpAndCapture(
        tester,
        ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: _Harness(
            spots: [
              for (var i = 0; i < auraSpotsPerPass; i++)
                const AuraSpot(
                  color: Color(0xFF804000),
                  radius: 50,
                  fadeStart: 0.9,
                  alignment: Alignment.centerLeft,
                ),
              _flat(const Color(0xFF404080), blend: AuraBlend.screen),
              _flat(const Color(0xFF000010), blend: AuraBlend.plus),
            ],
          ),
        ),
      );

      // Blended with the other spots, but not with the white.
      expectColor(pixels.at(10, 50), const Color(0xFFA07090), tolerance: 5);
      expectColor(pixels.at(90, 50), const Color(0xFF404090), tolerance: 5);
    });

    testWidgets('plus never goes above white', (tester) async {
      await useShader(tester);
      final pixels = await pumpAndCapture(
        tester,
        _Harness(
          spots: [
            _flat(_red),
            _flat(_red, blend: AuraBlend.plus),
            // Half covered: red would stay above one half if it had piled up.
            _flat(const Color(0x800000FF)),
          ],
        ),
      );

      expectColor(pixels.at(50, 50), const Color(0xFF7F0080));
    });

    group('OKLab', () {
      testWidgets('keeps the color of a single spot', (tester) async {
        await useShader(tester);
        for (final color in const [
          _blue,
          Color(0xFF804020),
          Color(0xFF050505),
          Color(0x80FFC107),
        ]) {
          final pixels = await pumpAndCapture(
            tester,
            _Harness(colorMixing: AuraColorMixing.oklab, spots: [_flat(color)]),
          );

          expectColor(pixels.at(50, 50), color);
        }
      });

      testWidgets('mixes blue and yellow without grey', (tester) async {
        await useShader(tester);
        Future<Color> mix(AuraColorMixing mixing) async {
          final pixels = await pumpAndCapture(
            tester,
            _Harness(
              colorMixing: mixing,
              spots: [_flat(_blue), _flat(const Color(0x80FFFF00))],
            ),
          );
          return pixels.at(50, 50);
        }

        expectColor(await mix(AuraColorMixing.srgb), const Color(0xFF80807F));
        final perceptual = await mix(AuraColorMixing.oklab);
        // The middle of the two colors in OKLab.
        expectColor(perceptual, const Color(0xFF6CABC7), tolerance: 6);
      });

      testWidgets('adds light in sRGB', (tester) async {
        await useShader(tester);
        for (final blend in [AuraBlend.screen, AuraBlend.plus]) {
          final colors = <Color>[];
          for (final mixing in AuraColorMixing.values) {
            final pixels = await pumpAndCapture(
              tester,
              _Harness(
                colorMixing: mixing,
                spots: [
                  _flat(const Color(0xFF804000)),
                  _flat(const Color(0xFF404080), blend: blend),
                ],
              ),
            );
            colors.add(pixels.at(50, 50));
          }

          expectColor(colors.last, colors.first);
        }
      });
    });

    group('grain', () {
      const spots = [AuraSpot(color: Color(0xFF808080), radius: 500)];

      testWidgets('changes with the frame', (tester) async {
        await useShader(tester);
        Future<Pixels> paint(int frame) => pumpAndCapture(
          tester,
          _Harness(spots: spots, grain: 0.5, grainFrame: frame),
        );
        final first = await paint(0);

        expect((await paint(0)).difference(first), 0);
        expect((await paint(1)).difference(first), greaterThan(2));
      });

      testWidgets('never makes a translucent color brighter than white', (
        tester,
      ) async {
        await useShader(tester);
        final pixels = await pumpAndCapture(
          tester,
          _Harness(spots: [_flat(const Color(0x80FFFFFF))], grain: 1),
        );

        for (var y = 0; y < 100; y++) {
          for (var x = 0; x < 100; x++) {
            expect(pixels.premultiplied(x, y), everyElement(lessThan(130)));
          }
        }
      });

      testWidgets('covers the spots of every pass', (tester) async {
        await useShader(tester);
        // The last pass only covers a corner.
        final many = [
          for (var i = 0; i < auraSpotsPerPass; i++) _flat(_grey),
          const AuraSpot(color: _grey, radius: 5, alignment: Alignment.topLeft),
        ];
        final clean = await pumpAndCapture(tester, _Harness(spots: many));
        final grainy = await pumpAndCapture(
          tester,
          _Harness(spots: many, grain: 0.5),
        );

        expect(grainy.difference(clean), greaterThan(2));
      });
    });

    testWidgets(
      'keeps the colors outside of sRGB',
      (tester) async {
        await useShader(tester);
        final recorder = ui.PictureRecorder();
        renderer.paint(
          Canvas(recorder),
          const Rect.fromLTWH(0, 0, 10, 10),
          spots: [
            _flat(
              const Color.from(
                alpha: 1,
                red: 0,
                green: 1,
                blue: 0,
                colorSpace: ui.ColorSpace.displayP3,
              ),
            ),
          ],
        );
        final picture = recorder.endRecording();
        final image = picture.toImageSync(
          10,
          10,
          targetFormat: ui.TargetPixelFormat.rgbaFloat32,
        );
        addTearDown(picture.dispose);
        addTearDown(image.dispose);
        final data = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawExtendedRgba128),
        );

        double channel(int index) =>
            data!.getFloat32(55 * 16 + index * 4, Endian.little);
        expect(channel(0), closeTo(-0.511, 0.01));
        expect(channel(1), closeTo(1.018, 0.01));
        expect(channel(2), closeTo(-0.311, 0.01));
      },
      // Only Impeller renders to a float image. Run it with
      // `flutter test --enable-impeller`.
      skip: !ui.ImageFilter.isShaderFilterSupported,
    );

    testWidgets('paints outside of the box only to smooth an outline', (
      tester,
    ) async {
      await useShader(tester);
      Rect painted({Path? outline, bool cache = false}) {
        final canvas = TestRecordingCanvas();
        renderer.paint(
          canvas,
          const Rect.fromLTWH(0, 0, 100, 100),
          spots: [_flat(_blue)],
          outline: outline,
          cache: cache,
        );
        final call = canvas.invocations.singleWhere(
          (call) => const {
            #drawRect,
            #drawImageRect,
          }.contains(call.invocation.memberName),
        );
        return call.invocation.positionalArguments[cache ? 2 : 0] as Rect;
      }

      const box = Rect.fromLTWH(0, 0, 100, 100);
      for (final cache in [false, true]) {
        expect(painted(cache: cache), box);
        expect(
          painted(outline: Path()..addRect(box), cache: cache),
          box.inflate(1),
        );
      }
    });

    group('cache', () {
      const spots = [
        AuraSpot(color: _blue, radius: 30, blurRadius: 8),
        AuraSpot(
          color: _red,
          radius: 20,
          blurRadius: 4,
          alignment: Alignment(0.35, 0.73),
        ),
      ];

      testWidgets('looks the same', (tester) async {
        await useShader(tester);
        final outline = Path()..addOval(const Rect.fromLTWH(0, 0, 100, 100));
        Future<Pixels> paint({required bool cache}) => pumpAndCapture(
          tester,
          _Harness(spots: spots, outline: outline, grain: 0.3, cache: cache),
        );

        final direct = await paint(cache: false);
        final cached = await paint(cache: true);

        expect(cached.difference(direct), lessThan(0.1));
        expect(cached.at(50, 50).a, greaterThan(0.5));
      });

      testWidgets('draws an image of the painted area', (tester) async {
        await useShader(tester);
        final canvas = TestRecordingCanvas();
        renderer.paint(
          canvas,
          const Rect.fromLTWH(0, 0, 100, 100),
          spots: const [AuraSpot(color: _blue, radius: 10)],
          devicePixelRatio: 2,
          cache: true,
        );

        final call = canvas.invocations.singleWhere(
          (call) => call.invocation.memberName == #drawImageRect,
        );
        expect(call.invocation.positionalArguments.sublist(1, 3), const [
          Rect.fromLTWH(0, 0, 40, 40),
          Rect.fromLTWH(80, 80, 40, 40),
        ]);
      });

      testWidgets('is skipped when the image would be too large', (
        tester,
      ) async {
        await useShader(tester);
        final canvas = TestRecordingCanvas();
        renderer.paint(
          canvas,
          const Rect.fromLTWH(0, 0, 10000, 10),
          spots: const [AuraSpot(color: _blue, radius: 10000)],
          cache: true,
        );

        final calls = canvas.invocations.map(
          (call) => call.invocation.memberName,
        );
        expect(calls, contains(#drawRect));
        expect(calls, isNot(contains(#drawImageRect)));
      });
    });

    testBothPaths('scales the drift with its strength', (tester) async {
      const spots = [AuraSpot(color: _blue, radius: 30, fadeStart: 0.9)];
      Future<Pixels> paint(double strength) => pumpAndCapture(
        tester,
        _Harness(
          spots: spots,
          drift: const AuraDrift(amplitude: 0.5),
          elapsed: const Duration(seconds: 2),
          driftStrength: strength,
        ),
      );
      final still = await pumpAndCapture(tester, const _Harness(spots: spots));

      expect((await paint(0)).difference(still), 0);
      final half = (await paint(0.5)).difference(still);
      expect(half, greaterThan(1));
      expect((await paint(1)).difference(still), greaterThan(half));
    });
  });
}
