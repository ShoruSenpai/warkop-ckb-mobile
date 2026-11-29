import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'navigation_item.dart';

enum NavigationRendererMode { bottomBar, rail }

class NavigationRenderer extends StatelessWidget {
  const NavigationRenderer({
    required this.items,
    required this.selectedLocation,
    required this.onSelected,
    required this.mode,
    super.key,
  });

  final List<NavigationItem> items;
  final String selectedLocation;
  final ValueChanged<NavigationItem> onSelected;
  final NavigationRendererMode mode;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final selectedIndex = items.indexWhere(
      (item) => item.location == selectedLocation,
    );
    final safeSelectedIndex = selectedIndex < 0 ? 0 : selectedIndex;

    return switch (mode) {
      NavigationRendererMode.bottomBar => NavigationBar(
        selectedIndex: safeSelectedIndex,
        onDestinationSelected: (index) => onSelected(items[index]),
        destinations: [
          for (final item in items)
            NavigationDestination(icon: FaIcon(item.icon), label: item.label),
        ],
      ),
      NavigationRendererMode.rail => NavigationRail(
        selectedIndex: safeSelectedIndex,
        onDestinationSelected: (index) => onSelected(items[index]),
        labelType: NavigationRailLabelType.all,
        destinations: [
          for (final item in items)
            NavigationRailDestination(
              icon: FaIcon(item.icon),
              label: Text(item.label),
            ),
        ],
      ),
    };
  }
}
