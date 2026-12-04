import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:permission_handler/permission_handler.dart' as permissions;

import '../../../../shared/icons/app_icons.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../data/employee_attendance_services.dart';
import 'employee_attendance_check_in_controller.dart';

class EmployeeAttendanceCheckInPage extends ConsumerStatefulWidget {
  const EmployeeAttendanceCheckInPage({super.key});

  static const routePath = '/employee/attendance/check-in';

  @override
  ConsumerState<EmployeeAttendanceCheckInPage> createState() =>
      _EmployeeAttendanceCheckInPageState();
}

class _EmployeeAttendanceCheckInPageState
    extends ConsumerState<EmployeeAttendanceCheckInPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref
              .read(employeeAttendanceCheckInControllerProvider.notifier)
              .start(),
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(
      employeeAttendanceCheckInControllerProvider.notifier,
    );
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(controller.onAppPaused());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(controller.onAppResumed());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(employeeAttendanceCheckInControllerProvider);
    final controller = ref.read(
      employeeAttendanceCheckInControllerProvider.notifier,
    );
    final camera = ref
        .watch(employeeAttendanceCameraServiceProvider)
        .controller;
    return PopScope(
      canPop: state.phase != EmployeeAttendanceCheckInPhase.submitting,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Check-in presensi'),
          leading: state.phase == EmployeeAttendanceCheckInPhase.submitting
              ? null
              : IconButton(
                  tooltip: 'Kembali ke Presensi',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const FaIcon(AppIcons.back, size: 18),
                ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.x4),
                child: _content(context, state, controller, camera),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    EmployeeAttendanceCheckInState state,
    EmployeeAttendanceCheckInController controller,
    CameraController? camera,
  ) => switch (state.phase) {
    EmployeeAttendanceCheckInPhase.initial ||
    EmployeeAttendanceCheckInPhase.acquiringLocation ||
    EmployeeAttendanceCheckInPhase.initializingCamera => _loading(state),
    EmployeeAttendanceCheckInPhase.cameraReady => _cameraReady(
      context,
      state,
      controller,
      camera,
    ),
    EmployeeAttendanceCheckInPhase.capturing => _loading(state),
    EmployeeAttendanceCheckInPhase.awaitingConfirmation =>
      _awaitingConfirmation(context, state, controller),
    EmployeeAttendanceCheckInPhase.submitting => _loading(state),
    EmployeeAttendanceCheckInPhase.outcomeUnknown => _outcomeUnknown(
      context,
      state,
      controller,
    ),
    EmployeeAttendanceCheckInPhase.success => _success(context, state),
    EmployeeAttendanceCheckInPhase.error => _error(context, state, controller),
  };

  Widget _loading(EmployeeAttendanceCheckInState state) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: AppSpacing.x4),
        Text(
          state.message ?? 'Menyiapkan check-in…',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  Widget _cameraReady(
    BuildContext context,
    EmployeeAttendanceCheckInState state,
    EmployeeAttendanceCheckInController controller,
    CameraController? camera,
  ) {
    final position = state.location;
    return Column(
      children: [
        Expanded(
          child: Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.feature),
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: camera != null && camera.value.isInitialized
                    ? CameraPreview(camera)
                    : ColoredBox(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.x3),
        if (position != null) _locationSummary(context, position),
        const SizedBox(height: AppSpacing.x3),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: camera != null && camera.value.isInitialized
                ? controller.capture
                : null,
            icon: const FaIcon(FontAwesomeIcons.camera, size: 16),
            label: const Text('Ambil selfie'),
          ),
        ),
      ],
    );
  }

  Widget _awaitingConfirmation(
    BuildContext context,
    EmployeeAttendanceCheckInState state,
    EmployeeAttendanceCheckInController controller,
  ) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        width: 58,
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          shape: BoxShape.circle,
        ),
        child: FaIcon(
          FontAwesomeIcons.image,
          size: 23,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      const SizedBox(height: AppSpacing.x4),
      Text(
        'Selfie siap dikirim',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: AppSpacing.x2),
      Text(
        'Foto akan diproses dan diberi watermark oleh server setelah check-in berhasil.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      if (state.location != null) ...[
        const SizedBox(height: AppSpacing.x4),
        _locationSummary(context, state.location!),
      ],
      const SizedBox(height: AppSpacing.x5),
      OutlinedButton.icon(
        onPressed: controller.retake,
        icon: const FaIcon(FontAwesomeIcons.rotate, size: 15),
        label: const Text('Ambil ulang'),
      ),
      const SizedBox(height: AppSpacing.x2),
      FilledButton.icon(
        onPressed: controller.confirm,
        icon: const FaIcon(FontAwesomeIcons.clipboardCheck, size: 15),
        label: const Text('Konfirmasi check-in'),
      ),
    ],
  );

  Widget _locationSummary(
    BuildContext context,
    EmployeeAttendancePosition position,
  ) => Container(
    padding: const EdgeInsets.all(AppSpacing.x3),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
    child: Text(
      'Lokasi perangkat: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}\n'
      'Akurasi GPS: ±${position.accuracy.toStringAsFixed(0)} m',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );

  Widget _outcomeUnknown(
    BuildContext context,
    EmployeeAttendanceCheckInState state,
    EmployeeAttendanceCheckInController controller,
  ) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      FaIcon(
        AppIcons.warning,
        size: 42,
        color: Theme.of(context).colorScheme.error,
      ),
      const SizedBox(height: AppSpacing.x3),
      Text(
        state.message ?? 'Status check-in belum diketahui.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: AppSpacing.x4),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: controller.refreshStatus,
          child: const Text('Periksa status dari server'),
        ),
      ),
    ],
  );

  Widget _success(BuildContext context, EmployeeAttendanceCheckInState state) {
    final attendance = state.attendance ?? const <String, Object?>{};
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FaIcon(
          AppIcons.solidCircleCheck,
          size: 56,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: AppSpacing.x3),
        Text(
          state.statusRecovery
              ? 'Presensi aktif di server'
              : 'Check-in berhasil',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.x2),
        Text(
          state.message ?? 'Presensi tercatat di server.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.x4),
        if (attendance['attendance_date'] is String)
          Text(
            'Tanggal: ${attendance['attendance_date']}',
            textAlign: TextAlign.center,
          ),
        if (attendance['clock_in'] is String)
          Text(
            'Jam masuk: ${attendance['clock_in']}',
            textAlign: TextAlign.center,
          ),
        if (attendance['status'] is String)
          Text('Status: ${attendance['status']}', textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.x5),
        FilledButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Kembali ke Presensi'),
        ),
      ],
    );
  }

  Widget _error(
    BuildContext context,
    EmployeeAttendanceCheckInState state,
    EmployeeAttendanceCheckInController controller,
  ) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      FaIcon(
        AppIcons.locationOff,
        size: 42,
        color: Theme.of(context).colorScheme.error,
      ),
      const SizedBox(height: AppSpacing.x3),
      Text(
        state.message ?? 'Check-in belum dapat dilanjutkan.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: AppSpacing.x4),
      if (state.settingsTarget != null)
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => _openSettings(state.settingsTarget!),
            child: const Text('Buka pengaturan'),
          ),
        )
      else
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: controller.retryStart,
            child: const Text('Coba lagi'),
          ),
        ),
    ],
  );

  Future<void> _openSettings(EmployeeAttendanceSettingsTarget target) async {
    if (target == EmployeeAttendanceSettingsTarget.location) {
      await geo.Geolocator.openLocationSettings();
    } else {
      await permissions.openAppSettings();
    }
  }
}
