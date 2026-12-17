/// The color space in which the spots of one aura are mixed.
enum AuraColorMixing {
  /// Mixes in sRGB, like every other gradient in Flutter. Cheapest.
  srgb,

  /// Mixes in OKLab, a perceptual color space.
  ///
  /// The transition between two opposite colors, such as blue and yellow,
  /// stays colorful instead of turning grey.
  ///
  /// Only spots with a normal blend are mixed in OKLab. The others add light,
  /// and they always do it in sRGB.
  ///
  /// The spots are painted in groups of eight, and the groups are mixed in
  /// sRGB. With more than eight spots, the transition between a spot and one
  /// of an earlier group looks as it does with [srgb].
  ///
  /// It needs the fragment shader. While the shader is loading, the spots are
  /// mixed in sRGB.
  oklab,
}
