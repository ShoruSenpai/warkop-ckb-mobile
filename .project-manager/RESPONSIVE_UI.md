# Responsive UI

Responsive behavior separates physical-device orientation eligibility from application-window layout:

- `WindowClass` classifies available width as compact `<600 dp`, medium `600–839 dp`, or expanded `≥840 dp`.
- `OrientationEligibility` uses the smallest physical display side in logical dp. Below `600 dp`, the app requests portrait; at `600 dp` or above, it allows portrait and landscape.

`ResponsiveBuilder` reads the nearest bounded width, falling back to the view width when its parent is unbounded. Components use the shared breakpoints instead of maintaining per-screen thresholds.

## Layout components

- `ResponsiveContainer` centers content up to 1120 dp and applies default gutters of 16/24/32 dp for compact/medium/expanded. An explicit padding value overrides the default.
- `ResponsiveSpacing` offers reusable 12/16/24 dp gaps and supports either axis.
- `ResponsiveGrid` uses a lazy `GridView.builder` with 2/3/4 default columns by window class; feature screens can provide alternate counts and grid metrics.
- `AdaptiveLayout` stacks a primary area and optional side panel on compact windows, then places them side by side from medium width onward.
- `AdaptivePanel` constrains medium/expanded panel width and remains unconstrained in compact contexts.
- `AdaptiveNavigationPlacement` maps compact windows to bottom navigation and medium/expanded windows to a navigation rail. Destinations continue to come from Navigation Registry.

The Employee-style shell consumes the registry and adaptive navigation placement. `CashierShell` defaults to Standby and has a separately selected order-entry DEMO layout foundation. Compact/medium keeps the menu-first flow; expanded uses category, menu, detail, and cart panels. No transaction or shift behavior is implemented.

Android Flutter display features expose hinge, fold, and cutout information through `FlutterView.displayFeatures` / `MediaQuery.displayFeatures`. Metrics changes trigger framework rebuilds. The shared layout primitives do not yet carve content around hinge geometry; that remains a workspace-level responsibility when a screen has multiple panes.

The layout suite checks 320, 360, 393, 480, 600, 800, 839, 840, 1024, and 1280 dp, plus non-breakpoint widths. TECNO LJ7 (Android 16/API 36) verifies compact portrait eligibility and orientation policy through `integration_test/responsive_orientation_device_test.dart`. Full final verification also builds the Android debug APK. Foldable/tablet display changes are simulated; no physical foldable was available and hinge-safe multi-pane composition remains for a workspace that uses multiple panes.

The hidden debug preview route `/employee/responsive-preview` presents the active Employee-style shell and simulated 393 dp compact / 960 dp expanded Cashier layouts. It is protected by the existing Employee route guard, omitted from release builds, and does not call the API. See `RESPONSIVE_PREVIEW.md`.
