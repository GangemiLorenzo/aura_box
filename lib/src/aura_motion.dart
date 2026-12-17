import 'dart:async';

import 'package:aura_box/src/aura_drift.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Moves one aura: it runs the time of the drift, eases the drift in and out,
/// and changes the pattern of the grain.
///
/// It asks for a frame only while something moves, and not more often than
/// [AuraDrift.maxFrameRate]. Listeners are notified when the aura must be
/// repainted.
class AuraMotion extends ChangeNotifier {
  /// Creates a motion at rest. Nothing moves before the first [update].
  AuraMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  /// The time the drift takes to reach its full strength, or to stop.
  static const Duration easeDuration = Duration(milliseconds: 800);

  /// The highest number of grain patterns per second.
  ///
  /// A pattern changes with a frame, so a limited frame rate can lower it.
  static const double grainFrameRate = 12;

  static const Duration _normalInterval = Duration(microseconds: 16667);
  static const Duration _shortestPause = Duration(milliseconds: 250);

  late final Ticker _ticker;

  /// Runs between two frames when the frame rate is limited.
  Timer? _wait;

  /// The time of the last tick, or `null` when nothing moved before.
  Duration? _last;

  (AuraDrift?, ValueListenable<Duration>?, bool)? _config;
  bool _drifting = false;
  bool _animateGrain = false;
  ValueListenable<Duration>? _clock;
  Duration _time = Duration.zero;
  double _progress = 0;
  Duration _lastGrain = Duration.zero;

  /// The drift to paint. It is still there while it eases out.
  AuraDrift? get drift => _drift;
  AuraDrift? _drift;

  /// The time to paint the [drift] at.
  Duration get elapsed => _clock?.value ?? _time;

  /// The strength of the [drift], from `0.0` to `1.0`.
  double get strength => Curves.easeInOut.transform(_progress);

  /// The number of the current grain pattern.
  int get grainFrame => _grainFrame;
  int _grainFrame = 0;

  /// Whether the next frames can be different from this one.
  bool get isMoving => _drift != null || _animateGrain;

  /// Sets what moves.
  ///
  /// The first call applies at once. Later, a [drift] that appears or goes
  /// away eases in or out. The [clock] replaces the time of the drift.
  void update({
    required AuraDrift? drift,
    required ValueListenable<Duration>? clock,
    required bool animateGrain,
  }) {
    final target = drift == null || drift.isStill ? null : drift;
    final config = (target, clock, animateGrain);
    if (config == _config) {
      return;
    }
    if (_config == null && target != null) {
      _progress = 1;
    }
    _config = config;

    if (clock != _clock) {
      // Without a clock, go on from where it was.
      _time = elapsed;
      _clock?.removeListener(_handleClock);
      clock?.addListener(_handleClock);
      _clock = clock;
    }
    final old = _drift;
    if (target != null && old != null) {
      // The same point of the path in the new period.
      _time *= target.period.inMicroseconds / old.period.inMicroseconds;
    }
    _drifting = target != null;
    _drift = target ?? (_progress > 0 ? old : null);
    _animateGrain = animateGrain;

    _wait?.cancel();
    if (_frameRate == 0) {
      _stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
    notifyListeners();
  }

  /// The highest number of frames per second needed now.
  double get _frameRate {
    final drift = _drift;
    final easing = _progress != (_drifting ? 1 : 0);
    if (drift != null && (_clock == null || easing)) {
      return drift.maxFrameRate ?? double.infinity;
    }
    return _animateGrain ? grainFrameRate : 0;
  }

  void _handleClock() {
    if (_drift != null) {
      notifyListeners();
    }
  }

  void _tick(Duration sinceStart) {
    // The time of the ticker starts again after every wait.
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final last = _last;
    var delta = last == null ? sinceStart : now - last;
    if (last != null && !_isDue(delta, _frameRate)) {
      return;
    }
    _last = now;
    // After a pause, go on from where it was. A pause is a muted ticker, an
    // app in the background, or a very slow frame.
    final interval = _interval(_frameRate);
    if (delta > _shortestPause && delta > interval * 2) {
      delta = interval > _normalInterval ? interval : _normalInterval;
    }
    if (_drift != null) {
      final step = delta.inMicroseconds / easeDuration.inMicroseconds;
      _time += delta;
      _progress = clampDouble(_progress + (_drifting ? step : -step), 0, 1);
      if (!_drifting && _progress == 0) {
        _drift = null;
      }
    }
    if (_animateGrain && _isDue(now - _lastGrain, grainFrameRate)) {
      _lastGrain = now;
      _grainFrame++;
    }

    if (_frameRate == 0) {
      _stop();
    } else {
      // An active ticker asks for a frame at every vsync. Ask a bit early
      // instead, to not miss the vsync at the end of the interval.
      final wait = _interval(_frameRate) - const Duration(milliseconds: 4);
      if (wait > Duration.zero) {
        _ticker.stop();
        _wait = Timer(wait, _ticker.start);
      }
    }
    notifyListeners();
  }

  void _stop() {
    _ticker.stop();
    _last = null;
  }

  static Duration _interval(double frameRate) => Duration(
    microseconds: (Duration.microsecondsPerSecond / frameRate).round(),
  );

  /// Whether the next frame is due. A vsync can come a little early.
  static bool _isDue(Duration elapsed, double frameRate) =>
      elapsed >= _interval(frameRate) - const Duration(milliseconds: 1);

  @override
  void dispose() {
    _wait?.cancel();
    _clock?.removeListener(_handleClock);
    _ticker.dispose();
    super.dispose();
  }
}
