import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/storage/local/cache/get_response_cache_repository.dart';
import 'package:warkop_ckb_mobile/core/storage/local/database/app_database.dart';

void main() {
  late Directory temporaryDirectory;
  late AppDatabase database;
  late GetResponseCacheRepository cache;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ckb_get_cache_',
    );
    database = AppDatabase(
      factory: databaseFactoryFfi,
      pathProvider: () async => temporaryDirectory.path,
    );
    cache = GetResponseCacheRepository(database);
  });

  tearDown(() async {
    await database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'stores successful GET payloads per owner and returns them offline',
    () async {
      final fetchedAt = DateTime.utc(2026, 11, 29, 5);
      final online = await cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/profile',
        fetch: () async => <String, Object?>{'name': 'Employee A'},
        fetchedAt: fetchedAt,
      );
      final offline = await cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/profile',
        fetch: () async => throw const NetworkException(),
      );

      expect(online.source, CachedGetSource.network);
      expect(offline.source, CachedGetSource.cache);
      expect(offline.payload, {'name': 'Employee A'});
      expect(offline.cachedAt, fetchedAt);
    },
  );

  test(
    'does not serve another account cache or fabricate an empty response',
    () async {
      await cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/attendances',
        fetch: () async => <Object?>[],
      );

      await expectLater(
        cache.get(
          ownerUserId: 'user-b',
          requestKey: 'GET:/employee/attendances',
          fetch: () async => throw const NetworkException(),
        ),
        throwsA(isA<NetworkException>()),
      );
    },
  );

  test('does not use cached GET data after an authorization failure', () async {
    await cache.get(
      ownerUserId: 'user-a',
      requestKey: 'GET:/employee/profile',
      fetch: () async => <String, Object?>{'name': 'Employee A'},
    );

    await expectLater(
      cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/profile',
        fetch: () async => throw const UnauthorizedException(),
      ),
      throwsA(isA<UnauthorizedException>()),
    );
  });

  test(
    'preserves timeout error when no previous GET response exists',
    () async {
      await expectLater(
        cache.get(
          ownerUserId: 'user-a',
          requestKey: 'GET:/employee/profile',
          fetch: () async => throw const TimeoutException(),
        ),
        throwsA(isA<TimeoutException>()),
      );
    },
  );

  test(
    'upserts the latest successful GET response for one request key',
    () async {
      await cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/schedules?from=2026-11-01',
        fetch: () async => <String, Object?>{'items': <Object?>[]},
      );
      final refreshedAt = DateTime.utc(2026, 11, 29, 6);
      await cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/schedules?from=2026-11-01',
        fetch: () async => <String, Object?>{
          'items': <Object?>[
            {'id': 7},
          ],
        },
        fetchedAt: refreshedAt,
      );
      final result = await cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/schedules?from=2026-11-01',
        fetch: () async => throw const NetworkException(),
      );

      expect(result.payload, {
        'items': [
          {'id': 7},
        ],
      });
      expect(result.cachedAt, refreshedAt);
    },
  );

  test('concurrent requests for the same key share one in-flight Future',
      () async {
    var fetchCallCount = 0;
    final key = 'GET:/employee/profile';
    Future<Object?> fetchFn() async {
      fetchCallCount++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return <String, Object?>{'name': 'Employee A'};
    }

    // Fire two concurrent requests.
    final futures = await Future.wait([
      cache.get(ownerUserId: 'user-a', requestKey: key, fetch: fetchFn),
      cache.get(ownerUserId: 'user-a', requestKey: key, fetch: fetchFn),
    ]);

    // The network was only hit once.
    expect(fetchCallCount, 1);
    // Both callers received the same result.
    expect(futures[0].payload, futures[1].payload);
    expect(futures[0].source, CachedGetSource.network);
  });

  test('concurrent requests for different keys do NOT share in-flight Futures',
      () async {
    var fetchCallCount = 0;
    Future<Object?> fetchFn() async {
      fetchCallCount++;
      return <String, Object?>{'value': fetchCallCount};
    }

    await Future.wait([
      cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/profile',
        fetch: fetchFn,
      ),
      cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/schedules',
        fetch: fetchFn,
      ),
    ]);

    expect(fetchCallCount, 2);
  });

  test(
    'server errors (non-network) are NOT cached and propagate to caller',
    () async {
      // First, seed a valid cache entry.
      await cache.get(
        ownerUserId: 'user-a',
        requestKey: 'GET:/employee/profile',
        fetch: () async => <String, Object?>{'name': 'Employee A'},
      );

      // Server returns 500 — this should NOT fall back to cache.
      await expectLater(
        cache.get(
          ownerUserId: 'user-a',
          requestKey: 'GET:/employee/profile',
          fetch: () async => throw const ServerException(),
        ),
        throwsA(isA<ServerException>()),
      );
    },
  );

  test('invalid ownerUserId throws ArgumentError', () {
    expect(
      () => cache.get(
        ownerUserId: '   ',
        requestKey: 'GET:/employee/profile',
        fetch: () async => null,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('invalid requestKey (not starting with GET:) throws ArgumentError', () {
    expect(
      () => cache.get(
        ownerUserId: 'user-a',
        requestKey: 'POST:/employee/profile',
        fetch: () async => null,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });
}
