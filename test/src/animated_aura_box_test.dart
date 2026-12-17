import 'package:aura_box/aura_box.dart';
import 'package:aura_box/src/aura_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/helpers.dart';

const _blue = Color(0xFF0000FF);
const _red = Color(0xFFFF0000);
const _duration = Duration(seconds: 1);
const _half = Duration(milliseconds: 500);
const _child = SizedBox(width: 100, height: 100);

/// Pumps an [AnimatedAuraBox] with a new list of spots.
Future<void> _pump(
  WidgetTester tester, {
  List<AuraSpot>? spots,
  double radius = 50,
  Color color = _blue,
  Decoration? decoration,
  double grain = 0,
  Duration duration = _duration,
  Curve curve = Curves.linear,
  AuraDrift? drift,
  bool cache = false,
  VoidCallback? onEnd,
  Duration elapsed = Duration.zero,
}) {
  return tester.pumpWidget(
    Center(
      child: AnimatedAuraBox(
        spots: spots ?? [AuraSpot(color: color, radius: radius)],
        duration: duration,
        curve: curve,
        decoration: decoration,
        grain: grain,
        drift: drift,
        cache: cache,
        onEnd: onEnd,
        child: _child,
      ),
    ),
    duration: elapsed,
  );
}

AuraSurface _surface(WidgetTester tester) =>
    tester.widget(find.byType(AuraSurface));

List<AuraSpot> _spots(WidgetTester tester) => _surface(tester).spots.value;

RenderCustomPaint _aura(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.byType(AuraSurface),
    matching: find.byType(CustomPaint),
  ),
);

