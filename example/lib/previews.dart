import 'package:aura_box/aura_box.dart';
import 'package:flutter/widget_previews.dart';
import 'package:flutter/widgets.dart';

/// Widget previews. Run `flutter widget-preview start` in this folder.
@Preview(name: 'AuraBox', size: Size(300, 360))
Widget auraBoxPreview() {
  return const AuraBox(
    spots: AuraPresets.violet,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(24)),
    ),
  );
}

@Preview(name: 'AuraBox with grain and drift', size: Size(300, 360))
Widget auraBoxMotionPreview() {
  return const AuraBox(
    spots: AuraPresets.rose,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(24)),
    ),
    grain: 0.15,
    drift: AuraDrift(),
  );
}
