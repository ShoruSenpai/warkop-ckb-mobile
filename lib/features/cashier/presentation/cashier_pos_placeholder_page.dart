import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../app/responsive/device_classification.dart';
import '../../../app/responsive/responsive_builder.dart';
import '../../../app/workspace/workspace_resolver.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_error_view.dart';
import '../../employee/presentation/employee_cached_data_notice.dart';
import '../../employee/presentation/employee_design_components.dart';
import '../../employee/presentation/employee_pull_to_refresh.dart';
import '../data/cashier_models.dart';
import 'cashier_currency_formatter.dart';
import 'cashier_providers.dart';

class CashierPosPlaceholderPage extends ConsumerWidget {
  const CashierPosPlaceholderPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerId = ref.watch(cashierOwnerProvider);
    if (ownerId == null) {
      return const AppErrorView(
        message: 'Sesi kasir tidak tersedia. Masuk kembali untuk membuka data.',
      );
    }

    final shiftAsync = ref.watch(cashierCurrentShiftProvider(ownerId));
    final shiftResult = shiftAsync.value;
    final shiftState = shiftResult?.data;
    final shift = shiftState?.shift;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return EmployeePullToRefresh(
      onRefresh: () => refreshCashierStandbyData(ref, ownerId),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmployeeHeaderBody(
            header: EmployeePageHeading(
              title: 'Kasir Aktif',
              eyebrow: 'Workspace Kasir',
              subtitle: 'Shift kasir sedang berjalan. Modul POS penuh tersedia pada Stage 6.2.',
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
                icon: AppIcons.solidCircleCheck,
                label: shiftState?.isActive == true
                    ? 'Shift Aktif'
                    : 'Menunggu Status',
              ),
            ),
            body: ResponsiveBuilder(
              builder: (context, windowClass) {
                if (shiftResult == null && shiftAsync.hasError) {
                  return AppErrorView(
                    message: _safeMessage(shiftAsync.error ?? Exception()),
                    onRetry: () =>
                        ref.invalidate(cashierCurrentShiftProvider(ownerId)),
                  );
                }
                if (shiftResult == null) {
                  return const LinearProgressIndicator();
                }
                if (shift == null || !shiftState!.isActive) {
                  return EmployeeSectionCard(
                    title: 'Shift Tidak Aktif',
                    icon: AppIcons.warning,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Tidak ada shift kasir aktif. Kembali ke halaman Standby untuk memulai shift.',
                        ),
                        const SizedBox(height: AppSpacing.x4),
                        FilledButton(
                          onPressed: () => context.go(cashierStandbyRoute),
                          child: const Text('Kembali ke Standby'),
                        ),
                      ],
                    ),
                  );
                }

                final shiftCard = _ActiveShiftCard(shift: shift);
                final actionCard = EmployeeSectionCard(
                  title: 'Operasional POS (Stage 6.2)',
                  icon: AppIcons.receipt,
                  accentColor: AppColors.brandBlue,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const EmployeeInsetBox(
                        child: Text(
                          'Halaman transaksi POS lengkap, keranjang, pembayaran, dan printer struk akan diimplementasikan pada tahap berikutnya.',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.x4),
                      FilledButton.icon(
                        onPressed: () =>
                            _confirmCloseShift(context, ref, ownerId),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: colors.error,
                          foregroundColor: colors.onError,
                        ),
                        icon: const FaIcon(AppIcons.stop, size: 15),
                        label: const Text('Tutup Shift'),
                      ),
                    ],
                  ),
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (shiftResult.isOffline) ...[
                      EmployeeCachedDataNotice(cachedAt: shiftResult.cachedAt),
                      const SizedBox(height: AppSpacing.x4),
                    ],
                    if (windowClass == WindowClass.expanded)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: shiftCard),
                          const SizedBox(width: AppSpacing.x5),
                          Expanded(flex: 5, child: actionCard),
                        ],
                      )
                    else ...[
                      shiftCard,
                      const SizedBox(height: AppSpacing.x4),
                      actionCard,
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

  Future<void> _confirmCloseShift(
    BuildContext context,
    WidgetRef ref,
    String ownerId,
  ) async {
    final closed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CloseShiftConfirmDialog(ownerId: ownerId),
    );
    if (closed == true && context.mounted) {
      context.go(cashierStandbyRoute);
    }
  }

  String _safeMessage(Object error) => error is AppException
      ? error.userMessage
      : 'Status shift belum dapat dimuat.';
}

