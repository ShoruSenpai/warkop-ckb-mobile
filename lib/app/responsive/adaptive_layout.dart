import 'package:flutter/material.dart';

import '../../shared/theme/app_spacing.dart';
import 'adaptive_panel.dart';
import 'device_classification.dart';
import 'responsive_builder.dart';

class AdaptiveLayout extends StatelessWidget {
  const AdaptiveLayout({
    required this.primary,
    this.sidePanel,
    this.gap = AppSpacing.x4,
    this.mediumSidePanelWidth = 320,
    this.expandedSidePanelWidth = 360,
    super.key,
  });

  final Widget primary;
  final Widget? sidePanel;
  final double gap;
  final double mediumSidePanelWidth;
  final double expandedSidePanelWidth;

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      builder: (context, windowClass) {
        final sidePanel = this.sidePanel;
        if (sidePanel == null) return primary;

        if (windowClass == WindowClass.compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              primary,
              SizedBox(height: gap),
              sidePanel,
            ],
          );
        }

        final panelWidth = windowClass == WindowClass.medium
            ? mediumSidePanelWidth
            : expandedSidePanelWidth;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: primary),
            SizedBox(width: gap),
            SizedBox(
              width: panelWidth,
              child: AdaptivePanel(child: sidePanel),
            ),
          ],
        );
      },
    );
  }
}
