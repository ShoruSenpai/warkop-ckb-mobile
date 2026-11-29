import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/providers/network_providers.dart';
import '../../core/session/session_manager.dart';
import '../../core/session/session_state.dart';
import '../../features/auth/presentation/login_page.dart';
import '../navigation/navigation_registry.dart';
import '../navigation/workspace_shell.dart';
import '../workspace/workspace_resolver.dart';
import '../workspace/workspace_role.dart';
import '../workspace/workspace_type.dart';
import 'access_pages.dart';
import 'route_guard.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefreshNotifier();
  ref.listen(sessionManagerProvider, (previous, next) => refresh.notify());
  ref.listen(networkConnectivityStatusProvider, (previous, next) {
    refresh.notify();
  });
  final router = AppRouter.create(
    readSession: () => ref.read(sessionManagerProvider),
    readIsOffline: () =>
        ref
            .read(networkConnectivityStatusProvider)
            .value
            ?.hasNetworkInterface ==
        false,
    onLocalExpiryCheck: () =>
        unawaited(ref.read(sessionManagerProvider.notifier).expireIfInactive()),
    refreshListenable: refresh,
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

abstract final class AppRouter {
  static GoRouter create({
    required AsyncValue<SessionState> Function() readSession,
    required bool Function() readIsOffline,
    required void Function() onLocalExpiryCheck,
    required Listenable refreshListenable,
  }) {
    const workspaceResolver = WorkspaceResolver();

    return GoRouter(
      initialLocation: '/',
      refreshListenable: refreshListenable,
      redirect: (context, state) {
        final sessionState = readSession();
        final session = sessionState.value;
        if (session?.status == SessionStatus.authenticated &&
            session?.serverRole == 'employee' &&
            session?.localExpiresAt != null &&
            !DateTime.now().toUtc().isBefore(
              session!.localExpiresAt!.toUtc(),
            )) {
          onLocalExpiryCheck();
        }
        return routeGuardRedirect(
          session: session,
          isLoading: sessionState.isLoading && !sessionState.hasValue,
          location: state.uri.path,
        );
      },
      routes: [
        GoRoute(
          path: loginLocation,
          name: 'login',
          builder: (context, state) => const LoginPage(),
        ),
        GoRoute(
          path: sessionLoadingLocation,
          name: 'session-loading',
          builder: (context, state) => const SessionLoadingPage(),
        ),
        GoRoute(
          path: sessionUnavailableLocation,
          name: 'session-unavailable',
          builder: (context, state) => const SessionUnavailablePage(),
        ),
        GoRoute(
          path: unsupportedAccessLocation,
          name: 'unsupported-access',
          builder: (context, state) => const UnsupportedAccessPage(),
        ),
        ShellRoute(
          builder: (context, state, child) {
            final resolution = workspaceResolver.resolveServerRole(
              readSession().value?.serverRole,
            );
            final configuration = switch (resolution) {
              ResolvedWorkspace(:final configuration)
                  when configuration.navigationRole == WorkspaceRole.employee =>
                configuration,
              ResolvedWorkspace() ||
              UnsupportedWorkspace() ||
              InvalidWorkspace() => null,
            };
            if (configuration == null) return const UnsupportedAccessPage();
            return EmployeeStyleShell(
              configuration: configuration,
              primaryRoutes: NavigationRegistry.employeePrimaryRoutes,
              isOffline:
                  readIsOffline() ||
                  readSession().value?.serverValidated == false,
              child: child,
            );
          },
          routes: [
            for (final route in [
              ...NavigationRegistry.employeePrimaryRoutes,
              NavigationRegistry.employeeScheduleDetail,
            ])
              GoRoute(
                path: route.location,
                name: route.name,
                builder: (context, state) =>
                    route == NavigationRegistry.employeeScheduleDetail
                    ? route.pageBuilder(context)
                    : const SizedBox.shrink(),
              ),
          ],
        ),
        for (final route in NavigationRegistry.employeeRoutes)
          if (!NavigationRegistry.employeePrimaryRoutes.contains(route) &&
              route != NavigationRegistry.employeeScheduleDetail &&
              (!route.developmentOnly || kDebugMode))
            GoRoute(
              path: route.location,
              name: route.name,
              builder: (context, state) {
                final page = route.pageBuilder(context);
                if (!route.useWorkspaceShell) return page;
                final currentRole = readSession().value?.serverRole;
                final currentResolution = workspaceResolver.resolveServerRole(
                  currentRole,
                );
                final currentConfiguration = switch (currentResolution) {
                  ResolvedWorkspace(:final configuration) => configuration,
                  UnsupportedWorkspace() || InvalidWorkspace() => null,
                };
                if (currentConfiguration?.navigationRole != route.workspace) {
                  return const UnsupportedAccessPage();
                }
                return EmployeeStyleShell(
                  configuration: currentConfiguration!,
                  isOffline:
                      readIsOffline() ||
                      readSession().value?.serverValidated == false,
                  child: page,
                );
              },
            ),
        for (final workspaceRole in WorkspaceRole.values)
          if (workspaceRole != WorkspaceRole.employee)
            for (final route in NavigationRegistry.routesFor(workspaceRole))
              if (!route.developmentOnly || kDebugMode)
                GoRoute(
                  path: route.location,
                  name: route.name,
                  builder: (context, state) {
                    final page = route.pageBuilder(context);
                    if (!route.useWorkspaceShell) return page;
                    final currentRole = readSession().value?.serverRole;
                    final currentResolution = workspaceResolver
                        .resolveServerRole(currentRole);
                    final currentConfiguration = switch (currentResolution) {
                      ResolvedWorkspace(:final configuration) => configuration,
                      UnsupportedWorkspace() || InvalidWorkspace() => null,
                    };
                    final registeredResolution = workspaceResolver
                        .resolveServerRole(route.workspace.name);
                    final registeredConfiguration =
                        switch (registeredResolution) {
                          ResolvedWorkspace(:final configuration) =>
                            configuration,
                          UnsupportedWorkspace() || InvalidWorkspace() => null,
                        };
                    if (currentConfiguration == null ||
                        registeredConfiguration == null ||
                        currentConfiguration.navigationRole !=
                            route.workspace) {
                      return const UnsupportedAccessPage();
                    }
                    return switch (registeredConfiguration.type) {
                      WorkspaceType.employeeStyle => EmployeeStyleShell(
                        configuration: registeredConfiguration,
                        isOffline:
                            readIsOffline() ||
                            readSession().value?.serverValidated == false,
                        child: page,
                      ),
                      WorkspaceType.cashier => CashierShell(
                        configuration: registeredConfiguration,
                        child: page,
                      ),
                    };
                  },
                ),
        GoRoute(
          path: '/',
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
