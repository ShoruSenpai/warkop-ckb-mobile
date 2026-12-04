import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../data/cashier_models.dart';
import 'cashier_providers.dart';

Future<CashierShiftState?> showCashierPinDialog(BuildContext context) {
  return showDialog<CashierShiftState>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const CashierPinDialog(),
  );
}

class CashierPinDialog extends ConsumerStatefulWidget {
  const CashierPinDialog({super.key});

  @override
  ConsumerState<CashierPinDialog> createState() => _CashierPinDialogState();
}

class _CashierPinDialogState extends ConsumerState<CashierPinDialog> {
  final _startingCashController = TextEditingController();
  String _pin = '';
  bool _submitting = false;
  String? _errorMessage;
  List<CashierScheduleOption>? _ambiguousSchedules;
  int? _selectedScheduleId;

  @override
  void dispose() {
    _pin = '';
    _startingCashController.dispose();
    super.dispose();
  }

  void _appendDigit(String digit) {
    if (_submitting || _pin.length >= 10) return;
    setState(() {
      _pin += digit;
      _errorMessage = null;
    });
  }

  void _backspace() {
    if (_submitting || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _errorMessage = null;
    });
  }

  void _clearPin() {
    if (_submitting || _pin.isEmpty) return;
    setState(() {
      _pin = '';
      _errorMessage = null;
    });
  }

  void _cancel() {
    _pin = '';
    Navigator.of(context).pop();
  }

  Future<void> _submit({int? scheduleId}) async {
    if (_submitting) return;
    if (_pin.trim().isEmpty) {
      setState(() => _errorMessage = 'Masukkan PIN kasir terlebih dahulu.');
      return;
    }

    final rawCash = _startingCashController.text.trim();
    final startingCash = rawCash.isEmpty ? 0 : int.tryParse(rawCash);
    if (startingCash == null || startingCash < 0) {
      setState(() => _errorMessage = 'Modal awal harus berupa angka valid.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(cashierApiProvider)
          .openShift(
            pinCode: _pin,
            scheduleId: scheduleId ?? _selectedScheduleId,
            startingCash: startingCash,
          );
      _pin = '';
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on CashierAmbiguousScheduleException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _ambiguousSchedules = error.schedules;
        _selectedScheduleId = null;
        _errorMessage = null;
      });
    } on CashierRateLimitException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _pin = '';
        _errorMessage = error.userMessage;
      });
    } on ValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _pin = '';
        _errorMessage = _mapValidationError(error.code);
      });
    } on ConflictException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = error.code == 'ACTIVE_SHIFT_EXISTS'
            ? 'Masih terdapat shift kasir yang aktif.'
            : error.userMessage;
      });
    } on NetworkException {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Koneksi internet diperlukan untuk membuka shift.';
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
        _pin = '';
        _errorMessage = error.userMessage;
      });
    }
  }

  String _mapValidationError(String? code) => switch (code) {
    'INVALID_CASHIER_PIN' =>
      'PIN kasir tidak valid atau operator tidak memenuhi syarat.',
    'STORE_CLOSED' => 'Toko sedang tutup. Shift tidak dapat dibuka.',
    'NO_SCHEDULE_TODAY' => 'Karyawan tidak memiliki jadwal kerja hari ini.',
    'INVALID_SCHEDULE_SELECTION' =>
      'Jadwal yang dipilih tidak sesuai dengan jadwal hari ini.',
    _ => 'Data PIN atau jadwal tidak valid.',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final schedules = _ambiguousSchedules;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x5,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.feature),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.softPrimary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: FaIcon(
                        AppIcons.key,
                        size: 18,
                        color: AppColors.brandBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedules == null
                              ? 'Masukkan PIN Kasir'
                              : 'Pilih Jadwal Shift',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          schedules == null
                              ? 'Otorisasi pegawai untuk memulai shift.'
                              : 'Pilih salah satu jadwal kerja hari ini.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.x4),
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
              if (schedules != null) ...[
                for (final schedule in schedules) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.x2),
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () {
                              setState(() => _selectedScheduleId = schedule.id);
                              unawaited(_submit(scheduleId: schedule.id));
                            },
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.all(AppSpacing.x3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppRadius.control,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            schedule.shiftName ?? 'Shift #${schedule.id}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${schedule.scheduleDate ?? ''} · '
                            '${_shortTime(schedule.startTime)} - ${_shortTime(schedule.endTime)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.x2),
                TextButton(
                  onPressed: _submitting
                      ? null
                      : () => setState(() {
                          _ambiguousSchedules = null;
                          _selectedScheduleId = null;
                        }),
                  child: const Text('Kembali ke PIN'),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.x4,
                    vertical: AppSpacing.x3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_pin.isEmpty)
                        Text(
                          '••••••',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: colors.onSurfaceVariant.withValues(
                              alpha: 0.45,
                            ),
                            letterSpacing: 8,
                          ),
                        )
                      else
                        Text(
                          '•' * _pin.length,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            letterSpacing: 8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.x3),
                _PinPad(
                  enabled: !_submitting,
                  onDigit: _appendDigit,
                  onBackspace: _backspace,
                  onClear: _clearPin,
                ),
                const SizedBox(height: AppSpacing.x3),
                TextField(
                  controller: _startingCashController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Modal awal kasir (opsional)',
                    hintText: '0',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: AppSpacing.x4),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting ? null : _cancel,
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.x3),
                    Expanded(
                      child: FilledButton(
                        onPressed: _submitting || _pin.isEmpty
                            ? null
                            : () => unawaited(_submit()),
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Mulai Shift'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _shortTime(String? value) {
    if (value == null || value.length < 5) return '—';
    return value.substring(0, 5);
  }
}

class _PinPad extends StatelessWidget {
  const _PinPad({
    required this.enabled,
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
  });

  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Column(
      children: [
        for (final row in rows) ...[
          Row(
            children: [
              for (var i = 0; i < row.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.x2),
                Expanded(
                  child: _PinKeyButton(
                    label: row[i],
                    onPressed: enabled ? () => onDigit(row[i]) : null,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.x2),
        ],
        Row(
          children: [
            Expanded(
              child: _PinKeyButton(
                label: 'Hapus',
                onPressed: enabled ? onClear : null,
              ),
            ),
            const SizedBox(width: AppSpacing.x2),
            Expanded(
              child: _PinKeyButton(
                label: '0',
                onPressed: enabled ? () => onDigit('0') : null,
              ),
            ),
            const SizedBox(width: AppSpacing.x2),
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: enabled ? onBackspace : null,
                  child: const FaIcon(AppIcons.deleteLeft, size: 16),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PinKeyButton extends StatelessWidget {
  const _PinKeyButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
