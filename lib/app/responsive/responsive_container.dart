import 'package:flutter/material.dart';

import '../../shared/theme/app_spacing.dart';
import 'breakpoints.dart';
import 'device_classification.dart';
import 'responsive_builder.dart';

class ResponsiveContainer extends StatelessWidget {
  const ResponsiveContainer({
    required this.child,
    this.maxWidth = AppBreakpoints.maximumContent,
    this.padding,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      builder: (context, windowClass) {
        final effectivePadding =
            padding ??
            EdgeInsets.all(switch (windowClass) {
              WindowClass.compact => AppSpacing.x4,
              WindowClass.medium => AppSpacing.x6,
              WindowClass.expanded => AppSpacing.x8,
            });
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(padding: effectivePadding, child: child),
          ),
        );
      },
    );
  }
}