class _ActiveShiftCard extends StatelessWidget {
  const _ActiveShiftCard({required this.shift});

  final CashierShift shift;

  @override
  Widget build(BuildContext context) {
    final schedule = shift.schedule;
    final operator = shift.cashier;
    return EmployeeSectionCard(
      title: 'Informasi Shift Aktif',
      icon: AppIcons.idCard,
      highlighted: true,
      accentColor: AppColors.statusSuccess,
      child: EmployeeInsetBox(
        child: Wrap(
          spacing: AppSpacing.x6,
          runSpacing: AppSpacing.x3,
          children: [
            EmployeeInfoField(label: 'Kasir', value: operator?.fullName ?? '—'),
            EmployeeInfoField(
              label: 'Kode',
              value: operator?.employeeCode ?? '—',
            ),
            EmployeeInfoField(
              label: 'Jadwal',
              value: schedule?.shiftName ?? '—',
            ),
            EmployeeInfoField(
              label: 'Mulai',
              value: _formatTime(shift.startTime),
            ),
            EmployeeInfoField(
              label: 'Modal awal',
              value: _formatRupiah(shift.startingCash),
            ),
            EmployeeInfoField(
              label: 'Penjualan tunai',
              value: _formatRupiah(shift.totalSalesCash),
            ),
            EmployeeInfoField(
              label: 'QRIS',
              value: _formatRupiah(shift.totalSalesQris),
            ),
            EmployeeInfoField(
              label: 'Transfer',
              value: _formatRupiah(shift.totalSalesTransfer),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(String? iso) {
    if (iso == null) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    return '${wib.hour.toString().padLeft(2, '0')}:'
        '${wib.minute.toString().padLeft(2, '0')} WIB';
  }

  String _formatRupiah(int value) => formatRupiah(value);
}

class _CloseShiftConfirmDialog extends ConsumerStatefulWidget {
  const _CloseShiftConfirmDialog({required this.ownerId});

  final String ownerId;

  @override
  ConsumerState<_CloseShiftConfirmDialog> createState() =>
      _CloseShiftConfirmDialogState();
}

class _CloseShiftConfirmDialogState
    extends ConsumerState<_CloseShiftConfirmDialog> {
  final _endingCashController = TextEditingController();
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _endingCashController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final raw = _endingCashController.text.trim();
    final endingCash = raw.isEmpty ? null : int.tryParse(raw);
    if (raw.isNotEmpty && (endingCash == null || endingCash < 0)) {
      setState(() => _errorMessage = 'Kas akhir harus berupa angka valid.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(cashierApiProvider).closeShift(endingCash: endingCash);
      await refreshCashierStandbyData(ref, widget.ownerId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ConflictException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.code == 'NO_ACTIVE_SHIFT'
            ? 'Tidak ada shift kasir aktif untuk ditutup.'
            : error.userMessage;
      });
    } on NetworkException {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Koneksi internet diperlukan untuk menutup shift.';
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Koneksi ke server melewati batas waktu.';
      });
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.userMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x5,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.feature),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tutup Shift Kasir',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.x2),
              Text(
                'Setelah shift ditutup, perangkat akan kembali ke mode Standby tanpa logout terminal.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.x3),
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.x3),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.x3),
              ],
              TextField(
                controller: _endingCashController,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Kas akhir (opsional)',
                  hintText: 'Otomatis jika dikosongkan',
                  prefixText: 'Rp ',
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x3),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submitting
                          ? null
                          : () => unawaited(_submit()),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.error,
                        foregroundColor: colors.onError,
                      ),
                      child: _submitting
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.onError,
                              ),
                            )
                          : const Text('Tutup Shift'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
