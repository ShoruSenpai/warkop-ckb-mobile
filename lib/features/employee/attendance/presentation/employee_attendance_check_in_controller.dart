import 'dart:async' as async;
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../data/employee_attendance_services.dart';
import '../data/employee_attendance_image_processor.dart';
import '../../presentation/employee_read_providers.dart';

enum EmployeeAttendanceCheckInPhase {
  initial,
  acquiringLocation,
  initializingCamera,
  cameraReady,
  capturing,
  awaitingConfirmation,
  submitting,
  outcomeUnknown,
  success,
  error,
}

enum EmployeeAttendanceSettingsTarget { app, location }

class EmployeeAttendanceCheckInState {
  const EmployeeAttendanceCheckInState({
    this.phase = EmployeeAttendanceCheckInPhase.initial,
    this.location,
    this.photoPath,
    this.attendance,
    this.message,
    this.settingsTarget,
    this.statusRecovery = false,
  });

  final EmployeeAttendanceCheckInPhase phase;
  final EmployeeAttendancePosition? location;
  final String? photoPath;
  final Map<String, Object?>? attendance;
  final String? message;
  final EmployeeAttendanceSettingsTarget? settingsTarget;
  final bool statusRecovery;

  bool get isBusy => switch (phase) {
    EmployeeAttendanceCheckInPhase.acquiringLocation ||
    EmployeeAttendanceCheckInPhase.initializingCamera ||
    EmployeeAttendanceCheckInPhase.capturing ||
    EmployeeAttendanceCheckInPhase.submitting => true,
    _ => false,
  };
}

final employeeAttendanceCheckInControllerProvider =
    NotifierProvider.autoDispose<
      EmployeeAttendanceCheckInController,
      EmployeeAttendanceCheckInState
    >(EmployeeAttendanceCheckInController.new);

