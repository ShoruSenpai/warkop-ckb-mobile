import 'device_classification.dart';

enum AdaptiveNavigationType { bottomBar, navigationRail }

abstract final class AdaptiveNavigationPlacement {
  static AdaptiveNavigationType forWindowClass(WindowClass windowClass) {
    return switch (windowClass) {
      WindowClass.compact => AdaptiveNavigationType.bottomBar,
      WindowClass.medium ||
      WindowClass.expanded => AdaptiveNavigationType.navigationRail,
    };
  }
}
