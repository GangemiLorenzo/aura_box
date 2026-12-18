# Aura Box

[![pub package][pub_badge]][pub_link]
[![style: very good analysis][very_good_analysis_badge]][very_good_analysis_link]
[![License: MIT][license_badge]][license_link]

![AuraBox preview: five boxes filled with blurred radial gradient spots](https://raw.githubusercontent.com/GangemiLorenzo/aura_box/main/doc/aura_box_preview.png)

Flutter widget for aura-style backgrounds. Compose multiple blurred radial
gradient spots inside a box to create soft, glowing, mesh-like gradients.

- **One shader pass** for up to 8 spots. No blur filters and no layer per spot.
- **Animatable.** Spots are plain data with `lerp`. Use `AnimatedAuraBox`, an
  `AnimatedContainer` with an `AuraDecoration`, or your own controller.
- **Sizes that follow the box.** Give a spot in logical pixels, or relative to
  the box. A few presets are included.
- **Any shape.** Works with every `ShapeBorder`, also as a `Decoration`.
- **Optional drift and film grain**, still or animated.
- **No dependencies** besides Flutter.

It has been tested on macOS, the iOS simulator, the Android emulator and the
web (CanvasKit and skwasm). It has not been tested yet on physical phones, on
Windows, on Linux, or on a wide-gamut display.

[pub_badge]: https://img.shields.io/pub/v/aura_box.svg
[pub_link]: https://pub.dev/packages/aura_box
[license_badge]: https://img.shields.io/badge/license-MIT-blue.svg
[license_link]: https://opensource.org/licenses/MIT
[very_good_analysis_badge]: https://img.shields.io/badge/style-very_good_analysis-B22C89.svg
[very_good_analysis_link]: https://pub.dev/packages/very_good_analysis

## Installation

Add the package with the Flutter CLI:

```sh
flutter pub add aura_box
```

Or add it to your `pubspec.yaml` manually:

```yaml
dependencies:
  aura_box: ^2.0.0
```

Then import it:

```dart
import 'package:aura_box/aura_box.dart';
```

Version 2 needs Flutter 3.44 or newer. Coming from 1.x? See
[Migrating from 1.x](#migrating-from-1x).

## Usage

Wrap any widget in an `AuraBox` and give it a list of `AuraSpot`s:

```dart
AuraBox(
  spots: const [
    // A blue spot in the center.
    AuraSpot(
      color: Colors.blue,
      radius: 100,
      alignment: Alignment.center,
      blurRadius: 5,
      fadeEnd: 0.5,
    ),
    // A red spot in the bottom right corner.
    AuraSpot(
      color: Colors.red,
      radius: 150,
      alignment: Alignment.bottomRight,
      blurRadius: 10,
      fadeEnd: 0.7,
    ),
  ],
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(10),
  ),
  child: const SizedBox(height: 100, width: 100),
)
```

The box takes the size of its child. Without a child it fills its parent, so
it also works as a page background:

```dart
Stack(
  children: [
    const Positioned.fill(child: AuraBox(spots: spots)),
    content,
  ],
)
```

### Presets

`AuraPresets` has five lists of spots: `violet`, `mint`, `sunset`, `ember` and
`rose`.

```dart
const AuraBox(
  spots: AuraPresets.violet,
  decoration: BoxDecoration(color: Colors.white),
)
```

No preset covers its box completely, not even a square one. The background shows
through at some edges, and more in a wide or tall box, because the sizes follow
the shortest side. Set a color in the `decoration` to choose that background.

### Size and position of a spot

The sizes of an `AuraSpot` are in logical pixels. With `AuraSpot.relative` they
are fractions of the shortest side of the box, and the aura looks the same in a
small and in a large box:

```dart
const AuraSpot.relative(
  color: Colors.blue,
  radius: 0.5, // reaches the two nearest edges from the center
  blurRadius: 0.1,
)
```

The `alignment` places the center of the spot. Values outside the `-1.0..1.0`
range place it outside the box, for a glow that enters from an edge. See the
[Alignment class](https://api.flutter.dev/flutter/painting/Alignment-class.html).

### Shape of a spot

A spot is opaque up to `fadeStart` and transparent from `fadeEnd`. Both are
fractions of the radius. The blur comes on top.

An `aspectRatio` other than `1` makes an ellipse with the same area, and
`rotation` turns it clockwise, in radians. The blur stretches with the spot.

```dart
const AuraSpot(
  color: Colors.blue,
  radius: 100,
  blurRadius: 20,
  fadeStart: 0.2,
  fadeEnd: 0.9,
  aspectRatio: 4, // twice as wide, half as high
  rotation: 0.5,
)
```

### Mixing colors

By default a spot covers the spots below it. Use `blend` to add light instead:
`AuraBlend.screen`, or the stronger `AuraBlend.plus`. It applies to the spots of
the same aura, not to the content behind it.

`colorMixing` sets the color space of the transitions. `AuraColorMixing.oklab`
keeps the transition between opposite colors, such as blue and yellow, from
turning grey.

```dart
AuraBox(
  colorMixing: AuraColorMixing.oklab,
  spots: const [
    AuraSpot(color: Colors.blue, radius: 200),
    AuraSpot(color: Colors.yellow, radius: 150, alignment: Alignment.topRight),
    AuraSpot(color: Colors.white, radius: 50, blend: AuraBlend.screen),
  ],
)
```

Only spots with a normal blend are mixed in OKLab. With more than 8 spots, the
groups of 8 are mixed with each other in sRGB.

### Decoration and shape

The box paints the background of the `decoration`, then the spots, then the border
of the decoration, then the child. The spots fill the whole box, are cut to its
outer shape, and show under a translucent border. The border insets only the
child:

```dart
AuraBox(
  spots: spots,
  decoration: ShapeDecoration(
    color: Colors.black,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(32),
      side: const BorderSide(color: Colors.white24),
    ),
  ),
  clipBehavior: Clip.antiAlias, // clips the child too
  child: content,
)
```

This works with a `BoxDecoration`, a `ShapeDecoration` and an `AuraDecoration`.
Any other type, also a subclass of these, is painted as a whole behind the spots.
The spots then fill the area inside its padding and are not cut.

The child is clipped only when you set a `clipBehavior`.

**Taps.** With a decoration, its shape decides what the box catches: a tap
outside a rounded corner goes through. Without one, the box catches every tap
inside it, unless the list of spots is empty.

### Use it as a decoration

`AuraDecoration` paints an aura wherever Flutter accepts a `Decoration`. It is
modelled on `ShapeDecoration`: a color, a gradient, shadows, and any
`ShapeBorder`, whose side is the border. Two aura decorations interpolate, so
an `AnimatedContainer` animates them:

```dart
AnimatedContainer(
  duration: const Duration(milliseconds: 600),
  width: expanded ? 320 : 160,
  height: 160,
  decoration: AuraDecoration(
    color: Colors.black,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(24),
    ),
    spots: expanded ? warmSpots : coldSpots,
  ),
)
```

### Animate between auras

`AnimatedAuraBox` animates every change of its spots, decoration and grain.
Spots are matched by index. A spot without a match fades in or out.

```dart
AnimatedAuraBox(
  duration: const Duration(milliseconds: 600),
  curve: Curves.easeInOut,
  spots: selected ? warmSpots : coldSpots,
  child: const SizedBox(height: 200),
)
```

For full control, interpolate yourself with `AuraSpot.lerp` or
`AuraSpot.lerpList`.

### Drift

Give the box a drift and every spot wanders slowly around its alignment:

```dart
AuraBox(
  spots: spots,
  drift: const AuraDrift(
    amplitude: 0.2, // in alignment units
    period: Duration(seconds: 12),
    maxFrameRate: 30, // the display rate by default
  ),
)
```

The same `seed` always gives the same paths. A drift that you add or remove later
eases in or out.

The movement is slow, so a `maxFrameRate` of 30 usually looks the same and does
less work, above all on 90 and 120 Hz displays.

To control the time yourself, pass a `driftClock`. The spots then move only when
its value changes. Use it to pause the drift, or to tie it to scrolling, audio
or the pointer:

```dart
// final clock = ValueNotifier(Duration.zero);
NotificationListener<ScrollUpdateNotification>(
  onNotification: (notification) {
    clock.value = Duration(
      milliseconds: (notification.metrics.pixels * 10).round(),
    );
    return false;
  },
  child: AuraBox(
    spots: spots,
    drift: const AuraDrift(),
    driftClock: clock,
    child: ListView(children: items),
  ),
)
```

**Reduced motion.** The drift and the animated grain stop when the platform asks
to reduce motion, and react when the setting changes. This covers
`MediaQuery.disableAnimations` (Remove animations on Android) and Reduce Motion
on iOS.

**Off-screen boxes.** The box does not know whether it is visible. In a scroll
view that keeps all its children, such as a `SingleChildScrollView`, it keeps
asking for frames after it is scrolled away. Use a `ListView`, or turn it off
with a `TickerMode`. After a pause, also when the app was in the background, the
drift goes on from where it was.

**Widget tests.** A long gap between two frames counts as a pause, so a single
`tester.pump(const Duration(seconds: 2))` moves the drift by one frame only. Pump
several times, with 100 ms or less each.

### Grain

A film grain over the spots, from `0.0` to `1.0`. With `animateGrain` the
pattern changes about 12 times per second. The grain needs the fragment shader:
there is none until the shader is loaded, or if it cannot be loaded.

```dart
AuraBox(spots: spots, grain: 0.1, animateGrain: true)
```

### Skip the first fallback frame

The fragment shader loads asynchronously the first time an aura is painted.
Until it is ready, each spot is painted as a plain gradient with the same
shape, without grain and OKLab. To use the shader from the very first frame,
load it before `runApp`:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuraBox.precache();
  runApp(const MyApp());
}
```

If the shader cannot be loaded, the cause is printed and the gradients stay.
Call `AuraBox.precache()` again to retry.

## Performance

The cost grows with the painted pixels and with the number of spots on each
pixel. Only the area that the spots can reach is painted, so small spots in a
large box are cheap.

These options cost more than a plain aura, for the same spots:

| Option                           | Extra GPU time |
| -------------------------------- | -------------- |
| `aspectRatio` and `rotation`     | about 20%      |
| `AuraColorMixing.oklab`          | about 27%      |
| `AuraBlend.screen`               | about 33%      |
| `AuraBlend.screen` with `oklab`  | about 130%     |

They were measured on one computer, an Apple M5 with macOS. Nothing has been
measured on a phone: profile a full-screen aura on your slowest device.

### Cache a still aura

A still aura is not recorded again, but the shader runs on every frame in which
something else on the screen changes. With `cache: true` the aura is painted once
to an image, and the image is reused:

```dart
AuraBox(spots: spots, cache: true)
```

- **Use it** for a large, still aura behind content that moves, such as a list.
- **Do not use it** in a box that is resized on every frame: each new size makes
  a new image.
- **Memory:** at least 4 bytes for each device pixel that the spots can reach,
  about 10 MB for a full phone screen.
- It has no effect while the spots, the drift or the grain move, or when the
  image would be larger than 8192 device pixels on a side.

## API overview

### `AuraBox`

A box that paints a list of `AuraSpot`s behind its `child`.

| Parameter      | Type                         | Default                | Description                                                                                                   |
| -------------- | ---------------------------- | ---------------------- | ------------------------------------------------------------------------------------------------------------- |
| `spots`        | `List<AuraSpot>`             |                        | Required. The spots to paint, layered in list order.                                                          |
| `child`        | `Widget?`                    | `null`                 | The content painted on top of the spots. It gives the box its size. Without a child the box fills its parent. |
| `decoration`   | `Decoration?`                | `null`                 | The background behind the spots and the border over them. Its outer shape also cuts the spots.                |
| `clipBehavior` | `Clip`                       | `Clip.none`            | How to clip the child to the shape of the decoration.                                                         |
| `colorMixing`  | `AuraColorMixing`            | `AuraColorMixing.srgb` | The color space in which the spots are mixed.                                                                 |
| `grain`        | `double`                     | `0`                    | Film grain strength, `0.0` to `1.0`.                                                                          |
| `animateGrain` | `bool`                       | `false`                | Whether the grain changes about 12 times per second.                                                          |
| `drift`        | `AuraDrift?`                 | `null`                 | A slow, continuous movement of the spots.                                                                     |
| `driftClock`   | `ValueListenable<Duration>?` | `null`                 | The time of the drift, in place of the clock of the box.                                                      |
| `cache`        | `bool`                       | `false`                | Whether to paint a still aura once to an image and reuse it.                                                  |

`AnimatedAuraBox` has the same parameters plus `duration`, `curve` and `onEnd`.

### `AuraSpot`

A single spot: a radial falloff of one color, optionally blurred. Immutable
data, not a widget. `AuraSpot.relative` has the same parameters, with `radius`
and `blurRadius` as fractions of the shortest side of the box.

| Parameter     | Type                | Default            | Description                                                                          |
| ------------- | ------------------- | ------------------ | ------------------------------------------------------------------------------------ |
| `color`       | `Color`             |                    | Required. The color at the center of the spot. It fades to transparent at the edge.  |
| `radius`      | `double`            |                    | Required. The radius of the spot, in logical pixels.                                 |
| `alignment`   | `AlignmentGeometry` | `Alignment.center` | The position of the spot center inside the box.                                      |
| `blurRadius`  | `double`            | `0`                | The standard deviation of the Gaussian blur, in logical pixels.                      |
| `fadeStart`   | `double`            | `0`                | Where the fade starts, as a fraction of the radius.                                  |
| `fadeEnd`     | `double`            | `1`                | Where the fade ends, as a fraction of the radius.                                    |
| `aspectRatio` | `double`            | `1`                | The width divided by the height. The area stays the same.                            |
| `rotation`    | `double`            | `0`                | The clockwise rotation, in radians.                                                  |
| `blend`       | `AuraBlend`         | `AuraBlend.normal` | How the spot combines with the spots below it: `normal`, `screen` or `plus`.         |

### `AuraDecoration`

| Parameter     | Type               | Default                    | Description                                          |
| ------------- | ------------------ | -------------------------- | ---------------------------------------------------- |
| `spots`       | `List<AuraSpot>`   |                            | Required. The spots to paint.                        |
| `color`       | `Color?`           | `null`                     | The color painted behind the gradient and the spots. |
| `gradient`    | `Gradient?`        | `null`                     | The gradient painted over the color.                 |
| `shadows`     | `List<BoxShadow>?` | `null`                     | The shadows cast by the shape.                       |
| `shape`       | `ShapeBorder`      | `RoundedRectangleBorder()` | The shape of the painted area, and its border.       |
| `grain`       | `double`           | `0`                        | Film grain strength, `0.0` to `1.0`.                 |
| `colorMixing` | `AuraColorMixing`  | `AuraColorMixing.srgb`     | The color space in which the spots are mixed.        |

### `AuraDrift`

| Parameter      | Type       | Default      | Description                                                                |
| -------------- | ---------- | ------------ | -------------------------------------------------------------------------- |
| `amplitude`    | `double`   | `0.2`        | How far a spot moves from its alignment, in alignment units.               |
| `period`       | `Duration` | `12 seconds` | The time a spot takes to complete one loop, on average.                    |
| `seed`         | `int`      | `0`          | Selects a different set of paths.                                          |
| `maxFrameRate` | `double?`  | `null`       | The highest number of repaints per second. The display rate when `null`.   |

### `AuraPresets`

`violet`, `mint`, `sunset`, `ember` and `rose`: constant lists of
`AuraSpot.relative`.

## How it works

The spots of a box are painted by one fragment shader. The blur is not an image
filter: for every pixel the shader evaluates a formula that is a close
approximation of a Gaussian blur of the spot. The opacity is within about 0.04 of
the true blur, and closer for large blurs. A larger blur radius costs about the
same.

The shader paints up to 8 spots in one pass. More spots need more passes, usually
one for every 8 spots. After the first 8, a change of `blend` also starts a new
pass.

The output is dithered to avoid banding in soft gradients.

## Migrating from 1.x

- **`stops` is now `fadeStart` and `fadeEnd`.** The values mean the same. The
  defaults are `0` and `1`, so you can leave out the ones you do not need.

  ```dart
  // 1.x
  AuraSpot(
    color: Colors.red,
    radius: 150,
    alignment: Alignment.bottomRight,
    stops: const [0.2, 0.7],
  )
  ```

  ```dart
  // 2.0
  AuraSpot(
    color: Colors.red,
    radius: 150,
    alignment: Alignment.bottomRight,
    fadeStart: 0.2,
    fadeEnd: 0.7,
  )
  ```

- **`AuraSpot` is no longer a widget.** It is immutable data. Code that put an
  `AuraSpot` directly in a widget tree must wrap it in an `AuraBox`. The `key`
  parameter is gone.
- **The blur is closer to a real Gaussian blur.** In 1.x the blur was cut at the
  edges of the box, so very large values kept the colors strong. Now a blur that
  is large compared to the `radius` spreads the color and lowers its intensity.
  If a design looks paler than before, lower its `blurRadius`.
- **The child gets the constraints of the box.** In 1.x the child sat in a
  `Stack` with loose constraints. Now it is laid out like the child of a
  `DecoratedBox`.
- **The spots go under the border.** In 1.x a border also inset the spots. Now
  they fill the whole box and the border is painted over them, so they show under
  a translucent border.
- **`child` is optional**, `alignment` defaults to `Alignment.center`, and
  `decoration` accepts any `Decoration`.
- **Minimum SDK:** Flutter 3.44, Dart 3.12.

## Example

The [`example/`](https://github.com/GangemiLorenzo/aura_box/tree/main/example) folder contains an app with the presets, both kinds of implicit animation and a playground for the options of a spot and of a box:

```sh
cd example
flutter run
```

## Articles

- [Blurred gradients in Flutter with a shader](https://lorenzogangemi.com/blog/flutter-blurred-gradient-shader/): how the blur works, with a small shader you can copy.
- [I let AI rewrite my Flutter package](https://lorenzogangemi.com/blog/ai-rewrite-flutter-package/): the story of version 2.

---

Made by [Lorenzo Gangemi](https://lorenzogangemi.com)
