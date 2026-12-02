import 'package:flutter/widgets.dart';

/// Helpers for placing call content in framework-reported display regions.
///
/// This consumes Flutter's display-feature geometry and does not infer device
/// models or postures when the platform reports none.
abstract final class DisplayFeatureLayout {
  /// Returns feature bounds Flutter considers obstructing for sub-screen layout.
  static List<Rect> obstructingBounds(MediaQueryData mediaQuery) =>
      DisplayFeatureSubScreen.avoidBounds(mediaQuery).toList(growable: false);

  /// Keeps a child in the sub-screen closest to the requested alignment.
  static Widget inSubScreen(
    BuildContext context, {
    required Alignment anchorAlignment,
    required Widget child,
  }) {
    final size = MediaQuery.sizeOf(context);
    final anchorPoint = Offset(
      (anchorAlignment.x + 1) * size.width / 2,
      (anchorAlignment.y + 1) * size.height / 2,
    );
    return DisplayFeatureSubScreen(anchorPoint: anchorPoint, child: child);
  }
}
