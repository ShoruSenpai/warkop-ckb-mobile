import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../features/foundation_preview/presentation/foundation_preview_page.dart';
import '../../features/foundation_preview/presentation/responsive_design_preview_page.dart';
import '../../features/cashier/presentation/cashier_standby_page.dart';
import '../../features/employee/attendance/presentation/employee_attendance_page.dart';
import '../../features/employee/attendance/presentation/employee_attendance_check_in_page.dart';
import '../../features/employee/home/presentation/employee_home_page.dart';
import '../../features/employee/profile/presentation/employee_profile_page.dart';
import '../../features/employee/schedule/presentation/employee_schedule_detail_page.dart';
import '../workspace/workspace_entry_page.dart';
import '../workspace/workspace_role.dart';
import 'navigation_item.dart';
import 'workspace_route_definition.dart';

abstract final class NavigationRegistry {
  static const employeeHome = WorkspaceRouteDefinition(
    name: 'employee-home-preview',
    navigation: NavigationItem(
      location: '/employee/home',
      label: 'Home',
      icon: FontAwesomeIcons.house,
      order: 0,
      workspace: WorkspaceRole.employee,
    ),
    pageBuilder: _employeeHome,
  );

  static const employeeAttendance = WorkspaceRouteDefinition(
    name: 'employee-attendance-preview',
    navigation: NavigationItem(
      location: '/employee/attendance',
      label: 'Presensi',
      icon: FontAwesomeIcons.clipboardCheck,
      selectedIcon: FontAwesomeIcons.camera,
      order: 1,
      workspace: WorkspaceRole.employee,
    ),
    pageBuilder: _employeeAttendancePreview,
  );

  static const employeeProfile = WorkspaceRouteDefinition(
    name: 'employee-profile-preview',
    navigation: NavigationItem(
      location: '/employee/profile',
      label: 'Profile',
      icon: FontAwesomeIcons.user,
      order: 2,
      workspace: WorkspaceRole.employee,
    ),
    pageBuilder: _employeeProfile,
  );

  static const employeeScheduleDetail = WorkspaceRouteDefinition(
    name: 'employee-schedule-detail',
    navigation: NavigationItem(
      location: '/employee/schedules/:scheduleId',
      label: 'Detail jadwal',
      icon: FontAwesomeIcons.calendarDays,
      order: 3,
      workspace: WorkspaceRole.employee,
      isVisible: false,
    ),
    pageBuilder: _employeeScheduleDetail,
  );

  static const employeeAttendanceCheckIn = WorkspaceRouteDefinition(
    name: 'employee-attendance-check-in',
    navigation: NavigationItem(
      location: '/employee/attendance/check-in',
      label: 'Check-in',
      icon: FontAwesomeIcons.camera,
      order: 4,
      workspace: WorkspaceRole.employee,
      isVisible: false,
    ),
    pageBuilder: _employeeAttendanceCheckIn,
  );

  static const previewHiddenItem = WorkspaceRouteDefinition(
    name: 'employee-hidden-preview-detail',
    navigation: NavigationItem(
      location: '/employee/preview-detail',
      label: 'Detail preview',
      icon: FontAwesomeIcons.fileLines,
      order: 3,
      workspace: WorkspaceRole.employee,
      isVisible: false,
    ),
    pageBuilder: _employeeDetailPreview,
    useWorkspaceShell: false,
  );

  static const responsiveDesignPreview = WorkspaceRouteDefinition(
    name: 'employee-responsive-preview',
    navigation: NavigationItem(
      location: '/employee/responsive-preview',
      label: 'Preview responsive',
      icon: FontAwesomeIcons.tabletScreenButton,
      order: 4,
      workspace: WorkspaceRole.employee,
      isVisible: false,
    ),
    pageBuilder: _responsiveDesignPreview,
    developmentOnly: true,
  );

  static const adminHome = WorkspaceRouteDefinition(
    name: 'admin-workspace-entry',
    navigation: NavigationItem(
      location: '/admin/home',
      label: 'Beranda Admin',
      icon: FontAwesomeIcons.userGear,
      order: 0,
      workspace: WorkspaceRole.admin,
      isVisible: false,
    ),
    pageBuilder: _adminHome,
  );

  static const ownerHome = WorkspaceRouteDefinition(
    name: 'owner-workspace-entry',
    navigation: NavigationItem(
      location: '/owner/home',
      label: 'Beranda Owner',
      icon: FontAwesomeIcons.award,
      order: 0,
      workspace: WorkspaceRole.owner,
      isVisible: false,
    ),
    pageBuilder: _ownerHome,
  );

  static const cashierStandby = WorkspaceRouteDefinition(
    name: 'cashier-standby',
    navigation: NavigationItem(
      location: '/cashier/standby',
      label: 'Rest / Standby',
      icon: FontAwesomeIcons.cashRegister,
      order: 0,
      workspace: WorkspaceRole.cashier,
      isVisible: false,
    ),
    pageBuilder: _cashierStandby,
  );

  static const List<WorkspaceRouteDefinition> employeeRoutes = [
    employeeHome,
    employeeAttendance,
    employeeProfile,
    employeeScheduleDetail,
    employeeAttendanceCheckIn,
    previewHiddenItem,
    responsiveDesignPreview,
  ];

  static const List<WorkspaceRouteDefinition> employeePrimaryRoutes = [
    employeeHome,
    employeeAttendance,
    employeeProfile,
  ];

  static List<WorkspaceRouteDefinition> routesFor(WorkspaceRole workspace) {
    return switch (workspace) {
      WorkspaceRole.employee => employeeRoutes,
      WorkspaceRole.cashier => const [cashierStandby],
      WorkspaceRole.admin => const [adminHome],
      WorkspaceRole.owner => const [ownerHome],
    };
  }

  static List<NavigationItem> visibleFor(WorkspaceRole workspace) {
    return visibleFrom(
      routesFor(workspace)
          .where((route) => route.workspace == workspace)
          .map((route) => route.navigation),
    );
  }

  static List<NavigationItem> visibleFrom(Iterable<NavigationItem> items) {
    return items.where((item) => item.isVisible).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
  }

  static Widget _employeeHome(BuildContext context) => const EmployeeHomePage();

  static Widget _employeeAttendancePreview(BuildContext context) {
    return const EmployeeAttendancePage();
  }

  static Widget _employeeProfile(BuildContext context) =>
      const EmployeeProfilePage();

  static Widget _employeeScheduleDetail(BuildContext context) =>
      const EmployeeScheduleDetailPage();

  static Widget _employeeAttendanceCheckIn(BuildContext context) =>
      const EmployeeAttendanceCheckInPage();

  static Widget _employeeDetailPreview(BuildContext context) {
    return const FoundationPreviewPage(sectionTitle: 'Detail preview');
  }

  static Widget _responsiveDesignPreview(BuildContext context) =>
      const ResponsiveDesignPreviewPage();

  static Widget _adminHome(BuildContext context) =>
      const WorkspaceEntryPage(title: 'Beranda Admin');

  static Widget _ownerHome(BuildContext context) =>
      const WorkspaceEntryPage(title: 'Beranda Owner');

  static Widget _cashierStandby(BuildContext context) =>
      const CashierStandbyPage();
}
