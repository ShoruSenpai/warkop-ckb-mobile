import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../errors/app_exception.dart';

class SecureStorageService {
  const SecureStorageService(this._storage);

  final FlutterSecureStorage _storage;

  Future<void> write({required String key, required String value}) async {
    _validateKey(key);
    try {
      await _storage.write(key: key, value: value);
    } on Exception {
      throw const StorageException();
    }
  }

  Future<String?> read({required String key}) async {
    _validateKey(key);
    try {
      return await _storage.read(key: key);
    } on Exception {
      throw const StorageException();
    }
  }

  Future<void> delete({required String key}) async {
    _validateKey(key);
    try {
      await _storage.delete(key: key);
    } on Exception {
      throw const StorageException();
    }
  }

  Future<void> deleteAll() async {
    try {
      await _storage.deleteAll();
    } on Exception {
      throw const StorageException();
    }
  }

  void _validateKey(String key) {
    if (key.trim().isEmpty) {
      throw ArgumentError.value(key, 'key', 'must not be empty');
    }
  }
}
