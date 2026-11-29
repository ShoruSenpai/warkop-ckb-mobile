import 'breakpoints.dart';

import 'dart:ui';

enum WindowClass {
  compact,
  medium,
  expanded;

  static WindowClass fromWidth(double width) {
    if (width < AppBreakpoints.mediumWindowMinWidth) {
      return WindowClass.compact;
    }
    if (width < AppBreakpoints.expandedWindowMinWidth) {
      return WindowClass.medium;
    }
    return WindowClass.expanded;
  }
}

enum OrientationEligibility { portraitOnly, portraitAndLandscape }

abstract final class DeviceClassifier {
  static const double orientationFlexibleDisplaySmallestSideDp = 600;

  static OrientationEligibility orientationEligibility({
    required Size displaySize,
    required double devicePixelRatio,
  }) {
    if (!devicePixelRatio.isFinite || devicePixelRatio <= 0) {
      throw ArgumentError.value(
        devicePixelRatio,
        'devicePixelRatio',
        'Must be a finite value greater than zero.',
      );
    }

    final smallestSideDp = displaySize.shortestSide / devicePixelRatio;
    return smallestSideDp >= orientationFlexibleDisplaySmallestSideDp
        ? OrientationEligibility.portraitAndLandscape
        : OrientationEligibility.portraitOnly;
  }
}
