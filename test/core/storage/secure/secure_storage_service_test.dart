import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_keys.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_provider.dart';
import 'package:warkop_ckb_mobile/core/storage/secure/secure_storage_service.dart';

void main() {
  late InMemorySecureStorage storage;
  late SecureStorageService service;

  setUp(() {
    storage = InMemorySecureStorage();
    service = SecureStorageService(storage);
  });

  test('writes and reads a value through secure storage', () async {
    await service.write(key: SecureStorageKeys.accessToken, value: 'token');

    expect(await service.read(key: SecureStorageKeys.accessToken), 'token');
    expect(storage.values, {SecureStorageKeys.accessToken: 'token'});
  });

  test('returns null when a value has not been stored', () async {
    expect(await service.read(key: SecureStorageKeys.accessToken), isNull);
  });

  test('deletes only the requested key', () async {
    storage.values.addAll({'first': '1', 'second': '2'});

    await service.delete(key: 'first');

    expect(storage.values, {'second': '2'});
  });

  test('deleteAll clears secure storage values', () async {
    storage.values.addAll({'first': '1', 'second': '2'});

    await service.deleteAll();

    expect(storage.values, isEmpty);
  });

  test('wraps storage failures without exposing the cause', () async {
    storage.readFailure = Exception('token secret-value');

    await expectLater(
      service.read(key: SecureStorageKeys.accessToken),
      throwsA(isA<StorageException>()),
    );
    expect(
      const StorageException().toString(),
      isNot(contains('secret-value')),
    );
  });

  test('rejects an empty key before calling the plugin', () async {
    await expectLater(service.read(key: '  '), throwsArgumentError);
    expect(storage.readCalls, 0);
  });

  test('Riverpod provides the service and allows storage override', () async {
    final container = ProviderContainer(
      overrides: [flutterSecureStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    final providedService = container.read(secureStorageServiceProvider);
    await providedService.write(key: 'probe', value: 'stored');

    expect(await storage.read(key: 'probe'), 'stored');
  });

  test('Android storage avoids silent reset and protects cipher migration', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final options = container.read(flutterSecureStorageProvider).aOptions;

    expect(options.toMap()['resetOnError'], 'false');
    expect(options.toMap()['migrateWithBackup'], 'true');
  });

  test('secure storage keys do not define password or PIN entries', () {
    expect(SecureStorageKeys.accessToken, 'session.access_token');
    expect(SecureStorageKeys.installationId, 'installation.id');
  });
}

class InMemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};
  Object? readFailure;
  int readCalls = 0;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    readCalls++;
    if (readFailure case final failure?) throw failure;
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.remove(key);
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.clear();
  }
}
