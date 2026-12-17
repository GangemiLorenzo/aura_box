import 'dart:ui' as ui;

import 'package:aura_box/src/rendering/aura_program.dart';
import 'package:aura_box/src/rendering/aura_renderer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Makes a holder that is disposed at the end of the test.
  AuraProgram holder([
    AuraProgramLoader loader = ui.FragmentProgram.fromAsset,
  ]) {
    final program = AuraProgram(loader: loader);
    addTearDown(program.dispose);
    return program;
  }

  group('AuraProgram', () {
    test('has no program before loading', () {
      expect(holder().program, isNull);
    });

    test('loads the shader of the package and notifies', () async {
      final program = holder();
      var notifications = 0;
      program.addListener(() => notifications++);

      await program.ensureLoaded();

      expect(program.program, isNotNull);
      expect(notifications, 1);
    });

    test('tries the asset keys in order', () async {
      final keys = <String>[];
      final program = holder((key) {
        keys.add(key);
        if (key == AuraProgram.assetKeys.first) {
          throw Exception('Not found');
        }
        return ui.FragmentProgram.fromAsset(key);
      });

      await program.ensureLoaded();

      expect(keys, AuraProgram.assetKeys);
      expect(program.program, isNotNull);
    });

    test('loads only once', () async {
      var calls = 0;
      final program = holder((key) {
        calls++;
        return ui.FragmentProgram.fromAsset('shaders/aura.frag');
      });

      final first = program.ensureLoaded();
      final second = program.ensureLoaded();
      await first;

      expect(second, same(first));
      expect(calls, 1);
    });

    test('keeps no shader and reports the causes when loading fails', () async {
      final program = holder((key) async => throw Exception('Nothing at $key'));
      var notifications = 0;
      program.addListener(() => notifications++);
      final logs = <String?>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
      addTearDown(() => debugPrint = original);

      await program.ensureLoaded();

      expect(program.program, isNull);
      expect(notifications, 0);
      for (final key in AuraProgram.assetKeys) {
        expect(logs.single, contains('Nothing at $key'));
      }
    });

    test('tries again after a failure only when asked to', () async {
      var calls = 0;
      var online = false;
      final program = holder((key) {
        calls++;
        return online
            ? ui.FragmentProgram.fromAsset('shaders/aura.frag')
            : throw Exception('Offline');
      });
      await program.ensureLoaded();
      final failed = calls;
      online = true;

      await program.ensureLoaded();
      expect(calls, failed);
      expect(program.program, isNull);

      await program.ensureLoaded(retry: true);
      expect(calls, failed + 1);
      expect(program.program, isNotNull);

      // Nothing to retry after a success.
      await program.ensureLoaded(retry: true);
      expect(calls, failed + 1);
    });

    test('finds the position of every uniform', () async {
      final program = holder();
      expect(program.uniforms, isEmpty);

      await program.ensureLoaded();

      // Each one takes its own floats.
      expect(program.uniforms, hasLength(12));
      expect(program.uniforms.values.toSet(), hasLength(12));
      expect(
        program.uniforms['uGeom']! - program.uniforms['uColor']!,
        4 * auraSpotsPerPass,
      );
    });
  });
}
