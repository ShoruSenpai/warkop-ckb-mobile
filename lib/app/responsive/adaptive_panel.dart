import 'package:flutter/material.dart';

import 'device_classification.dart';
import 'responsive_builder.dart';

class AdaptivePanel extends StatelessWidget {
  const AdaptivePanel({
    required this.child,
    this.mediumMaxWidth = 320,
    this.expandedMaxWidth = 360,
    this.alignment = Alignment.centerRight,
    super.key,
  });

  final Widget child;
  final double mediumMaxWidth;
  final double expandedMaxWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      builder: (context, windowClass) {
        final maxWidth = switch (windowClass) {
          WindowClass.compact => double.infinity,
          WindowClass.medium => mediumMaxWidth,
          WindowClass.expanded => expandedMaxWidth,
        };
        return Align(
          alignment: alignment,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        );
      },
    );
  }
}
