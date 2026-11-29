import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/config/app_environment.dart';
import 'package:warkop_ckb_mobile/core/errors/app_exception.dart';
import 'package:warkop_ckb_mobile/core/network/client/api_client.dart';
import 'package:warkop_ckb_mobile/core/storage/local/outbox/outbox_model.dart';
import 'package:warkop_ckb_mobile/core/sync/dio_outbox_transport.dart';
import 'package:warkop_ckb_mobile/core/sync/outbox_transport.dart';

void main() {
  const config = AppConfig(
    environment: AppEnvironment.development,
    apiBaseUrl: 'https://api.example.test/api',
  );

  OutboxRecord record() => OutboxRecord(
    id: 'local-1',
    ownerUserId: 'user-1',
    eventType: 'event.test',
    payload: const {'value': 42},
    idempotencyKey: 'stable-idempotency-key',
    status: OutboxStatus.pending,
    attemptCount: 0,
    occurredAt: DateTime.utc(2026, 11, 27),
    createdAt: DateTime.utc(2026, 11, 27),
    updatedAt: DateTime.utc(2026, 11, 27),
  );

  test(
    'Dio transport uses explicit request/receipt contract and stable key',
    () async {
      final adapter = _FakeAdapter();
      final client = ApiClient(
        config: config,
        tokenProvider: () async => 'secret-test-token',
        adapter: adapter,
      );
      final transport = DioOutboxTransport(
        client: client,
        contract: DioOutboxContract(
          relativePath: '/test-only/outbox',
          buildRequest: (event) => {
            'type': event.eventType,
            'payload': event.payload,
          },
          decodeReceipt: (body) => OutboxReceipt(
            serverId: (body as Map)['id'] as String,
            resourceType: body['type'] as String,
            payload: Map<String, Object?>.from(body['record'] as Map),
          ),
        ),
      );

      final receipt = await transport.deliver(record());

      expect(receipt.serverId, 'server-9');
      expect(adapter.requests.single.uri.path, '/api/test-only/outbox');
      expect(
        _header(adapter.requests.single.headers, 'idempotency-key'),
        'stable-idempotency-key',
      );
      expect(
        _header(adapter.requests.single.headers, 'authorization'),
        'Bearer secret-test-token',
      );
      expect(jsonDecode(adapter.requests.single.body as String), {
        'type': 'event.test',
        'payload': {'value': 42},
      });
      client.close();
    },
  );

  test(
    'unconfigured transport is explicitly unavailable and sends nothing',
    () {
      expect(const UnconfiguredOutboxTransport().isConfigured, isFalse);
    },
  );

  test('malformed success receipt maps to a safe parsing exception', () async {
    final client = ApiClient(
      config: config,
      tokenProvider: () async => null,
      adapter: _FakeAdapter(body: {'unexpected': true}),
    );
    final transport = DioOutboxTransport(
      client: client,
      contract: DioOutboxContract(
        relativePath: '/test-only/outbox',
        buildRequest: (_) => const {},
        decodeReceipt: (body) => OutboxReceipt(
          serverId: (body as Map)['id'] as String,
          resourceType: 'test',
          payload: const {},
        ),
      ),
    );

    await expectLater(
      transport.deliver(record()),
      throwsA(isA<ParsingException>()),
    );
    client.close();
  });
}

Object? _header(Map<String, dynamic> headers, String name) => headers.entries
    .where((entry) => entry.key.toLowerCase() == name)
    .map((entry) => entry.value)
    .firstOrNull;

class _CapturedRequest {
  const _CapturedRequest(this.uri, this.headers, this.body);

  final Uri uri;
  final Map<String, dynamic> headers;
  final Object? body;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({
    this.body = const {
      'id': 'server-9',
      'type': 'event.test',
      'record': {'value': 42},
    },
  });

  static const int statusCode = 200;
  final Object? body;
  final requests = <_CapturedRequest>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bodyBytes = requestStream == null
        ? null
        : await requestStream.fold<List<int>>(
            <int>[],
            (all, chunk) => all..addAll(chunk),
          );
    requests.add(
      _CapturedRequest(
        options.uri,
        Map<String, dynamic>.from(options.headers),
        bodyBytes == null ? null : utf8.decode(bodyBytes),
      ),
    );
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
