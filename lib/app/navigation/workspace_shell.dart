import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../features/cashier/presentation/cashier_order_entry_layout.dart';
import '../responsive/breakpoints.dart';
import '../responsive/adaptive_navigation_placement.dart';
import '../responsive/device_classification.dart';
import '../workspace/workspace_resolver.dart';
import '../workspace/workspace_type.dart';
import 'navigation_item.dart';
import 'navigation_registry.dart';
import 'navigation_renderer.dart';
import 'workspace_route_definition.dart';

class EmployeeStyleShell extends StatefulWidget {
  EmployeeStyleShell({
    required this.configuration,
    required this.child,
    this.isOffline = false,
    this.primaryRoutes = const [],
    super.key,
  }) : assert(configuration.type == WorkspaceType.employeeStyle);

  final WorkspaceConfiguration configuration;
  final Widget child;
  final bool isOffline;
  final List<WorkspaceRouteDefinition> primaryRoutes;

  @override
  State<EmployeeStyleShell> createState() => _EmployeeStyleShellState();
}

class _EmployeeStyleShellState extends State<EmployeeStyleShell> {
  PageController? _pageController;
  int _selectedIndex = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSelectedIndex();
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  void _syncSelectedIndex() {
    if (widget.primaryRoutes.isEmpty) return;
    final location = GoRouterState.of(context).uri.path;
    final index = widget.primaryRoutes.indexWhere(
      (route) => route.location == location,
    );
    if (index < 0) return;
    if (_pageController == null) {
      _selectedIndex = index;
      _pageController = PageController(initialPage: index);
      return;
    }
    if (index == _selectedIndex) return;
    _selectedIndex = index;
    if (!_pageController!.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = _pageController;
      if (!mounted || controller == null || !controller.hasClients) return;
      controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _selectRoute(NavigationItem item) {
    final index = widget.primaryRoutes.indexWhere(
      (route) => route.location == item.location,
    );
    if (index >= 0) {
      _selectedIndex = index;
      final controller = _pageController;
      if (controller != null && controller.hasClients) {
        controller.animateToPage(
          index,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    }
    context.go(item.location);
  }

  @override
  Widget build(BuildContext context) {
    final items = NavigationRegistry.visibleFor(
      widget.configuration.navigationRole,
    );
    final location = GoRouterState.of(context).uri.path;
    final isPrimaryLocation = widget.primaryRoutes.any(
      (route) => route.location == location,
    );
    final selectedLocation =
        widget.primaryRoutes.isNotEmpty &&
            _selectedIndex < widget.primaryRoutes.length
        ? widget.primaryRoutes[_selectedIndex].location
        : location;
    final windowClass = WindowClass.fromWidth(MediaQuery.sizeOf(context).width);
    final mode = switch (AdaptiveNavigationPlacement.forWindowClass(
      windowClass,
    )) {
      AdaptiveNavigationType.bottomBar => NavigationRendererMode.bottomBar,
      AdaptiveNavigationType.navigationRail => NavigationRendererMode.rail,
    };
    final workspaceContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.isOffline)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Chip(
                    avatar: FaIcon(FontAwesomeIcons.cloudArrowDown, size: 18),
                    label: Text('Offline'),
                  ),
                  Text(
                    'Validitas token server belum dapat diverifikasi',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: widget.primaryRoutes.isEmpty
              ? widget.child
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Offstage(
                      offstage: !isPrimaryLocation,
                      child: PageView(
                        key: const ValueKey('employee-primary-page-view'),
                        controller: _pageController!,
                        onPageChanged: (index) {
                          if (index >= widget.primaryRoutes.length) return;
                          setState(() => _selectedIndex = index);
                          final route = widget.primaryRoutes[index];
                          if (location != route.location) {
                            context.go(route.location);
                          }
                        },
                        children: [
                          for (final route in widget.primaryRoutes)
                            _KeepAlivePage(child: route.pageBuilder(context)),
                        ],
                      ),
                    ),
                    if (!isPrimaryLocation) widget.child,
                  ],
                ),
        ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (mode == NavigationRendererMode.rail && items.isNotEmpty)
              NavigationRenderer(
                items: items,
                selectedLocation: selectedLocation,
                mode: mode,
                onSelected: _selectRoute,
              )
            else
              const SizedBox.shrink(),
            if (mode == NavigationRendererMode.rail && items.isNotEmpty)
              const VerticalDivider(width: 1)
            else
              const SizedBox.shrink(),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppBreakpoints.maximumContent,
                  ),
                  child: workspaceContent,
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar:
          mode == NavigationRendererMode.bottomBar && items.isNotEmpty
          ? NavigationRenderer(
              items: items,
              selectedLocation: selectedLocation,
              mode: mode,
              onSelected: _selectRoute,
            )
          : null,
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

enum CashierShellMode { standby, orderEntry }

class CashierShell extends StatelessWidget {
  CashierShell({
    required this.configuration,
    required this.child,
    this.mode = CashierShellMode.standby,
    super.key,
  }) : assert(configuration.type == WorkspaceType.cashier);

  final WorkspaceConfiguration configuration;
  final Widget child;
  final CashierShellMode mode;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Text(
              'Kasir',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: switch (mode) {
              CashierShellMode.standby => child,
              CashierShellMode.orderEntry => CashierOrderEntryLayout(
                menuContent: child,
              ),
            },
          ),
        ],
      ),
    ),
  );
}
