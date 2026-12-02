import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef AttendanceTemporaryDirectory = Future<Directory> Function();

abstract interface class EmployeeAttendanceImageService {
  Future<File> normalize(Uint8List cameraBytes);
}

class EmployeeAttendanceImageProcessor
    implements EmployeeAttendanceImageService {
  EmployeeAttendanceImageProcessor({
    AttendanceTemporaryDirectory? temporaryDirectory,
  }) : _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  final AttendanceTemporaryDirectory _temporaryDirectory;
  final Random _random = Random.secure();

  @override
  Future<File> normalize(Uint8List cameraBytes) async {
    final webpBytes = await Isolate.run(() => _normalizeBytes(cameraBytes));
    final directory = await _temporaryDirectory();
    final output = File(
      p.join(
        directory.path,
        'attendance-${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}.webp',
      ),
    );
    try {
      await output.writeAsBytes(webpBytes, flush: true);
      return output;
    } on Object {
      try {
        if (await output.exists()) await output.delete();
      } on FileSystemException {
        // Remove a partial image when storage fails during the write.
      }
      rethrow;
    }
  }

  static Uint8List _normalizeBytes(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('Camera image could not be decoded.');
    }

    final oriented = img.bakeOrientation(decoded);
    const aspectRatio = 9 / 16;
    final sourceRatio = oriented.width / oriented.height;
    final cropWidth = sourceRatio > aspectRatio
        ? (oriented.height * aspectRatio).round()
        : oriented.width;
    final cropHeight = sourceRatio < aspectRatio
        ? (oriented.width / aspectRatio).round()
        : oriented.height;
    final cropped = img.copyCrop(
      oriented,
      x: (oriented.width - cropWidth) ~/ 2,
      y: (oriented.height - cropHeight) ~/ 2,
      width: cropWidth,
      height: cropHeight,
    );
    final normalized = img.copyResize(
      cropped,
      width: 720,
      height: 1280,
      interpolation: img.Interpolation.linear,
    );
    return img.encodeWebP(normalized, lossless: false, quality: 85, method: 4);
  }
}
