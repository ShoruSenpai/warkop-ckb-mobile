import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:warkop_ckb_mobile/features/employee/attendance/data/employee_attendance_services.dart';

void main() {
  test(
    'uses only the front-facing camera and fails when it is unavailable',
    () {
      final rear = CameraDescription(
        name: 'back',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90,
      );
      final front = CameraDescription(
        name: 'front',
        lensDirection: CameraLensDirection.front,
        sensorOrientation: 270,
      );

      expect(selectFrontFacingCamera([rear, front]), same(front));
      expect(
        () => selectFrontFacingCamera([rear]),
        throwsA(isA<CameraException>()),
      );
    },
  );

  test('reads real coordinates and accuracy without changing them', () async {
    final platform = _LocationPlatform(position: _position());
    final service = GeolocatorEmployeeAttendanceLocationService(
      platform: platform,
    );

    final position = await service.acquire();

    expect(position.latitude, -6.21345678);
    expect(position.longitude, 106.81234567);
    expect(position.accuracy, 12.75);
    expect(platform.permissionRequests, 0);
  });

  test('requests foreground permission once and stops when denied', () async {
    final platform = _LocationPlatform(
      permission: geo.LocationPermission.denied,
      requestedPermission: geo.LocationPermission.denied,
    );
    final service = GeolocatorEmployeeAttendanceLocationService(
      platform: platform,
    );

    await expectLater(
      service.acquire(),
      throwsA(
        isA<EmployeeAttendanceLocationException>().having(
          (error) => error.reason,
          'reason',
          EmployeeAttendanceLocationFailure.permissionDenied,
        ),
      ),
    );
    expect(platform.permissionRequests, 1);
  });

  test(
    'reports permanently denied location without inventing coordinates',
    () async {
      final platform = _LocationPlatform(
        permission: geo.LocationPermission.deniedForever,
      );
      final service = GeolocatorEmployeeAttendanceLocationService(
        platform: platform,
      );

      await expectLater(
        service.acquire(),
        throwsA(
          isA<EmployeeAttendanceLocationException>().having(
            (error) => error.reason,
            'reason',
            EmployeeAttendanceLocationFailure.permissionPermanentlyDenied,
          ),
        ),
      );
      expect(platform.positionRequests, 0);
    },
  );

  test(
    'reports GPS disabled before requesting a permission or location',
    () async {
      final platform = _LocationPlatform(serviceEnabled: false);
      final service = GeolocatorEmployeeAttendanceLocationService(
        platform: platform,
      );

      await expectLater(
        service.acquire(),
        throwsA(
          isA<EmployeeAttendanceLocationException>().having(
            (error) => error.reason,
            'reason',
            EmployeeAttendanceLocationFailure.serviceDisabled,
          ),
        ),
      );
      expect(platform.permissionRequests, 0);
      expect(platform.positionRequests, 0);
    },
  );

  test('maps location timeout and provider failures explicitly', () async {
    final timeout = _LocationPlatform(positionError: TimeoutException('gps'));
    final unavailable = _LocationPlatform(positionError: StateError('gps'));

    for (final platform in [timeout, unavailable]) {
      final service = GeolocatorEmployeeAttendanceLocationService(
        platform: platform,
      );
      await expectLater(
        service.acquire(),
        throwsA(isA<EmployeeAttendanceLocationException>()),
      );
    }
  });
}

geo.Position _position() => geo.Position(
  latitude: -6.21345678,
  longitude: 106.81234567,
  timestamp: DateTime(2026, 12, 1),
  accuracy: 12.75,
  altitude: 0,
  altitudeAccuracy: 1,
  heading: 0,
  headingAccuracy: 1,
  speed: 0,
  speedAccuracy: 1,
);

class _LocationPlatform implements EmployeeAttendanceLocationPlatform {
  _LocationPlatform({
    this.serviceEnabled = true,
    this.permission = geo.LocationPermission.whileInUse,
    this.requestedPermission = geo.LocationPermission.whileInUse,
    this.position,
    this.positionError,
  });

  final bool serviceEnabled;
  final geo.LocationPermission permission;
  final geo.LocationPermission requestedPermission;
  final geo.Position? position;
  final Object? positionError;
  int permissionRequests = 0;
  int positionRequests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<geo.LocationPermission> checkPermission() async => permission;

  @override
  Future<geo.LocationPermission> requestPermission() async {
    permissionRequests++;
    return requestedPermission;
  }

  @override
  Future<geo.Position> getCurrentPosition() async {
    positionRequests++;
    if (positionError != null) throw positionError!;
    return position ?? _position();
  }
}
