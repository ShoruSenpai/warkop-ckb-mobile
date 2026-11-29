import 'package:dio/dio.dart';

import '../errors/app_exception.dart';
import '../network/client/api_client.dart';
import '../storage/local/outbox/outbox_model.dart';
import 'outbox_transport.dart';

typedef OutboxRequestBuilder = Object? Function(OutboxRecord record);
typedef OutboxReceiptDecoder = OutboxReceipt Function(Object? responseBody);

class DioOutboxContract {
  const DioOutboxContract({
    required this.relativePath,
    required this.buildRequest,
    required this.decodeReceipt,
  });

  final String relativePath;
  final OutboxRequestBuilder buildRequest;
  final OutboxReceiptDecoder decodeReceipt;
}

class DioOutboxTransport implements OutboxTransport {
  DioOutboxTransport({required this.client, required this.contract});

  final ApiClient client;
  final DioOutboxContract contract;

  @override
  bool get isConfigured => true;

  @override
  Future<OutboxReceipt> deliver(
    OutboxRecord record, {
    CancelToken? cancelToken,
  }) async {
    final response = await client.post<Object?>(
      contract.relativePath,
      data: contract.buildRequest(record),
      cancelToken: cancelToken,
      options: Options(headers: {'Idempotency-Key': record.idempotencyKey}),
    );

    try {
      final receipt = contract.decodeReceipt(response.data);
      if (receipt.serverId.trim().isEmpty ||
          receipt.resourceType.trim().isEmpty) {
        throw const ParsingException();
      }
      return OutboxReceipt(
        serverId: receipt.serverId,
        resourceType: receipt.resourceType,
        payload: Map.unmodifiable(receipt.payload),
      );
    } on AppException {
      rethrow;
    } on FormatException {
      throw const ParsingException();
    } on TypeError {
      throw const ParsingException();
    }
  }
}
