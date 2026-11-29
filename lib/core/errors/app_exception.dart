sealed class AppException implements Exception {
  const AppException({this.code, this.statusCode});

  final String? code;
  final int? statusCode;

  String get userMessage;

  /// Diagnostic fields deliberately exclude server text, request data,
  /// credentials, response bodies, and stack traces.
  Map<String, Object?> toSafeLogFields() => {
    'type': runtimeType.toString(),
    if (code != null) 'code': code,
    if (statusCode != null) 'statusCode': statusCode,
  };

  @override
  String toString() => '$runtimeType(${toSafeLogFields()})';
}

final class ApiException extends AppException {
  const ApiException({super.code, super.statusCode});

  @override
  String get userMessage => switch (statusCode) {
    400 => 'Permintaan tidak valid.',
    404 => 'Data tidak ditemukan.',
    409 when code == 'ACTIVE_SESSION_EXISTS' =>
      'Akun sedang digunakan pada perangkat lain.',
    409 => 'Permintaan bertentangan dengan kondisi saat ini.',
    _ => 'Permintaan tidak dapat diproses.',
  };
}

final class NetworkException extends AppException {
  const NetworkException();

  @override
  String get userMessage =>
      'Tidak dapat terhubung ke server. Periksa koneksi internet.';
}

final class TimeoutException extends AppException {
  const TimeoutException();

  @override
  String get userMessage => 'Koneksi ke server melewati batas waktu.';
}

final class RequestCancelledException extends AppException {
  const RequestCancelledException({super.code = 'REQUEST_CANCELLED'});

  @override
  String get userMessage => 'Permintaan dibatalkan.';
}

final class UnauthorizedException extends AppException {
  const UnauthorizedException({super.code, super.statusCode = 401});

  @override
  String get userMessage =>
      'Autentikasi ditolak. Silakan periksa akun atau masuk kembali.';
}

final class ForbiddenException extends AppException {
  const ForbiddenException({super.code, super.statusCode = 403});

  @override
  String get userMessage => 'Akun tidak memiliki akses untuk tindakan ini.';
}

final class ConflictException extends AppException {
  const ConflictException({super.code, super.statusCode = 409});

  @override
  String get userMessage => switch (code) {
    'ACTIVE_SESSION_EXISTS' => 'Akun sedang digunakan pada perangkat lain.',
    _ => 'Permintaan bertentangan dengan kondisi saat ini.',
  };
}

final class ValidationException extends AppException {
  const ValidationException({
    required this.errors,
    super.code,
    super.statusCode = 422,
  });

  final Map<String, List<String>> errors;

  @override
  String get userMessage => 'Periksa kembali data yang dimasukkan.';
}

final class RateLimitException extends AppException {
  const RateLimitException({super.code, super.statusCode = 429});

  @override
  String get userMessage =>
      'Terlalu banyak permintaan. Coba lagi beberapa saat.';
}

final class ServerException extends AppException {
  const ServerException({super.code, super.statusCode});

  @override
  String get userMessage => 'Layanan sedang bermasalah. Coba lagi nanti.';
}

final class ParsingException extends AppException {
  const ParsingException({super.code});

  @override
  String get userMessage => 'Respons server tidak dapat dibaca.';
}

final class StorageException extends AppException {
  const StorageException({super.code});

  @override
  String get userMessage => 'Penyimpanan lokal tidak dapat diakses.';
}

final class UnsupportedMobileWorkspaceException extends AppException {
  const UnsupportedMobileWorkspaceException({
    required this.serverRole,
    required this.serverTokenRevoked,
  }) : super(code: 'WORKSPACE_UNAVAILABLE');

  final String serverRole;
  final bool serverTokenRevoked;

  @override
  String get userMessage => 'Workspace akun ini belum tersedia.';
}

final class DatabaseException extends AppException {
  const DatabaseException({super.code});

  @override
  String get userMessage => 'Data lokal tidak dapat diproses.';
}

final class UnknownException extends AppException {
  const UnknownException({super.code});

  @override
  String get userMessage => 'Terjadi kesalahan yang tidak diketahui.';
}
