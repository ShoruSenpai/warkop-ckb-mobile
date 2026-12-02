import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart' as permissions;

import '../../../../core/errors/app_exception.dart';
import 'employee_attendance_image_processor.dart';
import '../../data/employee_api.dart';
import '../../data/employee_api_provider.dart';
import '../../data/employee_read_repository.dart';

class EmployeeAttendancePosition {
  const EmployeeAttendancePosition({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
}

abstract interface class EmployeeAttendanceLocationService {
  Future<EmployeeAttendancePosition> acquire();
}

abstract interface class EmployeeAttendanceLocationPlatform {
  Future<bool> isLocationServiceEnabled();

  Future<geo.LocationPermission> checkPermission();

  Future<geo.LocationPermission> requestPermission();

  Future<geo.Position> getCurrentPosition();
}

class PluginEmployeeAttendanceLocationPlatform
    implements EmployeeAttendanceLocationPlatform {
  const PluginEmployeeAttendanceLocationPlatform();

  @override
  Future<bool> isLocationServiceEnabled() =>
      geo.Geolocator.isLocationServiceEnabled();

  @override
  Future<geo.LocationPermission> checkPermission() =>
      geo.Geolocator.checkPermission();

  @override
  Future<geo.LocationPermission> requestPermission() =>
      geo.Geolocator.requestPermission();

  @override
  Future<geo.Position> getCurrentPosition() =>
      geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
}

abstract interface class EmployeeAttendanceCameraService {
  CameraController? get controller;

  Future<void> initialize();

  Future<Uint8List> capture();

  Future<void> dispose();
}

abstract interface class EmployeeAttendanceCheckInRepository {
  Future<Map<String, Object?>> checkIn({
    required String ownerUserId,
    required String selfieImagePath,
    required double latitude,
    required double longitude,
  });

  Future<List<Map<String, Object?>>> refreshAttendanceStatus({
    required String ownerUserId,
  });
}

class EmployeeAttendancePermissionException implements Exception {
  const EmployeeAttendancePermissionException({
    required this.permission,
    required this.permanentlyDenied,
  });

  final String permission;
  final bool permanentlyDenied;
}

class EmployeeAttendanceLocationException implements Exception {
  const EmployeeAttendanceLocationException(this.reason);

  final EmployeeAttendanceLocationFailure reason;
}

enum EmployeeAttendanceLocationFailure {
  serviceDisabled,
  permissionDenied,
  permissionPermanentlyDenied,
  timeout,
  unavailable,
}

class GeolocatorEmployeeAttendanceLocationService
    implements EmployeeAttendanceLocationService {
  const GeolocatorEmployeeAttendanceLocationService({
    this._platform = const PluginEmployeeAttendanceLocationPlatform(),
  });

  final EmployeeAttendanceLocationPlatform _platform;

  @override
  Future<EmployeeAttendancePosition> acquire() async {
    if (!await _platform.isLocationServiceEnabled()) {
      throw const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.serviceDisabled,
      );
    }

    var permission = await _platform.checkPermission();
    if (permission == geo.LocationPermission.denied) {
      permission = await _platform.requestPermission();
    }
    if (permission == geo.LocationPermission.deniedForever) {
      throw const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.permissionPermanentlyDenied,
      );
    }
    if (permission == geo.LocationPermission.denied) {
      throw const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.permissionDenied,
      );
    }

    try {
      final position = await _platform.getCurrentPosition();
      return EmployeeAttendancePosition(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
      );
    } on TimeoutException {
      throw const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.timeout,
      );
    } on geo.LocationServiceDisabledException {
      throw const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.serviceDisabled,
      );
    } on geo.PermissionDeniedException {
      throw const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.permissionDenied,
      );
    } on Object {
      throw const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.unavailable,
      );
    }
  }
}

class PluginEmployeeAttendanceCameraService
    implements EmployeeAttendanceCameraService {
  CameraController? _controller;

  @override
  CameraController? get controller => _controller;

  @override
  Future<void> initialize() async {
    await _controller?.dispose();
    _controller = null;

    final permission = await permissions.Permission.camera.request();
    if (!permission.isGranted) {
      throw EmployeeAttendancePermissionException(
        permission: 'camera',
        permanentlyDenied: permission.isPermanentlyDenied,
      );
    }

    final cameras = await availableCameras();
    final frontCamera = selectFrontFacingCamera(cameras);

    final controller = CameraController(
      frontCamera,
      ResolutionPreset.high,
      enableAudio: false,
    );
    _controller = controller;
    await controller.initialize();
    await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
  }

  @override
  Future<Uint8List> capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw CameraException('CameraNotReady', 'Camera is not ready.');
    }
    final capture = await controller.takePicture();
    try {
      return await File(capture.path).readAsBytes();
    } finally {
      try {
        await File(capture.path).delete();
      } on FileSystemException {
        // The plugin may already have removed its temporary capture file.
      }
    }
  }

  @override
  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}

CameraDescription selectFrontFacingCamera(List<CameraDescription> cameras) {
  for (final camera in cameras) {
    if (camera.lensDirection == CameraLensDirection.front) return camera;
  }
  throw CameraException(
    'CameraUnavailable',
    'No front-facing camera is available.',
  );
}

class EmployeeApiAttendanceCheckInRepository
    implements EmployeeAttendanceCheckInRepository {
  const EmployeeApiAttendanceCheckInRepository({
    required this.api,
    required this.reads,
  });

  final EmployeeApi api;
  final EmployeeReadRepository reads;

  @override
  Future<Map<String, Object?>> checkIn({
    required String ownerUserId,
    required String selfieImagePath,
    required double latitude,
    required double longitude,
  }) => api.checkIn(
    selfieImagePath: selfieImagePath,
    latitude: latitude,
    longitude: longitude,
  );

  @override
  Future<List<Map<String, Object?>>> refreshAttendanceStatus({
    required String ownerUserId,
  }) async {
    final result = await reads.getAttendances(
      ownerUserId: ownerUserId,
      perPage: 15,
    );
    if (result.isOffline) throw const NetworkException();
    return result.data.data;
  }
}

final employeeAttendanceCameraServiceProvider =
    Provider<EmployeeAttendanceCameraService>(
      (ref) => PluginEmployeeAttendanceCameraService(),
    );

final employeeAttendanceLocationServiceProvider =
    Provider<EmployeeAttendanceLocationService>(
      (ref) => const GeolocatorEmployeeAttendanceLocationService(),
    );

final employeeAttendanceImageProcessorProvider =
    Provider<EmployeeAttendanceImageService>(
      (ref) => EmployeeAttendanceImageProcessor(
        temporaryDirectory: getTemporaryDirectory,
      ),
    );

final employeeAttendanceCheckInRepositoryProvider =
    Provider<EmployeeAttendanceCheckInRepository>((ref) {
      return EmployeeApiAttendanceCheckInRepository(
        api: ref.watch(employeeApiProvider),
        reads: ref.watch(employeeReadRepositoryProvider),
      );
    });
