import 'dart:async' as async;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../core/config/app_config_provider.dart';
import '../../../../core/errors/app_exception.dart' as errors;
import '../../../../shared/icons/app_icons.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_error_view.dart';
import '../../data/employee_read_models.dart';
import '../../presentation/employee_cached_data_notice.dart';
import '../../presentation/employee_design_components.dart';
import '../../presentation/employee_read_providers.dart';

class EmployeeAttendanceDetailDialog extends ConsumerWidget {
  const EmployeeAttendanceDetailDialog({
    required this.ownerId,
    required this.attendanceId,
    super.key,
  });

  final String ownerId;
  final int attendanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = (ownerId: ownerId, attendanceId: attendanceId);
    final latest = ref.watch(employeeAttendanceDetailReadProvider(request));
    final cached = ref.watch(
      employeeAttendanceDetailCachedReadProvider(request),
    );
    final cachedResult = cached.value;
    final serverResult = latest.value;
    final blockingError = latest.hasError && !_isNetworkError(latest.error);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x6,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.feature),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: FaIcon(
                    AppIcons.clipboardCheck,
                    color: Theme.of(context).colorScheme.primary,
                    size: 21,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.x3),
              Text(
                'Detail presensi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.x2),
              Flexible(
                child: SingleChildScrollView(
                  child: blockingError
                      ? _error(context, latest.error)
                      : serverResult != null
                      ? _resource(context, serverResult.data)
                      : cachedResult != null
                      ? _resource(
                          context,
                          cachedResult.data,
                          cachedAt: cachedResult.cachedAt,
                          synchronizing: latest.isLoading,
                        )
                      : latest.hasError
                      ? _error(context, latest.error)
                      : _loading(context),
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Tutup'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resource(
    BuildContext context,
    Map<String, Object?> resource, {
    DateTime? cachedAt,
    bool synchronizing = false,
  }) {
    final item = EmployeeAttendanceReadModel.fromResource(resource);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cachedAt != null) ...[
          EmployeeCachedDataNotice(cachedAt: cachedAt),
          const SizedBox(height: AppSpacing.x2),
        ] else if (synchronizing) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: AppSpacing.x2),
          Text(
            'Memuat pembaruan dari server…',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (item.selfieImageUrl != null) ...[
          _AttendancePhotoPreview(imageUrl: item.selfieImageUrl!),
          const SizedBox(height: AppSpacing.x3),
        ],
        if (item.employeeFullName != null || item.employeeCode != null)
          EmployeeSectionCard(
            title: item.employeeFullName ?? 'Data pegawai',
            icon: AppIcons.navProfile,
            child: Wrap(
              spacing: AppSpacing.x4,
              runSpacing: AppSpacing.x3,
              children: [
                if (item.employeeCode != null)
                  EmployeeInfoField(
                    label: 'Kode pegawai',
                    value: item.employeeCode!,
                  ),
                if (item.employeeFullName != null)
                  EmployeeInfoField(
                    label: 'Nama',
                    value: item.employeeFullName!,
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.x2),
        EmployeeSectionCard(
          title: 'Data dari server',
          icon: AppIcons.clock,
          child: Wrap(
            spacing: AppSpacing.x4,
            runSpacing: AppSpacing.x3,
            children: [
              if (item.id != null)
                EmployeeInfoField(
                  label: 'ID presensi',
                  value: item.id.toString(),
                ),
              if (item.attendanceDate != null)
                EmployeeInfoField(
                  label: 'Tanggal',
                  value: _formatDate(item.attendanceDate!),
                ),
              if (item.clockIn != null)
                EmployeeInfoField(
                  label: 'Masuk',
                  value: _formatTime(item.clockIn!),
                ),
              EmployeeInfoField(
                label: 'Pulang',
                value: item.clockOut == null
                    ? '-'
                    : _formatTime(item.clockOut!),
              ),
              if (item.attendanceType != null)
                EmployeeInfoField(label: 'Jenis', value: item.attendanceType!),
              if (item.status != null)
                EmployeeInfoField(label: 'Status', value: item.status!),
              if (item.latitude != null)
                EmployeeInfoField(label: 'Latitude', value: item.latitude!),
              if (item.longitude != null)
                EmployeeInfoField(label: 'Longitude', value: item.longitude!),
              if (item.isVerifiedByAdmin != null)
                EmployeeInfoField(
                  label: 'Verifikasi admin',
                  value: item.isVerifiedByAdmin!
                      ? 'Terverifikasi'
                      : 'Belum diverifikasi',
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _loading(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.x8),
    child: Column(
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: AppSpacing.x3),
        Text(
          'Mengambil detail presensi dari server…',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );

  Widget _error(BuildContext context, Object? error) => AppErrorView(
    message: error is errors.AppException
        ? error.userMessage
        : 'Detail presensi belum dapat dimuat.',
  );

  bool _isNetworkError(Object? error) =>
      error is errors.NetworkException || error is async.TimeoutException;

  String _formatDate(String value) {
    final parts = value.split('-');
    return parts.length == 3 ? '${parts[2]}/${parts[1]}/${parts[0]}' : value;
  }

  String _formatTime(String value) {
    final time = value.contains('T') ? value.split('T').last : value;
    final local = time.replaceAll(RegExp(r'[+-]\d{2}:?\d{2}$'), '');
    return local.length >= 5 ? '${local.substring(0, 5)} WIB' : value;
  }
}

class _AttendancePhotoPreview extends ConsumerStatefulWidget {
  const _AttendancePhotoPreview({required this.imageUrl});

  final String imageUrl;

  @override
  ConsumerState<_AttendancePhotoPreview> createState() =>
      _AttendancePhotoPreviewState();
}

class _AttendancePhotoPreviewState
    extends ConsumerState<_AttendancePhotoPreview> {
  int _reloadToken = 0;

  String _resolveUrl() {
    final raw = widget.imageUrl.trim();
    final parsed = Uri.tryParse(raw);
    if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
      return raw;
    }
    try {
      final base = Uri.tryParse(ref.read(appConfigProvider).apiBaseUrl);
      if (base != null && base.hasScheme && base.host.isNotEmpty) {
        return base.resolve(raw).toString();
      }
    } on Object {
      // Fall back to raw URL if AppConfig is not available in test scope.
    }
    return raw;
  }

  String _describeImageError(Object error) {
    if (error is NetworkImageLoadException) {
      final code = error.statusCode;
      if (code == 401 || code == 403) {
        return 'Server menolak akses gambar (HTTP $code).';
      }
      if (code == 404) {
        return 'File foto tidak ditemukan di server (HTTP 404).';
      }
      return 'Gagal mengunduh foto dari server (HTTP $code).';
    }
    final text = error.toString();
    if (text.contains('No host specified')) {
      return 'URL foto tidak lengkap (tanpa host).';
    }
    if (text.contains('HandshakeException') || text.contains('CERTIFICATE')) {
      return 'Sertifikat SSL/HTTPS tidak valid.';
    }
    if (text.contains('SocketException') || text.contains('Failed host lookup')) {
      return 'Gagal terhubung ke server foto. Periksa koneksi internet.';
    }
    return 'Foto presensi dari backend gagal dimuat. Periksa sambungan internet.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final resolvedUrl = _resolveUrl();
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: AspectRatio(
          aspectRatio: 9 / 16,
          child: Image.network(
            resolvedUrl,
            key: ValueKey('$resolvedUrl#$_reloadToken'),
            fit: BoxFit.contain,
            cacheWidth: 720,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(child: CircularProgressIndicator()),
            errorBuilder: (context, error, stackTrace) => Padding(
              padding: const EdgeInsets.all(AppSpacing.x4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FaIcon(AppIcons.warning, size: 28, color: colors.error),
                  const SizedBox(height: AppSpacing.x2),
                  Text(
                    _describeImageError(error),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _reloadToken++),
                    icon: const FaIcon(AppIcons.imagePreview, size: 14),
                    label: const Text('Muat ulang foto'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
