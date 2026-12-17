# v2.0.0 (2.0.0)

A full rewrite of the rendering: the spots of a box are painted by a fragment shader, not by offscreen images. Compared with 1.0.2, the last version on pub.dev. See the migration notes in the README.

### Breaking
- `AuraSpot` is immutable data, not a widget. Its `key` parameter is gone.
- `AuraSpot.stops` is replaced by `fadeStart` and `fadeEnd`: `stops: [0.2, 0.7]` becomes `fadeStart: 0.2, fadeEnd: 0.7`.
- `blurRadius` is a close approximation of a Gaussian blur, no longer cut at the edges of the box. A blur that is large compared to the `radius` now lowers the intensity of the spot.
- The `child` of an `AuraBox` gets the constraints of the box, like the child of a `DecoratedBox`. In 1.x it sat in a `Stack` with loose constraints.
- The spots fill the whole box and the border is painted over them, so they show under a translucent border. In 1.x a border also inset the spots.
- Require Dart `^3.12.0` and Flutter `>=3.44.0`.

### Added
- `AnimatedAuraBox`: implicit animation of spots, decoration and grain.
- `AuraDecoration`: an aura as a `Decoration`, with a color, a gradient, shadows and any `ShapeBorder`. An `AnimatedContainer` animates it.
- `AuraSpot.relative`: sizes as fractions of the shortest side of the box.
- `AuraSpot.aspectRatio` and `AuraSpot.rotation`: elliptical and rotated spots.
- `AuraSpot.blend`: combine spots with `normal`, `screen` or `plus`.
- `colorMixing`: mix the spots in sRGB or in OKLab.
- `AuraPresets`: five ready-made lists of spots.
- `AuraDrift` and `AuraBox.drift`: a slow, continuous movement of the spots, with an optional `maxFrameRate`. `AuraBox.driftClock` lets the app control its time.
- `grain` and `animateGrain`: an optional film grain, still or animated.
- The drift and the animated grain stop when the platform asks to reduce motion, on Android and on iOS.
- `AuraBox.cache`: paint a still aura once to an image and reuse it.
- `AuraBox.clipBehavior`: clip the child to the shape of the decoration.
- `AuraSpot.lerp`, `AuraSpot.lerpList`, `AuraSpot.copyWith`, `AuraSpot.scale` and value equality.
- `AuraBox.precache()` to load the shader before the first frame.

### Changed
- `AuraBox.decoration` accepts any `Decoration`. The outer shape of a `BoxDecoration`, a `ShapeDecoration` or an `AuraDecoration` cuts the spots.
- `AuraBox.child` is optional. Without a child the box fills its parent.
- `AuraSpot.alignment` accepts any `AlignmentGeometry` and defaults to `Alignment.center`.
- `AuraSpot` can be `const`.
- One shader pass for up to 8 spots, instead of two offscreen images, a layer and a clip per spot. Only the area that the spots can reach is painted.
- The output is dithered to avoid banding in soft gradients.
- Spots are sharp at any device pixel ratio.
- The library imports `package:flutter/widgets.dart` only. No Material dependency.

### Fixed
- `Invalid image dimensions` exception when the box has a zero or sub-pixel size.
- Images and pictures that were never disposed.
- The images of the spots were made again on every paint of the box.
- `AuraBox` needed a `Directionality` ancestor.

### Maintenance
- First published version since 1.0.2 (1.0.3 and 1.0.4 were tagged in the repository but never published to pub.dev).
- Set `homepage` to https://lorenzogangemi.com and add `repository` and `issue_tracker` links.
- Add pub.dev `topics` and a `screenshots` entry, and rewrite the package `description`.
- Update `very_good_analysis` and remove `patrol_finders`.
- Rewrite the README and the example app.

# v1.0.3 (1.0.3)

Updated the dependencies in pubspec.yaml

# v1.0.2 (1.0.2)

### Added
- `patrol_finder` dependency
- widget testing
- CI improvements

# v1.0.1 (1.0.1)

Updated the README and `pubspec.yaml` file

# v1.0.0 (1.0.0)

### Added
- `AuraBox` widget.
- `AuraSpot` widget.

### Functionalities
- Compose multiple radial gradients in a stack way using the `alignment` property for positioning.
- Apply blur effect over each `AuraSpot` using the `blurRadius` property.
