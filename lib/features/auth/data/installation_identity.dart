import 'dart:math';

import '../../../core/storage/secure/secure_storage_keys.dart';
import '../../../core/storage/secure/secure_storage_service.dart';

final class InstallationIdentity {
  InstallationIdentity(this._secureStorage, {String Function()? idGenerator})
    : _idGenerator = idGenerator ?? _generateUuidV4;

  final SecureStorageService _secureStorage;
  final String Function() _idGenerator;

  Future<String> getOrCreateId() async {
    final existing = await _secureStorage.read(
      key: SecureStorageKeys.installationId,
    );
    if (existing != null && _isUuid(existing)) return existing;

    final id = _idGenerator();
    if (!_isUuid(id)) {
      throw StateError('Installation ID generator returned an invalid UUID.');
    }
    await _secureStorage.write(
      key: SecureStorageKeys.installationId,
      value: id,
    );
    return id;
  }
}

bool _isUuid(String value) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
).hasMatch(value);

String _generateUuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}
