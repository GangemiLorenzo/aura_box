import 'dart:math' as math;

import 'package:aura_box/aura_box.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Optional: load the shader before the first frame.
  await AuraBox.precache();
  runApp(const ExampleApp());
}

const _radius = BorderRadius.all(Radius.circular(24));

const _presets = [
  ('Violet', AuraPresets.violet),
  ('Mint', AuraPresets.mint),
  ('Sunset', AuraPresets.sunset),
  ('Ember', AuraPresets.ember),
  ('Rose', AuraPresets.rose),
];

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  bool _dark = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AuraBox example',
      debugShowCheckedModeBanner: false,
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        brightness: Brightness.dark,
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Aura Box'),
          actions: [
            IconButton(
              tooltip: 'Toggle brightness',
              onPressed: () => setState(() => _dark = !_dark),
              icon: const Icon(Icons.brightness_4),
            ),
          ],
        ),
        body: const HomePage(),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: const [
            HeroSection(),
            Section(
              'Presets',
              'AuraPresets: ready-made lists of spots, sized relative to the box.',
              PresetsSection(),
            ),
            Section(
              'Implicit animation',
              'AnimatedAuraBox animates between two lists of spots. Tap it.',
              AnimatedSection(),
            ),
            Section(
              'Decoration',
              'An AnimatedContainer with an AuraDecoration. Tap it.',
              DecorationSection(),
            ),
            Section(
              'Playground',
              'Every option of a spot and of the box, live.',
              PlaygroundSection(),
            ),
          ],
        ),
      ),
    );
  }
}

class Section extends StatelessWidget {
  const Section(this.title, this.subtitle, this.child, {super.key});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.headlineSmall),
          const SizedBox(height: 4),
          Text(subtitle, style: theme.bodyMedium),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class Label extends StatelessWidget {
  const Label(this.text, {this.size = 24, super.key});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: size,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Drifting spots with a bit of grain.
class HeroSection extends StatelessWidget {
  const HeroSection({super.key});

  @override
  Widget build(BuildContext context) {
    return AuraBox(
      spots: AuraPresets.violet,
      decoration: const BoxDecoration(borderRadius: _radius),
      grain: 0.08,
      drift: const AuraDrift(amplitude: 0.35),
      child: const SizedBox(height: 320, child: Label('Aura Box', size: 48)),
    );
  }
}

class PresetsSection extends StatelessWidget {
  const PresetsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return GridView.extent(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      maxCrossAxisExtent: 260,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 0.85,
      children: [
        for (final (name, spots) in _presets)
          AuraBox(
            spots: spots,
            decoration: const BoxDecoration(
              // No preset covers its box completely.
              color: Colors.white,
              borderRadius: _radius,
            ),
            child: Label(name),
          ),
      ],
    );
  }
}

class AnimatedSection extends StatefulWidget {
  const AnimatedSection({super.key});

  @override
  State<AnimatedSection> createState() => _AnimatedSectionState();
}

class _AnimatedSectionState extends State<AnimatedSection> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final (name, spots) = _presets[_index];
    return GestureDetector(
      onTap: () => setState(() => _index = (_index + 1) % _presets.length),
      child: AnimatedAuraBox(
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOutCubic,
        spots: spots,
        decoration: const BoxDecoration(borderRadius: _radius),
        child: SizedBox(height: 240, child: Label(name, size: 32)),
      ),
    );
  }
}

class DecorationSection extends StatefulWidget {
  const DecorationSection({super.key});

  @override
  State<DecorationSection> createState() => _DecorationSectionState();
}

class _DecorationSectionState extends State<DecorationSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
          width: _expanded ? 420 : 200,
          height: 200,
          decoration: AuraDecoration(
            spots: _expanded ? AuraPresets.sunset : AuraPresets.rose,
            // The corners of iOS. Any other ShapeBorder works too.
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(_expanded ? 48 : 100),
            ),
          ),
          child: Label(_expanded ? 'Sunset' : 'Rose'),
        ),
      ),
    );
  }
}

class PlaygroundSection extends StatefulWidget {
  const PlaygroundSection({super.key});

  @override
  State<PlaygroundSection> createState() => _PlaygroundSectionState();
}

class _PlaygroundSectionState extends State<PlaygroundSection> {
  double _blur = 40;
  double _aspectRatio = 1;
  double _degrees = 0;
  double _grain = 0.1;
  bool _animateGrain = false;
  bool _drift = true;
  AuraBlend _blend = AuraBlend.normal;
  AuraColorMixing _colorMixing = AuraColorMixing.srgb;

  AuraSpot _spot(Color color, double radius, Alignment alignment) {
    return AuraSpot(
      color: color,
      radius: radius,
      alignment: alignment,
      blurRadius: _blur,
      aspectRatio: _aspectRatio,
      rotation: _degrees * math.pi / 180,
      blend: _blend,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AuraBox(
          spots: [
            _spot(Colors.cyan.shade400, 260, const Alignment(-0.6, -0.4)),
            _spot(Colors.pinkAccent, 240, const Alignment(0.6, 0.5)),
            _spot(Colors.amber, 160, const Alignment(0.2, -0.8)),
          ],
          decoration: const BoxDecoration(
            color: Color(0xFF14121F),
            borderRadius: _radius,
          ),
          colorMixing: _colorMixing,
          grain: _grain,
          animateGrain: _animateGrain,
          drift: _drift ? const AuraDrift() : null,
          child: const SizedBox(height: 280, width: double.infinity),
        ),
        const SizedBox(height: 8),
        _slider(
          'Blur ${_blur.round()}',
          (0, 150),
          _blur,
          (value) => _blur = value,
        ),
        _slider(
          'Aspect ratio ${_aspectRatio.toStringAsFixed(1)}',
          (0.2, 5),
          _aspectRatio,
          (value) => _aspectRatio = value,
        ),
        _slider(
          'Rotation ${_degrees.round()}°',
          (0, 180),
          _degrees,
          (value) => _degrees = value,
        ),
        _slider(
          'Grain ${_grain.toStringAsFixed(2)}',
          (0, 0.5),
          _grain,
          (value) => _grain = value,
        ),
        _switch(
          'Animated grain',
          _animateGrain,
          (value) => _animateGrain = value,
        ),
        _switch('Drift', _drift, (value) => _drift = value),
        _choice('Blend', AuraBlend.values, _blend, (value) => _blend = value),
        _choice(
          'Color mixing',
          AuraColorMixing.values,
          _colorMixing,
          (value) => _colorMixing = value,
        ),
      ],
    );
  }

  Widget _slider(
    String label,
    (double, double) range,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return _Control(
      label: label,
      child: Slider(
        min: range.$1,
        max: range.$2,
        value: value,
        onChanged: (value) => setState(() => onChanged(value)),
      ),
    );
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) {
    return _Control(
      label: label,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Switch(
          value: value,
          onChanged: (value) => setState(() => onChanged(value)),
        ),
      ),
    );
  }

  Widget _choice<T extends Enum>(
    String label,
    List<T> values,
    T selected,
    ValueChanged<T> onChanged,
  ) {
    return _Control(
      label: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in values)
              ChoiceChip(
                label: Text(value.name),
                selected: value == selected,
                onSelected: (_) => setState(() => onChanged(value)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 120, child: Text(label)),
        Expanded(child: child),
      ],
    );
  }
}
