import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../app/navigation/navigation_registry.dart';
import '../../../app/responsive/device_classification.dart';
import '../../../app/responsive/responsive_builder.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_error_view.dart';
import '../../employee/presentation/employee_cached_data_notice.dart';
import '../../employee/presentation/employee_design_components.dart';
import '../../employee/presentation/employee_pull_to_refresh.dart';
import '../data/cashier_models.dart';
import '../data/cashier_read_repository.dart';
import 'cashier_pin_dialog.dart';
import 'cashier_providers.dart';
import 'cashier_terminal_logout_dialog.dart';

class CashierStandbyPage extends ConsumerWidget {
  const CashierStandbyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId = ref.watch(cashierOwnerProvider);
    final storeAsync = ownerId == null
        ? const AsyncValue<CashierReadResult<StoreOperationStatus>>.loading()
        : ref.watch(cashierStoreStatusProvider(ownerId));
    final shiftAsync = ownerId == null
        ? const AsyncValue<CashierReadResult<CashierShiftState>>.loading()
        : ref.watch(cashierCurrentShiftProvider(ownerId));

    final storeResult = storeAsync.value;
    final shiftResult = shiftAsync.value;
    final storeStatus = storeResult?.data;
    final shiftState = shiftResult?.data;

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isOfflineData =
        (storeResult?.isOffline ?? false) || (shiftResult?.isOffline ?? false);

    final pillLabel = shiftState?.isActive == true
        ? 'Shift aktif'
        : storeStatus == null
        ? 'Kasir siaga'
        : storeStatus.isOpen
        ? 'Toko buka'
        : 'Toko tutup';

    return EmployeePullToRefresh(
      onRefresh: ownerId == null
          ? () async {}
          : () => refreshCashierStandbyData(ref, ownerId),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmployeeHeaderBody(
            header: EmployeePageHeading(
              title: 'Rest / Standby',
              eyebrow: 'Workspace Kasir',
              subtitle: 'Mode siaga sebelum shift kasir dibuka.',
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.onPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: FaIcon(
                    AppIcons.cashierWorkspace,
                    size: 20,
                    color: colors.onPrimary,
                  ),
                ),
              ),
              pill: EmployeeHeaderPill(
                icon: AppIcons.circleCheck,
                label: pillLabel,
              ),
            ),
            body: ownerId == null
                ? const _StaticStandbyFallback()
                : ResponsiveBuilder(
                    builder: (context, windowClass) {
                      final storeCard = _StoreStatusCard(
                        storeAsync: storeAsync,
                        onRetry: () =>
                            ref.invalidate(cashierStoreStatusProvider(ownerId)),
                      );
                      final shiftCard = _CashierStatusCard(
                        shiftAsync: shiftAsync,
                        storeResult: storeResult,
                        onRetry: () => ref.invalidate(
                          cashierCurrentShiftProvider(ownerId),
                        ),
                        onStartShift: () =>
                            _handleStartShift(context, ref, ownerId),
                        onOpenPos: () =>
                            context.go(NavigationRegistry.cashierPos.location),
                        onTerminalLogout: () => _handleTerminalLogout(context),
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isOfflineData) ...[
                            EmployeeCachedDataNotice(
                              cachedAt:
                                  storeResult?.cachedAt ??
                                  shiftResult!.cachedAt,
                            ),
                            const SizedBox(height: AppSpacing.x4),
                          ],
                          if (windowClass == WindowClass.expanded)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 5, child: storeCard),
                                const SizedBox(width: AppSpacing.x5),
                                Expanded(flex: 6, child: shiftCard),
                              ],
                            )
                          else ...[
                            storeCard,
                            const SizedBox(height: AppSpacing.x4),
                            shiftCard,
                          ],
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleStartShift(
    BuildContext context,
    WidgetRef ref,
    String ownerId,
  ) async {
    final opened = await showCashierPinDialog(context);
    if (opened == null || !context.mounted) return;
    await refreshCashierStandbyData(ref, ownerId);
    if (!context.mounted) return;
    if (opened.isActive) {
      context.go(NavigationRegistry.cashierPos.location);
    }
  }

  Future<void> _handleTerminalLogout(BuildContext context) async {
    await showCashierTerminalLogoutDialog(context);
  }
}

class _StoreStatusCard extends StatelessWidget {
  const _StoreStatusCard({required this.storeAsync, required this.onRetry});

  final AsyncValue<CashierReadResult<StoreOperationStatus>> storeAsync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final result = storeAsync.value;
    final status = result?.data;

