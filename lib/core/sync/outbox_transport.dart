import 'package:dio/dio.dart';

import '../storage/local/outbox/outbox_model.dart';

class OutboxReceipt {
  const OutboxReceipt({
    required this.serverId,
    required this.resourceType,
    required this.payload,
  });

  final String serverId;
  final String resourceType;
  final Map<String, Object?> payload;
}

abstract interface class OutboxTransport {
  bool get isConfigured;

  Future<OutboxReceipt> deliver(
    OutboxRecord record, {
    CancelToken? cancelToken,
  });
}

class UnconfiguredOutboxTransport implements OutboxTransport {
  const UnconfiguredOutboxTransport();

  @override
  bool get isConfigured => false;

  @override
  Future<OutboxReceipt> deliver(
    OutboxRecord record, {
    CancelToken? cancelToken,
  }) => throw const OutboxTransportUnavailableException();
}

class OutboxTransportUnavailableException implements Exception {
  const OutboxTransportUnavailableException();
}
