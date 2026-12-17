import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Loads a fragment program from an asset key.
typedef AuraProgramLoader = Future<ui.FragmentProgram> Function(String key);

/// Loads the aura fragment program once and shares it.
///
/// Listeners are notified when the program becomes available, so painters
/// can replace the fallback rendering with the shader.
final class AuraProgram extends ChangeNotifier {
  /// Creates a program holder that loads with [loader].
  ///
  /// Use [instance] in production code.
  @visibleForTesting
  AuraProgram({this.loader = ui.FragmentProgram.fromAsset});

  /// The program holder shared by every aura in the app.
  static AuraProgram instance = AuraProgram();

  /// The asset keys of the shader, in lookup order.
  ///
  /// The first key resolves when `aura_box` is a dependency. The second
  /// resolves inside the package itself, for example in its own tests.
  static const List<String> assetKeys = [
    'packages/aura_box/shaders/aura.frag',
    'shaders/aura.frag',
  ];

  /// Loads the program from an asset key.
  final AuraProgramLoader loader;

  Future<void>? _loading;
  bool _failed = false;

  /// The loaded program, or `null` while loading or after a failed load.
  ui.FragmentProgram? get program => _program;
  ui.FragmentProgram? _program;

  /// The position of the first float of each uniform of [program], for
  /// [ui.FragmentShader.setFloat].
  ///
  /// The names are looked up once here. Binding the uniforms by name takes
  /// longer than everything else in a paint, and an animated decoration makes
  /// a new painter on every frame.
  Map<String, int> get uniforms => _uniforms;
  Map<String, int> _uniforms = const {};

  /// Starts loading the program if needed.
  ///
  /// The returned future completes when the load has finished, whether it
  /// succeeded or not. It never throws: when the shader cannot be loaded,
  /// [program] stays `null` and auras keep the fallback rendering.
  ///
  /// A failed load is final, so that an aura does not try again on every
  /// paint. Set [retry] to try again.
  Future<void> ensureLoaded({bool retry = false}) {
    if (retry && _failed) {
      _failed = false;
      _loading = null;
    }
    return _loading ??= _load();
  }

  Future<void> _load() async {
    final errors = <String>[];
    for (final key in assetKeys) {
      try {
        final program = await loader(key);
        final shader = program.fragmentShader();
        // It throws when the asset is another shader with the same name.
        _uniforms = {
          for (final name in _uniformNames)
            name: shader.getUniformFloat(name).shaderIndex,
        };
        shader.dispose();
        _program = program;
        break;
      } on Object catch (error) {
        errors.add('  $key: $error');
      }
    }
    if (_program != null) {
      notifyListeners();
      return;
    }
    _failed = true;
    debugPrint(
      'aura_box: the fragment shader could not be loaded. '
      'Using the gradient fallback.\n${errors.join('\n')}',
    );
  }
}

const List<String> _uniformNames = [
  'uCount',
  'uGrain',
  'uGrainOffset',
  'uPixelRatio',
  'uRange',
  'uOklab',
  'uPlain',
  'uColor',
  'uGeom',
  'uCircle',
  'uSigma',
  'uBlend',
];
