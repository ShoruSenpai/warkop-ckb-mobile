import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config_provider.dart';
import '../../session/session_manager.dart';
import '../../session/session_state.dart';
import '../../storage/secure/secure_storage_keys.dart';
import '../../storage/secure/secure_storage_provider.dart';
import '../client/api_client.dart';
import '../connectivity/network_connectivity.dart';

class ServerTimeNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void update(DateTime serverTime) {
    state = serverTime;
  }
}

final serverTimeProvider = NotifierProvider<ServerTimeNotifier, DateTime?>(
  ServerTimeNotifier.new,
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final secureStorage = ref.watch(secureStorageServiceProvider);
  final client = ApiClient(
    config: ref.watch(appConfigProvider),
    tokenProvider: () => secureStorage.read(key: SecureStorageKeys.accessToken),
    onServerTime: (serverTime) =>
        ref.read(serverTimeProvider.notifier).update(serverTime),
    onUnauthorized: () async {
      final session = ref.read(sessionManagerProvider).value;
      final userId = session?.serverUserId;
      if (session?.status == SessionStatus.authenticated && userId != null) {
        await ref
            .read(sessionManagerProvider.notifier)
            .expireAfterUnauthorized(expectedServerUserId: userId);
      }
    },
  );
  ref.onDispose(client.close);
  return client;
});

final connectivityPluginProvider = Provider<Connectivity>(
  (ref) => Connectivity(),
);

final connectivitySourceProvider = Provider<ConnectivitySource>(
  (ref) => PluginConnectivitySource(ref.watch(connectivityPluginProvider)),
);

final networkConnectivityProvider = Provider<NetworkConnectivity>(
  (ref) => NetworkConnectivity(ref.watch(connectivitySourceProvider)),
);

final networkConnectivityStatusProvider =
    StreamProvider<NetworkConnectivityStatus>(
      (ref) => ref.watch(networkConnectivityProvider).watchStatus,
    );
