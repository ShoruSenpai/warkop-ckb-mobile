import 'package:flutter/material.dart';

import 'device_classification.dart';

typedef ResponsiveWidgetBuilder = Widget Function(
  BuildContext context,
  WindowClass windowClass,
);

class ResponsiveBuilder extends StatelessWidget {
  const ResponsiveBuilder({required this.builder, super.key});

  final ResponsiveWidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return builder(context, WindowClass.fromWidth(width));
      },
    );
  }
}
