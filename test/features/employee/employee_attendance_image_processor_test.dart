import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:warkop_ckb_mobile/features/employee/attendance/data/employee_attendance_image_processor.dart';

void main() {
  late Directory temporaryDirectory;
  late EmployeeAttendanceImageProcessor processor;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ckb_attendance_image_',
    );
    processor = EmployeeAttendanceImageProcessor(
      temporaryDirectory: () async => temporaryDirectory,
    );
  });

  tearDown(() async {
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'normalizes camera bytes to portrait 9:16 WebP in temporary storage',
    () async {
      final source = img.Image(width: 640, height: 480);
      for (final pixel in source) {
        pixel
          ..r = 120
          ..g = 70
          ..b = 30;
      }
      final bytes = Uint8List.fromList(img.encodeJpg(source, quality: 90));

      final output = await processor.normalize(bytes);
      final outputBytes = await output.readAsBytes();
      final decoded = img.decodeImage(outputBytes);

      expect(output.path, startsWith(temporaryDirectory.path));
      expect(output.path, endsWith('.webp'));
      expect(outputBytes.take(4), [0x52, 0x49, 0x46, 0x46]);
      expect(decoded?.width, 720);
      expect(decoded?.height, 1280);
      expect(outputBytes.length, lessThan(5 * 1024 * 1024));
    },
  );

  test('rejects bytes that do not contain a decodable image', () async {
    await expectLater(
      processor.normalize(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<FormatException>()),
    );
    expect(temporaryDirectory.listSync(), isEmpty);
  });
}