    return EmployeeSectionCard(
      title: 'Status operasional toko',
      icon: AppIcons.store,
      accentColor: status == null
          ? null
          : status.isOpen
          ? AppColors.statusSuccess
          : AppColors.error,
      child: switch (status) {
        final data? => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EmployeeInsetBox(
              child: Wrap(
                spacing: AppSpacing.x6,
                runSpacing: AppSpacing.x3,
                children: [
                  EmployeeInfoField(label: 'Status', value: _statusLabel(data)),
                  if (data.operationMode != null)
                    EmployeeInfoField(
                      label: 'Mode',
                      value: data.operationMode == 'manual'
                          ? 'Manual'
                          : 'Otomatis',
                    ),
                  if (data.openTime != null && data.closeTime != null)
                    EmployeeInfoField(
                      label: 'Jam operasional',
                      value:
                          '${_shortTime(data.openTime)} - ${_shortTime(data.closeTime)} WIB',
                    ),
                ],
              ),
            ),
            if (data.reason != null) ...[
              const SizedBox(height: AppSpacing.x3),
              Text(
                data.reason!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (result!.isOffline) ...[
              const SizedBox(height: AppSpacing.x2),
              Text(
                'Status toko belum dapat diverifikasi langsung ke server.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
        null when storeAsync.hasError => AppErrorView(
          message:
              'Status toko belum dapat diverifikasi. ${_safeError(storeAsync.error)}',
          onRetry: onRetry,
        ),
        null => const LinearProgressIndicator(),
      },
    );
  }

  String _statusLabel(StoreOperationStatus status) {
    if (status.isOpen) return 'Toko Buka';
    return switch (status.operationalStatus) {
      'force_closed' => 'Tutup Sementara',
      'unconfigured' => 'Belum Dikonfigurasi',
      _ => 'Toko Tutup',
    };
  }

  String _shortTime(String? value) {
    if (value == null || value.length < 5) return '—';
    return value.substring(0, 5);
  }

  String _safeError(Object? error) => error is AppException
      ? error.userMessage
      : 'Periksa koneksi internet Anda.';
}

class _CashierStatusCard extends StatelessWidget {
  const _CashierStatusCard({
    required this.shiftAsync,
    required this.storeResult,
    required this.onRetry,
    required this.onStartShift,
    required this.onOpenPos,
    required this.onTerminalLogout,
  });

  final AsyncValue<CashierReadResult<CashierShiftState>> shiftAsync;
  final CashierReadResult<StoreOperationStatus>? storeResult;
  final VoidCallback onRetry;
  final VoidCallback onStartShift;
  final VoidCallback onOpenPos;
  final VoidCallback onTerminalLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final shiftResult = shiftAsync.value;
    final shiftState = shiftResult?.data;
    final activeShift = shiftState?.shift;

    final canOpenShift =
        shiftResult != null &&
        !shiftResult.isOffline &&
        storeResult != null &&
        !storeResult!.isOffline &&
        storeResult!.data.isOpen &&
        shiftState != null &&
        !shiftState.isActive;

    final hasActiveShift = shiftState?.isActive == true;

    return EmployeeSectionCard(
      title: 'Status kasir & perangkat',
      icon: AppIcons.cashierWorkspace,
      highlighted: true,
      accentColor: AppColors.brandBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shiftResult == null && shiftAsync.hasError) ...[
            AppErrorView(
              message: shiftAsync.error is AppException
                  ? (shiftAsync.error! as AppException).userMessage
                  : 'Status shift belum dapat diverifikasi.',
              onRetry: onRetry,
            ),
            const SizedBox(height: AppSpacing.x4),
          ] else if (shiftResult == null) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: AppSpacing.x4),
          ] else ...[
            EmployeeInsetBox(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.softPrimary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: FaIcon(
                        hasActiveShift
                            ? AppIcons.solidCircleCheck
                            : AppIcons.mugHot,
                        size: 18,
                        color: hasActiveShift
                            ? AppColors.statusSuccess
                            : AppColors.brandBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasActiveShift
                              ? 'Shift Kasir Aktif'
                              : 'Mode Standby Aktif',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.x1),
                        Text(
                          hasActiveShift
                              ? '${activeShift?.cashier?.fullName ?? 'Kasir'} · '
                                    '${activeShift?.schedule?.shiftName ?? 'Shift aktif'}'
                              : canOpenShift
                              ? 'Kasir siap. Masukkan PIN pegawai untuk memulai shift.'
                              : 'Shift baru hanya dapat dibuka saat online dan toko dalam kondisi buka.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.x4),
          ],
          if (hasActiveShift)
            FilledButton.icon(
              onPressed: onOpenPos,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const FaIcon(AppIcons.play, size: 14),
              label: const Text('Buka Kasir Aktif'),
            )
          else
            FilledButton.icon(
              onPressed: canOpenShift ? onStartShift : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const FaIcon(AppIcons.key, size: 14),
              label: const Text('Mulai Shift'),
            ),
          const SizedBox(height: AppSpacing.x3),
          OutlinedButton.icon(
            onPressed: hasActiveShift ? null : onTerminalLogout,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              foregroundColor: colors.error,
              side: BorderSide(
                color: hasActiveShift
                    ? colors.outlineVariant
                    : colors.error.withValues(alpha: 0.65),
              ),
            ),
            icon: const FaIcon(AppIcons.powerOff, size: 14),
            label: const Text('Logout Terminal'),
          ),
          if (hasActiveShift) ...[
            const SizedBox(height: AppSpacing.x2),
            Text(
              'Tutup shift aktif terlebih dahulu sebelum melakukan logout terminal.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StaticStandbyFallback extends StatelessWidget {
  const _StaticStandbyFallback();

  @override
  Widget build(BuildContext context) {
    return EmployeeSectionCard(
      title: 'Status kasir',
      icon: AppIcons.cashierWorkspace,
      highlighted: true,
      child: EmployeeInsetBox(
        child: Text(
          'Mode Standby Aktif. Masuk sebagai perangkat Cashier untuk memuat status toko dan shift.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}
