import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/app/responsive/device_classification.dart';
import 'package:warkop_ckb_mobile/app/responsive/orientation_policy.dart';

void main() {
  group('window classification', () {
    test('uses available width for compact, medium, and expanded windows', () {
      expect(WindowClass.fromWidth(320), WindowClass.compact);
      expect(WindowClass.fromWidth(599), WindowClass.compact);
      expect(WindowClass.fromWidth(600), WindowClass.medium);
      expect(WindowClass.fromWidth(839), WindowClass.medium);
      expect(WindowClass.fromWidth(840), WindowClass.expanded);
      expect(WindowClass.fromWidth(1280), WindowClass.expanded);
    });
  });

  group('display orientation eligibility', () {
    test('uses physical display dimensions converted to logical dp', () {
      expect(
        DeviceClassifier.orientationEligibility(
          displaySize: const Size(1170, 2532),
          devicePixelRatio: 3,
        ),
        OrientationEligibility.portraitOnly,
      );
      expect(
        DeviceClassifier.orientationEligibility(
          displaySize: const Size(2160, 2400),
          devicePixelRatio: 3,
        ),
        OrientationEligibility.portraitAndLandscape,
      );
    });

    test('eligibility does not change when display orientation swaps', () {
      final portrait = DeviceClassifier.orientationEligibility(
        displaySize: const Size(1170, 2532),
        devicePixelRatio: 3,
      );
      final landscape = DeviceClassifier.orientationEligibility(
        displaySize: const Size(2532, 1170),
        devicePixelRatio: 3,
      );

      expect(landscape, portrait);
    });

    test('allows rotation at exactly 600 logical display dp', () {
      expect(
        DeviceClassifier.orientationEligibility(
          displaySize: const Size(1800, 2400),
          devicePixelRatio: 3,
        ),
        OrientationEligibility.portraitAndLandscape,
      );
    });
  });

  group('orientation policy', () {
    test('maps display eligibility to the requested orientations', () {
      expect(
        OrientationPolicy.forEligibility(OrientationEligibility.portraitOnly),
        [DeviceOrientation.portraitUp],
      );
      expect(
        OrientationPolicy.forEligibility(
          OrientationEligibility.portraitAndLandscape,
        ),
        [
          DeviceOrientation.portraitUp,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
      );
    });
  });
}
