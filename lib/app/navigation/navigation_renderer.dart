import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../shared/theme/app_colors.dart';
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return switch (mode) {
      NavigationRendererMode.bottomBar => DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          border: Border(top: BorderSide(color: colors.outline, width: 1)),
          boxShadow: [
            BoxShadow(
              color: colors.onSurface.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBarTheme(
          data: theme.navigationBarTheme.copyWith(
            backgroundColor: colors.surfaceContainerLowest,
            indicatorColor: Colors.transparent,
            elevation: 0,
            height: 76,
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 20,
                color: selected ? colors.primary : colors.onSurfaceVariant,
              );
            }),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                color: selected ? colors.primary : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: safeSelectedIndex,
            onDestinationSelected: (index) => onSelected(items[index]),
            destinations: [
              for (var index = 0; index < items.length; index++)
                _buildBottomDestination(
                  context: context,
                  item: items[index],
                  isCenterProminent: items.length == 3 && index == 1,
                  isSelected: index == safeSelectedIndex,
                ),
            ],
          ),
        ),
      ),
      NavigationRendererMode.rail => NavigationRail(
        selectedIndex: safeSelectedIndex,
        onDestinationSelected: (index) => onSelected(items[index]),
        labelType: NavigationRailLabelType.all,
        destinations: [
          for (final item in items)
            NavigationRailDestination(
              icon: FaIcon(item.icon),
              selectedIcon: FaIcon(
                item.selectedIcon ?? item.icon,
                color: colors.primary,
              ),
              label: Text(item.label),
            ),
        ],
      ),
    };
  }

  NavigationDestination _buildBottomDestination({
    required BuildContext context,
    required NavigationItem item,
    required bool isCenterProminent,
    required bool isSelected,
  }) {
    final colors = Theme.of(context).colorScheme;
    if (isCenterProminent) {
      final circle = Transform.translate(
        offset: const Offset(0, -24),
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isSelected
                  ? [AppColors.primary, AppColors.brandBlueDeep]
                  : [AppColors.brandBlue, AppColors.brandBlueDeep],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.brandBlue.withValues(
                  alpha: isSelected ? 0.36 : 0.24,
                ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: FaIcon(
              isSelected ? item.selectedIcon ?? item.icon : item.icon,
              size: 23,
              color: colors.onPrimary,
            ),
          ),
        ),
      );
      return NavigationDestination(
        icon: circle,
        selectedIcon: circle,
        label: item.label,
      );
    }

    return NavigationDestination(
      icon: FaIcon(item.icon),
      selectedIcon: FaIcon(
        item.selectedIcon ?? item.icon,
        color: colors.primary,
      ),
      label: item.label,
    );
  }
}
