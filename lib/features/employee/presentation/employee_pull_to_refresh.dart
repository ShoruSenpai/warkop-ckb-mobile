import 'package:flutter/material.dart';

class EmployeePullToRefresh extends StatelessWidget {
  const EmployeePullToRefresh({
    required this.onRefresh,
    required this.child,
    super.key,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return RefreshIndicator(
      color: colors.primary,
      backgroundColor: colors.surface,
      onRefresh: onRefresh,
      notificationPredicate: (notification) =>
          notification.depth == 0 &&
          notification.metrics.axis == Axis.vertical &&
          notification.metrics.extentBefore <= 0,
      child: child,
    );
  }
}