void main() {
  setUp(useFallback);

  group('AnimatedAuraBox', () {
    test('rejects a grain out of range', () {
      expect(
        () => AnimatedAuraBox(spots: const [], duration: _duration, grain: 2),
        throwsAssertionError,
      );
    });

    testWidgets('passes its values on', (tester) async {
      const spots = [AuraSpot(color: _blue, radius: 50)];
      const drift = AuraDrift();
      final clock = ValueNotifier(Duration.zero);
      addTearDown(clock.dispose);

      await tester.pumpWidget(
        Center(
          child: AnimatedAuraBox(
            spots: spots,
            duration: _duration,
            clipBehavior: Clip.hardEdge,
            colorMixing: AuraColorMixing.oklab,
            grain: 0.3,
            animateGrain: true,
            drift: drift,
            driftClock: clock,
            cache: true,
            child: _child,
          ),
        ),
      );

      expect(_spots(tester), spots);
      expect(_surface(tester).grain.value, 0.3);
      final box = _surface(tester).box;
      expect(box.spots, spots);
      expect(box.decoration, isNull);
      expect(box.clipBehavior, Clip.hardEdge);
      expect(box.colorMixing, AuraColorMixing.oklab);
      expect(box.grain, 0.3);
      expect(box.animateGrain, isTrue);
      expect(box.drift, drift);
      expect(box.driftClock, clock);
      expect(box.cache, isTrue);
      expect(box.child, _child);
    });

    testWidgets('animates the spots, the decoration and the grain', (
      tester,
    ) async {
      var ended = 0;
      await _pump(
        tester,
        decoration: const BoxDecoration(borderRadius: BorderRadius.zero),
      );
      await _pump(
        tester,
        color: _red,
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        grain: 1,
        onEnd: () => ended++,
      );
      await tester.pump(_half);

      expect(_spots(tester).single.color, Color.lerp(_blue, _red, 0.5));
      expect(
        _surface(tester).box.decoration,
        const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      );
      expect(_surface(tester).grain.value, 0.5);

      await tester.pumpAndSettle();

      expect(_spots(tester).single.color, _red);
      expect(_surface(tester).grain.value, 1);
      expect(ended, 1);
    });

    testWidgets('fades a new spot in', (tester) async {
      const first = AuraSpot(color: _blue, radius: 50);
      const second = AuraSpot(color: _red, radius: 30);

      await _pump(tester, spots: const [first]);
      await _pump(tester, spots: const [first, second]);
      await tester.pump(_half);

      expect(_spots(tester), hasLength(2));
      expect(_spots(tester)[1].color.a, closeTo(0.5, 0.01));
    });

    testWidgets('animates the pixels', (tester) async {
      final key = GlobalKey();
      Future<Pixels> paint(Color color, Duration elapsed) async {
        await tester.pumpWidget(
          Center(
            child: RepaintBoundary(
              key: key,
              child: AnimatedAuraBox(
                duration: _duration,
                spots: [AuraSpot(color: color, radius: 500, fadeStart: 0.9)],
                child: _child,
              ),
            ),
          ),
        );
        await tester.pump(elapsed);
        return await capture(tester, key);
      }

      expectColor((await paint(_blue, _half)).at(50, 50), _blue);
      expectColor(
        (await paint(_red, _half)).at(50, 50),
        Color.lerp(_blue, _red, 0.5)!,
      );
      expectColor((await paint(_red, _half)).at(50, 50), _red);
    });

    testWidgets('does nothing when it is rebuilt with equal spots', (
      tester,
    ) async {
      var ended = 0;
      await _pump(tester, onEnd: () => ended++);

      await _pump(tester, onEnd: () => ended++);

      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpAndSettle();
      expect(ended, 0);
    });

    testWidgets('finishes on time when the parent rebuilds on every frame', (
      tester,
    ) async {
      var ended = 0;
      await _pump(tester);

      for (var ms = 0; ms <= 1020; ms += 20) {
        await _pump(
          tester,
          radius: 100,
          onEnd: () => ended++,
          elapsed: const Duration(milliseconds: 20),
        );
        expect(
          _spots(tester).single.radius,
          closeTo(ms < 1000 ? 50 + ms / 20 : 100, 0.01),
        );
      }

      expect(ended, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('turns around from where it is', (tester) async {
      await _pump(tester);
      await _pump(tester, radius: 100);
      await tester.pump(_half);

      await _pump(tester);
      expect(_spots(tester).single.radius, 75);
      await tester.pumpAndSettle();
      expect(_spots(tester).single.radius, 50);
    });

    testWidgets('repaints without a rebuild when only the aura animates', (
      tester,
    ) async {
      const decoration = BoxDecoration(color: _red);
      await _pump(tester, decoration: decoration);
      await _pump(tester, radius: 100, grain: 1, decoration: decoration);
      final painter = _aura(tester).painter;

      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(_aura(tester).painter, same(painter));
        expect(_spots(tester).single.radius, closeTo(55 + i * 5, 0.01));
      }

      // A decoration can change the layout.
      await _pump(tester, decoration: const BoxDecoration(color: _blue));
      final before = _aura(tester).painter;
      await tester.pump(const Duration(milliseconds: 100));
      expect(_aura(tester).painter, isNot(same(before)));
    });

    for (final (name, curve) in const [
      ('easeOutBack', Curves.easeOutBack),
      ('easeInBack', Curves.easeInBack),
      ('elasticOut', Curves.elasticOut),
      ('elasticInOut', Curves.elasticInOut),
    ]) {
      testWidgets('works with $name on every value', (tester) async {
        const ends = [
          (
            spots: [
              AuraSpot(
                color: _blue,
                radius: 40,
                blurRadius: 40,
                aspectRatio: 4,
              ),
              AuraSpot(color: Color(0xFFFFFFFF), radius: 10),
            ],
            decorations: <Decoration>[
              BoxDecoration(
                boxShadow: [BoxShadow(blurRadius: 20)],
                borderRadius: BorderRadius.all(Radius.circular(20)),
              ),
              ShapeDecoration(
                shape: CircleBorder(side: BorderSide(width: 8)),
                shadows: [BoxShadow(blurRadius: 20)],
              ),
              AuraDecoration(
                spots: [AuraSpot(color: _red, radius: 9, blurRadius: 9)],
                color: _blue,
                shadows: [BoxShadow(blurRadius: 20)],
                shape: StadiumBorder(side: BorderSide(width: 8)),
                grain: 0.2,
              ),
            ],
            grain: 1.0,
          ),
          (
            spots: [
              AuraSpot(color: _red, radius: 0, fadeStart: 0.2, fadeEnd: 0.9),
            ],
            decorations: <Decoration>[
              BoxDecoration(),
              ShapeDecoration(shape: RoundedRectangleBorder()),
              AuraDecoration(
                spots: [],
                gradient: LinearGradient(colors: [_red, _blue]),
              ),
            ],
            grain: 0.0,
          ),
        ];
        for (var kind = 0; kind < 3; kind++) {
          for (final i in [0, 1, 0]) {
            await _pump(
              tester,
              spots: ends[i].spots,
              decoration: ends[i].decorations[kind],
              grain: ends[i].grain,
              curve: curve,
            );
            await tester.pumpAndSettle(const Duration(milliseconds: 20));
            expect(tester.takeException(), isNull);
          }
        }
      });
    }

    testWidgets('moves the spots past the target with an overshoot', (
      tester,
    ) async {
      await _pump(tester, curve: Curves.easeOutBack);
      await _pump(tester, radius: 100, curve: Curves.easeOutBack);
      await tester.pump(const Duration(milliseconds: 600));

      expect(_spots(tester).single.radius, greaterThan(100));
    });

    testWidgets('drifts in with the first spots and out with the last', (
      tester,
    ) async {
      const drift = AuraDrift();
      await _pump(tester, spots: const [], drift: drift);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await _pump(tester, drift: drift);
      await tester.pump(_duration);
      await tester.pump(_duration);
      expect(tester.hasRunningAnimations, isTrue);

      await _pump(tester, spots: const [], drift: drift);
      await tester.pumpAndSettle();
      expect(_spots(tester), isEmpty);
    });

    testWidgets('makes an image only when the animation has finished', (
      tester,
    ) async {
      await useShader(tester);
      bool isCached() {
        final canvas = TestRecordingCanvas();
        _aura(tester).paint(TestRecordingPaintingContext(canvas), Offset.zero);
        return canvas.invocations.any(
          (call) => call.invocation.memberName == #drawImageRect,
        );
      }

      await _pump(tester, cache: true);
      expect(isCached(), isTrue);

      await _pump(tester, radius: 100, cache: true);
      await tester.pump(_half);
      expect(isCached(), isFalse);

      await tester.pumpAndSettle();
      expect(_aura(tester).debugNeedsPaint, isFalse);
      expect(isCached(), isTrue);
    });

    test('describes itself', () {
      final builder = DiagnosticPropertiesBuilder();

      const AnimatedAuraBox(
        spots: [AuraSpot(color: _blue, radius: 50)],
        duration: _duration,
        grain: 0.5,
      ).debugFillProperties(builder);

      expect(
        [
          for (final property in builder.properties)
            if (!property.isFiltered(DiagnosticLevel.info)) property.name,
        ],
        ['duration', 'spots', 'grain'],
      );
    });
  });
}
