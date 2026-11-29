import 'package:flutter/material.dart';

import '../workspace/workspace_role.dart';
import 'navigation_item.dart';

class WorkspaceRouteDefinition {
  const WorkspaceRouteDefinition({
    required this.name,
    required this.navigation,
    required this.pageBuilder,
    this.useWorkspaceShell = true,
    this.developmentOnly = false,
  });

  final String name;
  final NavigationItem navigation;
  final WidgetBuilder pageBuilder;
  final bool useWorkspaceShell;
  final bool developmentOnly;

  WorkspaceRole get workspace => navigation.workspace;
  String get location => navigation.location;
}
