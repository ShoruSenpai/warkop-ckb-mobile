import '../domain/authenticated_user.dart';
import 'authenticated_user_dto.dart';

final class LoginResponseDto {
  const LoginResponseDto({required this.accessToken, required this.user});

  factory LoginResponseDto.fromJson(Map<String, Object?> json) {
    if (json['success'] != true) {
      throw const FormatException('Login response does not indicate success.');
    }

    final data = json['data'];
    if (!_isStringKeyedMap(data)) {
      throw const FormatException('Login response data has an invalid format.');
    }
    final dataMap = Map<String, Object?>.from(data as Map);
    final token = dataMap['token'];
    final user = dataMap['user'];
    if (token is! String || token.trim().isEmpty) {
      throw const FormatException(
        'Login response token is missing or invalid.',
      );
    }
    if (!_isStringKeyedMap(user)) {
      throw const FormatException('Login response user has an invalid format.');
    }

    return LoginResponseDto(
      accessToken: token,
      user: AuthenticatedUserDto.fromJson(
        Map<String, Object?>.from(user as Map),
      ),
    );
  }

  /// Kept in the data boundary for the repository to store securely.
  final String accessToken;
  final AuthenticatedUserDto user;

  AuthenticatedUser toDomain() => user.toDomain();
}

bool _isStringKeyedMap(Object? value) =>
    value is Map && value.keys.every((key) => key is String);
