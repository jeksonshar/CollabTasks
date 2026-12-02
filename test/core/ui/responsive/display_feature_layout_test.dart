import 'dart:ui';

import 'package:collab_tasks/core/ui/responsive/display_feature_layout.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const windowSize = Size(800, 600);

  test('returns no obstruction when the platform reports no display feature', () {
    const media = MediaQueryData(size: windowSize);

    expect(DisplayFeatureLayout.obstructingBounds(media), isEmpty);
  });

  test('uses bounds and posture for fold and hinge features', () {
    const flatCrease = MediaQueryData(
      size: windowSize,
      displayFeatures: [
        DisplayFeature(
          bounds: Rect.fromLTWH(400, 0, 0, 600),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureFlat,
        ),
      ],
    );
    const halfOpenedFold = MediaQueryData(
      size: windowSize,
      displayFeatures: [
        DisplayFeature(
          bounds: Rect.fromLTWH(400, 0, 0, 600),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ],
    );
    const hinge = MediaQueryData(
      size: windowSize,
      displayFeatures: [
        DisplayFeature(
          bounds: Rect.fromLTWH(390, 0, 20, 600),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ],
    );

    expect(DisplayFeatureLayout.obstructingBounds(flatCrease), isEmpty);
    expect(DisplayFeatureLayout.obstructingBounds(halfOpenedFold), [
      const Rect.fromLTWH(400, 0, 0, 600),
    ]);
    expect(DisplayFeatureLayout.obstructingBounds(hinge), [const Rect.fromLTWH(390, 0, 20, 600)]);
  });

  test('keeps reported cutout bounds available to avoid insets', () {
    const media = MediaQueryData(
      size: windowSize,
      displayFeatures: [
        DisplayFeature(
          bounds: Rect.fromLTWH(350, 0, 100, 28),
          type: DisplayFeatureType.cutout,
          state: DisplayFeatureState.unknown,
        ),
      ],
    );

    expect(DisplayFeatureLayout.obstructingBounds(media), [const Rect.fromLTWH(350, 0, 100, 28)]);
  });
}
