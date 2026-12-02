import 'dart:async' as async;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:camera/camera.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/features/employee/attendance/data/employee_attendance_services.dart';
import 'package:warkop_ckb_mobile/features/employee/attendance/data/employee_attendance_image_processor.dart';
import 'package:warkop_ckb_mobile/features/employee/attendance/presentation/employee_attendance_check_in_controller.dart';
import 'package:warkop_ckb_mobile/features/employee/presentation/employee_read_providers.dart';

void main() {
  late ProviderContainer container;
  late _Camera camera;
  late _Location location;
  late _ImageProcessor processor;
  late _Repository repository;
  late ProviderSubscription<EmployeeAttendanceCheckInState> subscription;

  setUp(() {
    camera = _Camera();
    location = _Location();
    processor = _ImageProcessor();
    repository = _Repository();
    container = ProviderContainer(
      overrides: [
        employeeReadOwnerProvider.overrideWithValue('user-17'),
        employeeAttendanceCameraServiceProvider.overrideWithValue(camera),
        employeeAttendanceLocationServiceProvider.overrideWithValue(location),
        employeeAttendanceImageProcessorProvider.overrideWithValue(processor),
        employeeAttendanceCheckInRepositoryProvider.overrideWithValue(
          repository,
        ),
      ],
    );
    subscription = container.listen(
      employeeAttendanceCheckInControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
  });

  tearDown(() async {
    subscription.close();
    container.dispose();
    await processor.dispose();
  });

  test('gets GPS before opening the front camera', () async {
    final controller = container.read(
      employeeAttendanceCheckInControllerProvider.notifier,
    );

    await controller.start();

    expect(location.calls, 1);
    expect(camera.initializeCalls, 1);
    expect(controller.state.phase, EmployeeAttendanceCheckInPhase.cameraReady);
    expect(controller.state.location?.accuracy, 12.5);
    expect(camera.events, ['initialize']);
  });

  test(
    'stops before camera initialization when location permission is denied',
    () async {
      location.failure = const EmployeeAttendanceLocationException(
        EmployeeAttendanceLocationFailure.permissionDenied,
      );
      final controller = container.read(
        employeeAttendanceCheckInControllerProvider.notifier,
      );

      await controller.start();

      expect(controller.state.phase, EmployeeAttendanceCheckInPhase.error);
      expect(camera.initializeCalls, 0);
      expect(repository.checkInCalls, 0);
    },
  );

  test('shows app settings for permanently denied camera permission', () async {
    camera.initializeError = const EmployeeAttendancePermissionException(
      permission: 'camera',
      permanentlyDenied: true,
    );
    final controller = container.read(
      employeeAttendanceCheckInControllerProvider.notifier,
    );

    await controller.start();

    expect(controller.state.phase, EmployeeAttendanceCheckInPhase.error);
    expect(
      controller.state.settingsTarget,
      EmployeeAttendanceSettingsTarget.app,
    );
    expect(repository.checkInCalls, 0);
  });

  test('capture prepares a file but waits for explicit confirmation', () async {
    final controller = container.read(
      employeeAttendanceCheckInControllerProvider.notifier,
    );
    await controller.start();
    await controller.capture();

    expect(
      controller.state.phase,
      EmployeeAttendanceCheckInPhase.awaitingConfirmation,
    );
    expect(controller.state.photoPath, isNotEmpty);
    expect(repository.checkInCalls, 0);

    await controller.confirm();

    expect(repository.checkInCalls, 1);
    expect(repository.lastLatitude, -6.21);
    expect(repository.lastLongitude, 106.81);
    expect(repository.sentAccuracy, isNull);
    expect(controller.state.phase, EmployeeAttendanceCheckInPhase.success);
    expect(controller.state.attendance?['id'], 72);
    expect(File(processor.path).existsSync(), isFalse);
  });

  test(
    'does not retry a timed out POST until a server GET confirms no record',
    () async {
      repository.timeoutCheckIn = true;
      final controller = container.read(
        employeeAttendanceCheckInControllerProvider.notifier,
      );
      await controller.start();
      await controller.capture();
      await controller.confirm();
      await controller.confirm();

      expect(
        controller.state.phase,
        EmployeeAttendanceCheckInPhase.outcomeUnknown,
      );
      expect(repository.checkInCalls, 1);

      await controller.refreshStatus();
      expect(repository.statusCalls, 1);
      expect(
        controller.state.phase,
        EmployeeAttendanceCheckInPhase.awaitingConfirmation,
      );
      expect(repository.checkInCalls, 1);
    },
  );

  test(
    'prevents a second POST while the first confirmation is pending',
    () async {
      final gate = async.Completer<Map<String, Object?>>();
      repository.checkInGate = gate;
      final controller = container.read(
        employeeAttendanceCheckInControllerProvider.notifier,
      );
      await controller.start();
      await controller.capture();

      final first = controller.confirm();
      await controller.confirm();
      expect(repository.checkInCalls, 1);

      gate.complete({'id': 73, 'status': 'present'});
      await first;
      expect(controller.state.attendance?['id'], 73);
    },
  );

  test(
    'shows an open server record without claiming the uncertain POST succeeded',
    () async {
      repository.timeoutCheckIn = true;
      repository.statusRecords = [
        {'id': 19, 'clock_out': null, 'status': 'present'},
      ];
      final controller = container.read(
        employeeAttendanceCheckInControllerProvider.notifier,
      );
      await controller.start();
      await controller.capture();
      await controller.confirm();
      await controller.refreshStatus();

      expect(controller.state.phase, EmployeeAttendanceCheckInPhase.success);
      expect(controller.state.statusRecovery, isTrue);
      expect(controller.state.message, contains('menemukan presensi aktif'));
      expect(repository.checkInCalls, 1);
    },
  );

  test('shows a geofence rejection returned by Laravel', () async {
    repository.checkInError = const ValidationException(
      errors: {},
      code: 'ATTENDANCE_OUTSIDE_GEOFENCE',
    );
    final controller = container.read(
      employeeAttendanceCheckInControllerProvider.notifier,
    );
    await controller.start();
    await controller.capture();
    await controller.confirm();

    expect(controller.state.phase, EmployeeAttendanceCheckInPhase.error);
    expect(controller.state.message, contains('di luar area'));
  });

  test('disposes camera on pause and initializes it again on resume', () async {
    final controller = container.read(
      employeeAttendanceCheckInControllerProvider.notifier,
    );
    await controller.start();

    await controller.onAppPaused();
    expect(camera.disposeCalls, 1);

    await controller.onAppResumed();
    expect(camera.initializeCalls, 2);
    expect(controller.state.phase, EmployeeAttendanceCheckInPhase.cameraReady);
  });

  test(
    'disposes camera and removes unused temporary photo with the flow',
    () async {
      final controller = container.read(
        employeeAttendanceCheckInControllerProvider.notifier,
      );
      await controller.start();
      await controller.capture();
      final photo = File(processor.path);
      expect(photo.existsSync(), isTrue);

      await controller.disposeFlow();

      expect(camera.disposeCalls, greaterThan(0));
      expect(photo.existsSync(), isFalse);
    },
  );
}

class _Camera implements EmployeeAttendanceCameraService {
  Object? initializeError;
  final events = <String>[];
  int initializeCalls = 0;
  int disposeCalls = 0;

  @override
  CameraController? get controller => null;

  @override
  Future<void> initialize() async {
    initializeCalls++;
    events.add('initialize');
    if (initializeError != null) throw initializeError!;
  }

  @override
  Future<Uint8List> capture() async => Uint8List.fromList([1, 2, 3]);

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

class _Location implements EmployeeAttendanceLocationService {
  int calls = 0;
  Object? failure;

  @override
  Future<EmployeeAttendancePosition> acquire() async {
    calls++;
    if (failure != null) throw failure!;
    return const EmployeeAttendancePosition(
      latitude: -6.21,
      longitude: 106.81,
      accuracy: 12.5,
    );
  }
}

class _ImageProcessor implements EmployeeAttendanceImageService {
  final Directory directory = Directory.systemTemp.createTempSync(
    'ckb_checkin_controller_',
  );
  late final String path =
      '${directory.path}${Platform.pathSeparator}selfie.webp';

  @override
  Future<File> normalize(Uint8List cameraBytes) async =>
      File(path)..writeAsBytesSync([1, 2, 3]);

  Future<void> dispose() => directory.delete(recursive: true);
}

class _Repository implements EmployeeAttendanceCheckInRepository {
  int checkInCalls = 0;
  int statusCalls = 0;
  double? lastLatitude;
  double? lastLongitude;
  double? sentAccuracy;
  bool timeoutCheckIn = false;
  Object? checkInError;
  async.Completer<Map<String, Object?>>? checkInGate;
  List<Map<String, Object?>> statusRecords = const [];

  @override
  Future<Map<String, Object?>> checkIn({
    required String ownerUserId,
    required String selfieImagePath,
    required double latitude,
    required double longitude,
  }) async {
    checkInCalls++;
    lastLatitude = latitude;
    lastLongitude = longitude;
    if (timeoutCheckIn) throw async.TimeoutException('uncertain');
    if (checkInError case final error?) throw error;
    final gate = checkInGate;
    if (gate != null) return gate.future;
    return {'id': 72, 'status': 'present'};
  }

  @override
  Future<List<Map<String, Object?>>> refreshAttendanceStatus({
    required String ownerUserId,
  }) async {
    statusCalls++;
    return statusRecords;
  }
}
