import 'package:aura_box/aura_box.dart';
import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/helpers.dart';

void main() {
  final original = AuraProgram.instance;
  tearDown(() => AuraProgram.instance = original);

  testWidgets('AuraPresets look the same at any size', (tester) async {
    await useShader(tester);
    for (final spots in const [
      AuraPresets.violet,
      AuraPresets.mint,
      AuraPresets.sunset,
      AuraPresets.ember,
      AuraPresets.rose,
    ]) {
      Future<Pixels> paint(Size size) => pumpAndCapture(
        tester,
        ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: AuraBox(
            spots: spots,
            child: SizedBox.fromSize(size: size),
          ),
        ),
      );
      final small = await paint(const Size(60, 90));
      final large = await paint(const Size(300, 450));

      for (final (x, y) in const [(30, 45), (5, 5), (50, 20), (10, 80)]) {
        expectColor(large.at(x * 5 + 2, y * 5 + 2), small.at(x, y));
      }
    }
  });
}
