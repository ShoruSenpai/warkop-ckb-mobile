import 'package:flutter/material.dart';

import '../../shared/theme/app_spacing.dart';
import 'device_classification.dart';
import 'responsive_builder.dart';

class ResponsiveSpacing extends StatelessWidget {
  const ResponsiveSpacing({
    this.axis = Axis.vertical,
    this.compact = AppSpacing.x3,
    this.medium = AppSpacing.x4,
    this.expanded = AppSpacing.x6,
    super.key,
  });

  final Axis axis;
  final double compact;
  final double medium;
  final double expanded;

  static double valueForWidth(
    double width, {
    required double compact,
    required double medium,
    required double expanded,
  }) {
    return switch (WindowClass.fromWidth(width)) {
      WindowClass.compact => compact,
      WindowClass.medium => medium,
      WindowClass.expanded => expanded,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      builder: (context, windowClass) {
        final gap = switch (windowClass) {
          WindowClass.compact => compact,
          WindowClass.medium => medium,
          WindowClass.expanded => expanded,
        };
        return SizedBox(
          width: axis == Axis.horizontal ? gap : null,
          height: axis == Axis.vertical ? gap : null,
        );
      },
    );
  }
}
