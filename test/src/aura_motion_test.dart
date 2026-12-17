import 'package:aura_box/aura_box.dart';
import 'package:aura_box/src/aura_motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _drift = AuraDrift(amplitude: 1);
const _frame = Duration(milliseconds: 16);

/// The displacement of the first spot.
Alignment _position(AuraMotion motion) =>
    (motion.drift?.offsetAt(0, motion.elapsed) ?? Alignment.center) *
    motion.strength;

double _distance(Alignment a, Alignment b) =>
    Offset(a.x - b.x, a.y - b.y).distance;

void main() {
  late AuraMotion motion;
  late int repaints;

  void testMotion(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(description, (tester) async {
      repaints = 0;
      motion = AuraMotion(tester)..addListener(() => repaints++);
      await body(tester);
      motion.dispose();
    });
  }

  void update({
    AuraDrift? drift,
    ValueNotifier<Duration>? clock,
    bool animateGrain = false,
  }) => motion.update(drift: drift, clock: clock, animateGrain: animateGrain);

  ValueNotifier<Duration> createClock(Duration value) {
    final clock = ValueNotifier(value);
    addTearDown(clock.dispose);
    return clock;
  }

  /// Runs a display with the given refresh rate for [duration], and returns
  /// the number of frames that were asked for.
  Future<int> runDisplay(
    WidgetTester tester, {
    required int refreshRate,
    Duration duration = const Duration(seconds: 2),
  }) async {
    var frames = 0;
    final vsync = Duration(microseconds: 1000000 ~/ refreshRate);
    for (var time = Duration.zero; time < duration; time += vsync) {
      await tester.binding.delayed(vsync);
      if (tester.binding.hasScheduledFrame) {
        frames++;
        await tester.pump();
      }
    }
    return frames;
  }

  /// Pumps frames and expects the spot to never jump.
  Future<void> expectSmooth(WidgetTester tester, {int frames = 60}) async {
    var previous = _position(motion);
    for (var i = 0; i < frames; i++) {
      await tester.pump(_frame);
      final position = _position(motion);
      expect(_distance(position, previous), lessThan(0.06));
      previous = position;
    }
  }

  /// Runs for [duration] at 60 frames per second.
  Future<void> run(WidgetTester tester, Duration duration) =>
      runDisplay(tester, refreshRate: 60, duration: duration);

  group('AuraMotion', () {
    for (final drift in const [
      null,
      AuraDrift(amplitude: 0),
      AuraDrift(period: Duration.zero),
    ]) {
      testMotion('asks for no frame with the drift $drift', (tester) async {
        update(drift: drift);

        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(motion.isMoving, isFalse);
      });
    }

    testMotion('starts at full strength', (tester) async {
      update(drift: _drift);

      expect(motion.strength, 1);
      expect(motion.isMoving, isTrue);
      await expectSmooth(tester);
      expect(motion.elapsed, greaterThan(const Duration(milliseconds: 900)));
    });

    testMotion('eases a later drift in', (tester) async {
      update();
      update(drift: _drift);

      expect(motion.strength, 0);
      await expectSmooth(tester);
      expect(motion.strength, 1);
    });

    testMotion('eases out when the drift goes away, then rests', (
      tester,
    ) async {
      update(drift: _drift);
      await tester.pump(_frame);

      final before = _position(motion);
      update();
      expect(_position(motion), before);
      expect(motion.isMoving, isTrue);
      await expectSmooth(tester);

      expect(motion.drift, isNull);
      expect(motion.isMoving, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testMotion('turns around when the drift goes away while easing in', (
      tester,
    ) async {
      update();
      update(drift: _drift);
      await expectSmooth(tester, frames: 20);
      final strength = motion.strength;
      expect(strength, inExclusiveRange(0, 1));

      update();
      expect(motion.strength, strength);
      await expectSmooth(tester, frames: 10);
      expect(motion.strength, lessThan(strength));
      expect(await tester.pumpAndSettle(_frame), lessThan(20));
      expect(motion.drift, isNull);
    });

    testMotion('keeps the time while the drift is away', (tester) async {
      update(drift: _drift);
      await tester.pump(_frame);
      await run(tester, const Duration(seconds: 3));
      update();
      await tester.pumpAndSettle(_frame);
      final elapsed = motion.elapsed;

      await tester.pump(const Duration(minutes: 1));
      update(drift: _drift);
      expect(motion.elapsed, elapsed);
      await tester.pump(_frame);
      await tester.pump(_frame);
      expect(motion.elapsed, elapsed + _frame);
    });

    testMotion('does not jump when the period changes', (tester) async {
      update(drift: _drift);
      await tester.pump(_frame);
      await run(tester, const Duration(seconds: 5));
      final before = _position(motion);

      update(
        drift: const AuraDrift(amplitude: 1, period: Duration(seconds: 37)),
      );

      expect(_distance(_position(motion), before), lessThan(1e-4));
      await expectSmooth(tester);
    });

    for (final maxFrameRate in [null, 30.0]) {
      testMotion('goes on without a jump after a pause, with a limit of '
          '$maxFrameRate', (tester) async {
        final drift = AuraDrift(
          amplitude: 0.5,
          period: const Duration(seconds: 4),
          maxFrameRate: maxFrameRate,
        );
        update(drift: drift);
        await run(tester, const Duration(seconds: 1));

        // No frames, as in an app in the background.
        var before = _position(motion);
        await tester.pump(const Duration(milliseconds: 1500));
        expect(_distance(_position(motion), before), lessThan(0.05));

        // The same while it eases out.
        update();
        await run(tester, const Duration(milliseconds: 200));
        before = _position(motion);
        final strength = motion.strength;
        await tester.pump(const Duration(milliseconds: 1500));
        expect(_distance(_position(motion), before), lessThan(0.08));
        expect(motion.strength, closeTo(strength, 0.12));
      });
    }

    for (final ms in [110, 125, 200]) {
      testMotion('keeps the time with a slow frame every $ms ms', (
        tester,
      ) async {
        final frame = Duration(milliseconds: ms);
        update(drift: _drift);
        await tester.pump(frame);
        final before = motion.elapsed;

        for (var i = 0; i < 20; i++) {
          await tester.pump(frame);
        }
        expect(motion.elapsed - before, frame * 20);

        update();
        for (var time = 0; time < 800 + ms; time += ms) {
          await tester.pump(frame);
        }
        expect(motion.drift, isNull);
      });
    }

    for (final maxFrameRate in [1.0, 2.0, 9.0]) {
      testMotion('keeps the time with a limit of $maxFrameRate', (
        tester,
      ) async {
        update(drift: AuraDrift(maxFrameRate: maxFrameRate));

        await run(tester, const Duration(seconds: 10));

        expect(
          motion.elapsed.inMilliseconds,
          closeTo(10000, 1000 / maxFrameRate + 50),
        );
      });
    }

    testMotion('ignores an equal update', (tester) async {
      update(drift: _drift);
      final before = repaints;

      update(drift: const AuraDrift(amplitude: 1));

      expect(repaints, before);
    });

    for (final (refreshRate, limit, expected) in const [
      (120, null, 240),
      (120, 30.0, 60),
      (60, 30.0, 60),
      (90, 30.0, 60),
      // The highest rate below the limit that fits the display.
      (144, 30.0, 58),
      (60, 24.0, 40),
      (60, 60.0, 120),
      (60, 120.0, 120),
    ]) {
      testMotion('asks for ${expected ~/ 2} frames per second on a '
          '$refreshRate Hz display with a limit of $limit', (tester) async {
        update(drift: AuraDrift(maxFrameRate: limit));

        final frames = await runDisplay(tester, refreshRate: refreshRate);

        expect(frames, closeTo(expected, 2));
        expect(repaints, closeTo(expected, 2));
        // It moves at the same speed.
        expect(motion.elapsed.inMilliseconds, closeTo(2000, 60));
      });
    }

    testMotion('does not repaint more often when others ask for frames', (
      tester,
    ) async {
      update(drift: const AuraDrift(maxFrameRate: 30));
      final before = repaints;

      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 8333));
      }

      expect(repaints - before, closeTo(30, 1));
    });

    testMotion('stays below a limit that does not fit the display', (
      tester,
    ) async {
      update(drift: const AuraDrift(maxFrameRate: 60));

      await runDisplay(tester, refreshRate: 144);

      // Every third frame: every second one would be 72 per second.
      expect(repaints / 2, closeTo(48, 1));
    });

    testMotion('drops the wait when the configuration changes', (tester) async {
      update(drift: const AuraDrift(maxFrameRate: 0.1));
      await tester.pump(_frame);
      expect(tester.binding.hasScheduledFrame, isFalse);

      update(drift: const AuraDrift());

      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testMotion('changes the grain at a low rate', (tester) async {
      update(animateGrain: true);
      expect(motion.isMoving, isTrue);

      final frames = await runDisplay(tester, refreshRate: 60);

      expect(frames, closeTo(24, 1));
      expect(motion.grainFrame, closeTo(24, 1));

      // The last pattern stays.
      final grainFrame = motion.grainFrame;
      update();
      expect(motion.grainFrame, grainFrame);
      expect(motion.isMoving, isFalse);
      expect(await runDisplay(tester, refreshRate: 60), 0);
    });

    testMotion('changes the grain at its own rate during a drift', (
      tester,
    ) async {
      update(drift: _drift, animateGrain: true);

      expect(await runDisplay(tester, refreshRate: 60), closeTo(120, 1));
      expect(motion.grainFrame, closeTo(24, 1));
    });

    group('clock', () {
      testMotion('gives the time without any frame', (tester) async {
        final clock = createClock(const Duration(seconds: 1));
        update(drift: _drift, clock: clock);
        final before = repaints;

        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(motion.elapsed, const Duration(seconds: 1));
        expect(motion.isMoving, isTrue);

        clock.value = const Duration(seconds: 2);
        expect(motion.elapsed, const Duration(seconds: 2));
        expect(repaints, before + 1);
      });

      testMotion('is ignored without a drift', (tester) async {
        final clock = createClock(Duration.zero);
        update(clock: clock);
        final before = repaints;

        clock.value = const Duration(seconds: 2);

        expect(repaints, before);
        expect(motion.isMoving, isFalse);
      });

      testMotion('can be swapped', (tester) async {
        final first = createClock(const Duration(seconds: 1));
        final second = createClock(const Duration(seconds: 5));
        update(drift: _drift, clock: first);
        update(drift: _drift, clock: second);
        final before = repaints;

        first.value = const Duration(seconds: 2);
        expect(repaints, before);
        expect(motion.elapsed, const Duration(seconds: 5));
        second.value = const Duration(seconds: 6);
        expect(repaints, before + 1);
      });

      testMotion('hands its time over when it is removed', (tester) async {
        final clock = createClock(const Duration(seconds: 7));
        update(drift: _drift, clock: clock);

        update(drift: _drift);

        expect(motion.elapsed, const Duration(seconds: 7));
        await expectSmooth(tester);
      });

      testMotion('still eases, then asks for no more frames', (tester) async {
        final clock = createClock(const Duration(seconds: 1));
        update(clock: clock);
        update(drift: _drift, clock: clock);
        expect(motion.strength, 0);
        await expectSmooth(tester);
        expect(motion.strength, 1);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // The clock and the drift leave together.
        final before = _position(motion);
        update();
        expect(_position(motion), before);
        await expectSmooth(tester);
        expect(motion.drift, isNull);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    });
  });
}
