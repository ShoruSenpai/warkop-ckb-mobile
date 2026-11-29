import 'app_exception.dart';

class ApiErrorHandler {
  const ApiErrorHandler();

  AppException fromResponse({required int? statusCode, required Object? body}) {
    if (statusCode == null) {
      return const NetworkException();
    }

    final payload = _asStringKeyedMap(body);
    final code = _safeCode(payload?['code'] ?? payload?['error']);

    if (statusCode >= 500) {
      return ServerException(code: code, statusCode: statusCode);
    }

    return switch (statusCode) {
      401 => UnauthorizedException(code: code),
      403 => ForbiddenException(code: code),
      409 => ConflictException(code: code),
      422 => ValidationException(
        code: code,
        errors: _validationErrors(payload?['errors']),
      ),
      429 => RateLimitException(code: code),
      _ => ApiException(code: code, statusCode: statusCode),
    };
  }

  Map<String, Object?>? _asStringKeyedMap(Object? body) {
    if (body is! Map) return null;

    final result = <String, Object?>{};
    for (final entry in body.entries) {
      if (entry.key is String) {
        result[entry.key as String] = entry.value;
      }
    }
    return result;
  }

  String? _safeCode(Object? value) {
    if (value is! String || !RegExp(r'^[A-Z0-9_]{1,64}$').hasMatch(value)) {
      return null;
    }
    return value;
  }

  Map<String, List<String>> _validationErrors(Object? value) {
    if (value is! Map) return const {};

    final errors = <String, List<String>>{};
    for (final entry in value.entries) {
      if (entry.key is! String) continue;
      final messages = switch (entry.value) {
        String message => [message],
        List<Object?> list => list.whereType<String>().toList(growable: false),
        _ => const <String>[],
      };
      if (messages.isNotEmpty) {
        errors[entry.key as String] = List.unmodifiable(messages);
      }
    }
    return Map.unmodifiable(errors);
  }
}
