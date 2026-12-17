import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A slow, continuous movement applied to every spot of an `AuraBox`.
///
/// Each spot wanders around its own alignment on a smooth path. The path is
/// different for each spot and fully determined by the spot index and the
/// [seed], so the same configuration always produces the same motion.
@immutable
class AuraDrift with Diagnosticable {
  /// Creates a drift.
  const AuraDrift({
    this.amplitude = 0.2,
    this.period = const Duration(seconds: 12),
    this.seed = 0,
    this.maxFrameRate,
  }) : assert(amplitude >= 0, 'The amplitude must not be negative'),
       assert(
         maxFrameRate == null || maxFrameRate > 0,
         'The frame rate must be positive',
       );

  /// How far a spot moves away from its alignment, in alignment units.
  ///
  /// An amplitude of `1.0` is half the size of the box.
  final double amplitude;

  /// The time a spot takes to complete one loop, on average.
  ///
  /// Each spot runs slightly faster or slower than this, so the spots never
  /// move in lockstep.
  final Duration period;

  /// Selects a different set of paths. Any integer is valid.
  final int seed;

  /// The highest number of times per second the aura is repainted while it
  /// moves. The display rate when `null`.
  ///
  /// The movement is slow, so `30` usually looks the same as the display rate
  /// and saves battery, above all on 90 and 120 Hz displays.
  final double? maxFrameRate;

  /// Whether this drift never moves a spot.
  @internal
  bool get isStill => amplitude == 0 || period <= Duration.zero;

  /// The displacement of the spot at [index] after [elapsed] time.
  ///
  /// The result is in alignment units. Add it to the alignment of the spot.
  Alignment offsetAt(int index, Duration elapsed) {
    if (isStill) {
      return Alignment.center;
    }
    final turns = elapsed.inMicroseconds / period.inMicroseconds;
    final angle = 2 * math.pi * turns;
    final phaseX = _unit(index, 0) * 2 * math.pi;
    final phaseY = _unit(index, 1) * 2 * math.pi;
    final speedX = 0.7 + 0.6 * _unit(index, 2);
    final speedY = 0.7 + 0.6 * _unit(index, 3);
    return Alignment(
      amplitude * math.sin(angle * speedX + phaseX),
      amplitude * math.cos(angle * speedY + phaseY),
    );
  }

  /// A repeatable pseudo-random value in `0.0..1.0`.
  double _unit(int index, int channel) {
    // A large seed, such as a timestamp, would swallow the index and the
    // channel. A prime keeps round numbers apart.
    final x =
        math.sin(index * 12.9898 + channel * 78.233 + seed % 9973 * 37.719) *
        43758.5453;
    return x - x.floorToDouble();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AuraDrift &&
        other.amplitude == amplitude &&
        other.period == period &&
        other.seed == seed &&
        other.maxFrameRate == maxFrameRate;
  }

  @override
  int get hashCode => Object.hash(amplitude, period, seed, maxFrameRate);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('amplitude', amplitude))
      ..add(DiagnosticsProperty<Duration>('period', period))
      ..add(IntProperty('seed', seed, defaultValue: 0))
      ..add(DoubleProperty('maxFrameRate', maxFrameRate, defaultValue: null));
  }
}