class EmployeeAttendanceCheckInController
    extends Notifier<EmployeeAttendanceCheckInState> {
  late EmployeeAttendanceCameraService _camera;
  late EmployeeAttendanceLocationService _locationService;
  late EmployeeAttendanceImageService _imageService;
  late EmployeeAttendanceCheckInRepository _repository;
  late String _ownerUserId;
  bool _started = false;
  bool _postInFlight = false;
  bool _disposed = false;
  bool _appActive = true;
  async.Completer<void>? _postComplete;
  File? _photo;

  @override
  EmployeeAttendanceCheckInState build() {
    _ownerUserId = ref.watch(employeeReadOwnerProvider) ?? '';
    _camera = ref.watch(employeeAttendanceCameraServiceProvider);
    _locationService = ref.watch(employeeAttendanceLocationServiceProvider);
    _imageService = ref.watch(employeeAttendanceImageProcessorProvider);
    _repository = ref.watch(employeeAttendanceCheckInRepositoryProvider);
    ref.onDispose(() => async.unawaited(disposeFlow()));
    return const EmployeeAttendanceCheckInState();
  }

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    if (_ownerUserId.isEmpty) {
      _setError('Sesi tidak tersedia. Masuk kembali untuk check-in.');
      return;
    }
    await _prepareCameraAndLocation();
  }

  Future<void> _prepareCameraAndLocation() async {
    state = const EmployeeAttendanceCheckInState(
      phase: EmployeeAttendanceCheckInPhase.acquiringLocation,
      message: 'Memeriksa izin dan mengambil lokasi perangkat…',
    );
    try {
      final position = await _locationService.acquire();
      if (_disposed) return;
      state = EmployeeAttendanceCheckInState(
        phase: EmployeeAttendanceCheckInPhase.initializingCamera,
        location: position,
        message: 'Menyiapkan kamera depan…',
      );
      if (!_appActive) return;
      await _camera.initialize();
      if (_disposed || !_appActive) {
        await _camera.dispose();
        return;
      }
      state = EmployeeAttendanceCheckInState(
        phase: EmployeeAttendanceCheckInPhase.cameraReady,
        location: position,
      );
    } on EmployeeAttendanceLocationException catch (error) {
      _setError(
        _locationMessage(error.reason),
        settingsTarget: switch (error.reason) {
          EmployeeAttendanceLocationFailure.serviceDisabled =>
            EmployeeAttendanceSettingsTarget.location,
          EmployeeAttendanceLocationFailure.permissionPermanentlyDenied =>
            EmployeeAttendanceSettingsTarget.app,
          _ => null,
        },
      );
    } on EmployeeAttendancePermissionException catch (error) {
      _setError(
        error.permission == 'camera'
            ? 'Izin kamera diperlukan untuk mengambil selfie presensi.'
            : 'Izin lokasi diperlukan untuk check-in.',
        settingsTarget: error.permanentlyDenied
            ? EmployeeAttendanceSettingsTarget.app
            : null,
      );
    } on CameraException {
      _setError(
        'Kamera depan tidak tersedia. Coba lagi atau periksa kamera perangkat.',
      );
      await _camera.dispose();
    } on Object {
      _setError('Kamera atau lokasi belum dapat disiapkan. Coba lagi.');
      await _camera.dispose();
    }
  }

  Future<void> capture() async {
    if (state.phase != EmployeeAttendanceCheckInPhase.cameraReady ||
        state.isBusy ||
        _disposed) {
      return;
    }
    final position = state.location;
    if (position == null) return;
    state = EmployeeAttendanceCheckInState(
      phase: EmployeeAttendanceCheckInPhase.capturing,
      location: position,
    );
    try {
      final cameraBytes = await _camera.capture();
      final photo = await _imageService.normalize(cameraBytes);
      if (_disposed) {
        await photo.delete();
        return;
      }
      await _deletePhoto();
      _photo = photo;
      state = EmployeeAttendanceCheckInState(
        phase: EmployeeAttendanceCheckInPhase.awaitingConfirmation,
        location: position,
        photoPath: photo.path,
        message: 'Selfie siap. Konfirmasi untuk mengirim presensi ke server.',
      );
    } on Object {
      await _camera.dispose();
      _setError('Foto belum dapat diproses. Silakan ambil ulang.');
    } finally {
      await _camera.dispose();
    }
  }

  Future<void> retake() async {
    if (_disposed ||
        state.isBusy ||
        state.phase == EmployeeAttendanceCheckInPhase.submitting) {
      return;
    }
    await _deletePhoto();
    _started = false;
    await _prepareCameraAndLocation();
    _started = true;
  }

  Future<void> confirm() async {
    if (_postInFlight ||
        _disposed ||
        state.phase != EmployeeAttendanceCheckInPhase.awaitingConfirmation) {
      return;
    }
    final photo = _photo;
    final position = state.location;
    if (photo == null || position == null) return;

    _postInFlight = true;
    _postComplete = async.Completer<void>();
    state = EmployeeAttendanceCheckInState(
      phase: EmployeeAttendanceCheckInPhase.submitting,
      location: position,
      photoPath: photo.path,
      message: 'Mengirim foto dan memproses check-in…',
    );
    try {
      final attendance = await _repository.checkIn(
        ownerUserId: _ownerUserId,
        selfieImagePath: photo.path,
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (_disposed) return;
      if (attendance['id'] == null) {
        state = EmployeeAttendanceCheckInState(
          phase: EmployeeAttendanceCheckInPhase.outcomeUnknown,
          location: position,
          photoPath: photo.path,
          message: 'Server menerima respons yang belum dapat dipastikan. Periksa status presensi sebelum mencoba lagi.',
        );
        return;
      }
      await _deletePhoto();
      ref.invalidate(employeeTodayAttendanceReadProvider(_ownerUserId));
      ref.invalidate(employeeAttendanceHistoryReadProvider(_ownerUserId));
      state = EmployeeAttendanceCheckInState(
        phase: EmployeeAttendanceCheckInPhase.success,
        location: position,
        attendance: attendance,
        message: 'Check-in berhasil dicatat oleh server.',
      );
    } on AppException catch (error) {
      final uncertain =
          error is NetworkException ||
          error is TimeoutException ||
          (error is ConflictException &&
              error.code != 'ATTENDANCE_ALREADY_OPEN') ||
          (error is ServerException &&
              !{
                'ATTENDANCE_IMAGE_UPLOAD_FAILED',
                'ATTENDANCE_SAVE_FAILED',
                'ATTENDANCE_GEOFENCE_NOT_CONFIGURED',
              }.contains(error.code));
      state = EmployeeAttendanceCheckInState(
        phase: uncertain
            ? EmployeeAttendanceCheckInPhase.outcomeUnknown
            : EmployeeAttendanceCheckInPhase.error,
        location: position,
        photoPath: photo.path,
        message: uncertain
            ? 'Status check-in belum dapat dipastikan. Periksa status dari server sebelum mencoba lagi.'
            : _apiMessage(error),
      );
    } on Object {
      state = EmployeeAttendanceCheckInState(
        phase: EmployeeAttendanceCheckInPhase.outcomeUnknown,
        location: position,
        photoPath: photo.path,
        message: 'Respons check-in tidak diterima. Periksa status server sebelum mencoba lagi.',
      );
    } finally {
      _postInFlight = false;
      _postComplete?.complete();
      _postComplete = null;
    }
  }

  Future<void> refreshStatus() async {
    if (state.phase != EmployeeAttendanceCheckInPhase.outcomeUnknown ||
        _disposed) {
      return;
    }
    final photoPath = _photo?.path;
    final position = state.location;
    state = EmployeeAttendanceCheckInState(
      phase: EmployeeAttendanceCheckInPhase.submitting,
      location: position,
      photoPath: photoPath,
      message: 'Memeriksa status terbaru dari server…',
    );
    try {
      final records = await _repository.refreshAttendanceStatus(
        ownerUserId: _ownerUserId,
      );
      final openAttendance = records.cast<Map<String, Object?>?>().firstWhere(
        (record) =>
            record != null &&
            record.containsKey('clock_out') &&
            record['clock_out'] == null,
        orElse: () => null,
      );
      if (openAttendance != null) {
        await _deletePhoto();
        ref.invalidate(employeeTodayAttendanceReadProvider(_ownerUserId));
        ref.invalidate(employeeAttendanceHistoryReadProvider(_ownerUserId));
        state = EmployeeAttendanceCheckInState(
          phase: EmployeeAttendanceCheckInPhase.success,
          location: position,
          attendance: openAttendance,
          message: 'Server menemukan presensi aktif untuk akun ini.',
          statusRecovery: true,
        );
      } else {
        state = EmployeeAttendanceCheckInState(
          phase: _photo == null
              ? EmployeeAttendanceCheckInPhase.error
              : EmployeeAttendanceCheckInPhase.awaitingConfirmation,
          location: position,
          photoPath: _photo?.path,
          message: 'Belum ada presensi terbuka dari server. Anda dapat mengonfirmasi pengiriman secara manual.',
        );
      }
    } on Object {
      state = EmployeeAttendanceCheckInState(
        phase: EmployeeAttendanceCheckInPhase.outcomeUnknown,
        location: position,
        photoPath: _photo?.path,
        message: 'Status server belum tersedia. Jangan kirim ulang sampai koneksi pulih dan status dapat diperiksa.',
      );
    }
  }

  Future<void> onAppPaused() async {
    _appActive = false;
    if (state.phase == EmployeeAttendanceCheckInPhase.cameraReady ||
        state.phase == EmployeeAttendanceCheckInPhase.initializingCamera ||
        state.phase == EmployeeAttendanceCheckInPhase.capturing) {
      await _camera.dispose();
    }
  }

  Future<void> onAppResumed() async {
    _appActive = true;
    if (!_disposed &&
        (state.phase == EmployeeAttendanceCheckInPhase.cameraReady ||
            state.phase == EmployeeAttendanceCheckInPhase.initializingCamera)) {
      try {
        await _camera.initialize();
        final position = state.location;
        if (!_disposed && _appActive && position != null) {
          state = EmployeeAttendanceCheckInState(
            phase: EmployeeAttendanceCheckInPhase.cameraReady,
            location: position,
          );
        }
      } on Object {
        _setError('Kamera perlu disiapkan ulang. Coba lagi untuk melanjutkan.');
      }
    }
  }

  Future<void> disposeFlow() async {
    if (_disposed) return;
    _disposed = true;
    await _camera.dispose();
    await _postComplete?.future;
    await _deletePhoto();
  }

  Future<void> retryStart() async {
    if (_disposed || state.isBusy) return;
    _started = false;
    await start();
  }

  Future<void> _deletePhoto() async {
    final photo = _photo;
    _photo = null;
    if (photo == null) return;
    try {
      await photo.delete();
    } on FileSystemException {
      // Temporary files are best-effort cleanup after cancellation.
    }
  }

  void _setError(
    String message, {
    EmployeeAttendanceSettingsTarget? settingsTarget,
  }) {
    state = EmployeeAttendanceCheckInState(
      phase: EmployeeAttendanceCheckInPhase.error,
      message: message,
      settingsTarget: settingsTarget,
    );
  }

  String _locationMessage(
    EmployeeAttendanceLocationFailure failure,
  ) => switch (failure) {
    EmployeeAttendanceLocationFailure.serviceDisabled =>
      'Aktifkan GPS untuk melanjutkan presensi.',
    EmployeeAttendanceLocationFailure.permissionDenied =>
      'Izin lokasi diperlukan untuk check-in.',
    EmployeeAttendanceLocationFailure.permissionPermanentlyDenied =>
      'Izin lokasi diblokir. Buka pengaturan aplikasi untuk mengaktifkannya.',
    EmployeeAttendanceLocationFailure.timeout =>
      'Lokasi belum didapat. Periksa GPS lalu coba lagi.',
    EmployeeAttendanceLocationFailure.unavailable =>
      'Lokasi perangkat belum dapat dibaca. Coba lagi.',
  };

  String _apiMessage(AppException error) {
    if (error.code == 'ATTENDANCE_OUTSIDE_GEOFENCE') {
      return 'Kamu berada di luar area presensi Warkop Cak Kebo. Dekati lokasi usaha lalu coba lagi.';
    }
    if (error.code == 'ATTENDANCE_GEOFENCE_NOT_CONFIGURED') {
      return 'Lokasi presensi belum dapat diverifikasi. Silakan hubungi administrator.';
    }
    if (error.code == 'ATTENDANCE_ALREADY_OPEN') {
      return 'Server menyatakan sudah ada presensi aktif untuk akun ini.';
    }
    if (error.code == 'ATTENDANCE_IMAGE_UPLOAD_FAILED') {
      return 'Foto presensi belum dapat diunggah. Silakan coba kembali.';
    }
    if (error.code == 'ATTENDANCE_SAVE_FAILED') {
      return 'Presensi belum berhasil disimpan. Silakan periksa status sebelum mencoba lagi.';
    }
    if (error is ValidationException && error.errors.isNotEmpty) {
      return 'Foto atau koordinat ditolak oleh server. Periksa data lalu coba lagi.';
    }
    return error.userMessage;
  }
}
