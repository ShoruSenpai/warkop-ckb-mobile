import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../workspace/workspace_role.dart';

class NavigationItem {
  const NavigationItem({
    required this.location,
    required this.label,
    required this.icon,
    required this.order,
    required this.workspace,
    this.selectedIcon,
    this.isVisible = true,
    this.requiredPermission,
  });

  final String location;
  final String label;
  final FaIconData icon;
  final FaIconData? selectedIcon;
  final int order;
  final WorkspaceRole workspace;
  final bool isVisible;
  final String? requiredPermission;
}
