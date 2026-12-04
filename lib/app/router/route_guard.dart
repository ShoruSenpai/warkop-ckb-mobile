import '../../core/session/session_state.dart';
import '../workspace/workspace_resolver.dart';
import '../workspace/workspace_type.dart';

const loginLocation = '/login';
const sessionLoadingLocation = '/auth/loading';
const sessionUnavailableLocation = '/auth/session-unavailable';
const unsupportedAccessLocation = '/unsupported-access';
const employeeLandingLocation = employeeWorkspaceLandingRoute;
const cashierLandingLocation = cashierStandbyRoute;

String? routeGuardRedirect({
  required SessionState? session,
  required String location,
  bool isLoading = false,
  DateTime? now,
  bool? hasActiveCashierShift,
}) {
  if (isLoading || session == null) {
    return location == sessionLoadingLocation ? null : sessionLoadingLocation;
  }

  switch (session.status) {
    case SessionStatus.initializing:
    case SessionStatus.pendingValidation:
      return location == sessionLoadingLocation ? null : sessionLoadingLocation;
    case SessionStatus.unauthenticated:
    case SessionStatus.expired:
      return location == loginLocation ? null : loginLocation;
    case SessionStatus.error:
      return location == sessionUnavailableLocation || location == loginLocation
          ? null
          : sessionUnavailableLocation;
    case SessionStatus.authenticated:
      break;
  }

  if (session.serverRole == 'employee' &&
      session.localExpiresAt != null &&
      !(now ?? DateTime.now()).toUtc().isBefore(
        session.localExpiresAt!.toUtc(),
      )) {
    return location == loginLocation ? null : loginLocation;
  }

  final roleValue = session.serverRole;
  if (roleValue == null || roleValue.trim().isEmpty) {
    return location == unsupportedAccessLocation
        ? null
        : unsupportedAccessLocation;
  }

  final resolution = const WorkspaceResolver().resolveServerRole(roleValue);
  final configuration = switch (resolution) {
    ResolvedWorkspace(:final configuration) => configuration,
    UnsupportedWorkspace() || InvalidWorkspace() => null,
  };
  final landing = switch (configuration?.type) {
    WorkspaceType.employeeStyle => configuration!.landingRoute,
    WorkspaceType.cashier =>
      hasActiveCashierShift == true
          ? cashierPosRoute
          : configuration!.landingRoute,
    null => null,
  };
  if (landing == null) {
    return location == unsupportedAccessLocation
        ? null
        : unsupportedAccessLocation;
  }

  if (location == '/' ||
      location == loginLocation ||
      location == sessionLoadingLocation ||
      location == sessionUnavailableLocation) {
    return landing;
  }
  if (location == unsupportedAccessLocation) return null;

  if (location == landing) return null;
  if (location.startsWith(configuration!.routePrefix)) {
    if (configuration.type == WorkspaceType.employeeStyle) return null;
    if (hasActiveCashierShift == true && location == cashierStandbyRoute) {
      return cashierPosRoute;
    }
    if (hasActiveCashierShift != true && location == cashierPosRoute) {
      return cashierStandbyRoute;
    }
    if (location == cashierStandbyRoute ||
        location == cashierPrinterRoute ||
        (hasActiveCashierShift == true && location == cashierPosRoute)) {
      return null;
    }
    return landing;
  }
  if (location.startsWith('/employee/') ||
      location.startsWith('/admin/') ||
      location.startsWith('/owner/') ||
      location.startsWith('/cashier/')) {
    return unsupportedAccessLocation;
  }
  return landing;
}
