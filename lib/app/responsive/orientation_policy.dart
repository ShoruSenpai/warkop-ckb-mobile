import 'package:flutter/services.dart';

import 'device_classification.dart';

abstract final class OrientationPolicy {
  static List<DeviceOrientation> forEligibility(
    OrientationEligibility eligibility,
  ) {
    return switch (eligibility) {
      OrientationEligibility.portraitOnly => const [
        DeviceOrientation.portraitUp,
      ],
      OrientationEligibility.portraitAndLandscape => const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
    };
  }
}
