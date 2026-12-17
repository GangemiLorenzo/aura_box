import 'package:aura_box/src/aura_spot.dart';
import 'package:flutter/painting.dart';

/// Ready-made lists of spots, sized relative to their box.
///
/// ```dart
/// const AuraBox(spots: AuraPresets.violet)
/// ```
///
/// No preset covers its box completely: the background shows through at some
/// edges, and more in a box that is much longer than it is wide, or the other
/// way around. Use a decoration with a color to choose that background.
abstract final class AuraPresets {
  /// Indigo and violet, fading to lilac at the bottom.
  static const List<AuraSpot> violet = [
    AuraSpot.relative(
      color: Color(0xFFBA68C8),
      radius: 1.4,
      alignment: Alignment(0, 0.9),
      blurRadius: 0.15,
    ),
    AuraSpot.relative(
      color: Color(0xFFD1C4E9),
      radius: 1.15,
      alignment: Alignment(-1.2, 1.2),
      blurRadius: 0.15,
    ),
    AuraSpot.relative(
      color: Color(0xFF303F9F),
      radius: 1.15,
      alignment: Alignment(-0.5, -1.2),
      blurRadius: 0.15,
    ),
    AuraSpot.relative(
      color: Color(0xFFAA00FF),
      radius: 0.85,
      alignment: Alignment(1.2, -1.2),
      blurRadius: 0.17,
    ),
  ];

  /// Soft greens with a blue corner.
  static const List<AuraSpot> mint = [
    AuraSpot.relative(
      color: Color(0xFF66BB6A),
      radius: 1.7,
      alignment: Alignment.centerLeft,
      blurRadius: 0.23,
    ),
    AuraSpot.relative(
      color: Color(0xFFC8E6C9),
      radius: 0.7,
      alignment: Alignment(0.5, -0.7),
      blurRadius: 0.15,
    ),
    AuraSpot.relative(
      color: Color(0xFF2196F3),
      radius: 1,
      alignment: Alignment(0.5, 0.9),
      blurRadius: 0.2,
    ),
  ];

  /// A pink sky over an amber horizon.
  static const List<AuraSpot> sunset = [
    AuraSpot.relative(
      color: Color(0xFFE57373),
      radius: 1.2,
      alignment: Alignment(0, -0.4),
      blurRadius: 0.23,
    ),
    AuraSpot.relative(
      color: Color(0xFFFFC107),
      radius: 0.85,
      alignment: Alignment(0, 1.4),
      blurRadius: 0.09,
    ),
  ];

  /// A red and amber glow in the middle of the box.
  ///
  /// The edges are transparent in a box of any shape.
  static const List<AuraSpot> ember = [
    AuraSpot.relative(
      color: Color(0xFFFFC107),
      radius: 0.57,
      alignment: Alignment(0.1, 0.1),
      blurRadius: 0.09,
    ),
    AuraSpot.relative(
      color: Color(0xFFEF5350),
      radius: 0.51,
      alignment: Alignment(-0.1, -0.1),
      blurRadius: 0.06,
    ),
  ];

  /// Pink and burgundy over a peach bottom.
  static const List<AuraSpot> rose = [
    AuraSpot.relative(
      color: Color(0xFFD81B60),
      radius: 1.4,
      alignment: Alignment(-0.9, -0.9),
      blurRadius: 0.17,
    ),
    AuraSpot.relative(
      color: Color(0xFFFFAB91),
      radius: 0.57,
      alignment: Alignment(0, -0.9),
      blurRadius: 0.15,
    ),
    AuraSpot.relative(
      color: Color(0xFFFFB74D),
      radius: 0.85,
      alignment: Alignment(0, 0.9),
      blurRadius: 0.17,
    ),
    AuraSpot.relative(
      color: Color(0xFFFFCCBC),
      radius: 1.15,
      alignment: Alignment(-0.9, 0.9),
      blurRadius: 0.09,
    ),
    AuraSpot.relative(
      color: Color(0xFF880E4F),
      radius: 1.15,
      alignment: Alignment(1, -0.3),
      blurRadius: 0.26,
    ),
  ];
}
