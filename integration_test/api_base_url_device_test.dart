import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:warkop_ckb_mobile/core/config/app_config.dart';
import 'package:warkop_ckb_mobile/core/network/config/api_config.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dotenv API base URL reaches the read-only profile route', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);

    final config = await AppConfig.load();
    final apiConfig = ApiConfig.fromAppConfig(config);
    final interfaces = await Connectivity().checkConnectivity();
    final interfaceSummary = interfaces.map((result) => result.name).join(',');
    final baseUri = Uri.parse(apiConfig.baseUrl);
    try {
      final socket = await Socket.connect(
        baseUri.host,
        baseUri.port,
        timeout: const Duration(seconds: 5),
      );
      socket.destroy();
    } on SocketException catch (error) {
      fail(
        'Device TCP probe failed; interfaces=$interfaceSummary; '
        'osCode=${error.osError?.errorCode ?? 'unknown'}.',
      );
    }

    final client = Dio(
      BaseOptions(
        baseUrl: apiConfig.baseUrl,
        connectTimeout: apiConfig.connectTimeout,
        sendTimeout: apiConfig.sendTimeout,
        receiveTimeout: apiConfig.receiveTimeout,
        responseType: ResponseType.plain,
      ),
    );
    addTearDown(client.close);

    late final Response<Object?> response;
    try {
      response = await client.get<Object?>(
        '/employee/profile',
        options: Options(validateStatus: (status) => status != null),
      );
    } on DioException catch (error) {
      final cause = error.error;
      final causeText = cause?.toString().toLowerCase() ?? '';
      final reason = switch (true) {
        _ when causeText.contains('cleartext') => 'cleartext_blocked',
        _ when causeText.contains('timed out') => 'timed_out',
        _ when causeText.contains('refused') => 'connection_refused',
        _ when causeText.contains('unreachable') => 'network_unreachable',
        _ => cause?.runtimeType.toString() ?? 'unknown',
      };
      fail('Device HTTP transport failed: ${error.type.name}; reason=$reason.');
    }

    expect(response.statusCode, 401);
    expect(response.requestOptions.uri.path, '/api/employee/profile');
    expect(
      response.requestOptions.headers.keys.any(
        (key) => key.toLowerCase() == 'authorization',
      ),
      isFalse,
    );
  });
}
