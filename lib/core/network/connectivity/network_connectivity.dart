import 'package:connectivity_plus/connectivity_plus.dart';

abstract interface class ConnectivitySource {
  Future<List<ConnectivityResult>> checkConnectivity();

  Stream<List<ConnectivityResult>> get onConnectivityChanged;
}

class PluginConnectivitySource implements ConnectivitySource {
  const PluginConnectivitySource(this._connectivity);

  final Connectivity _connectivity;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() =>
      _connectivity.checkConnectivity();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged;
}

class NetworkConnectivity {
  const NetworkConnectivity(this._source);

  final ConnectivitySource _source;

  Future<NetworkConnectivityStatus> checkStatus() async =>
      NetworkConnectivityStatus.fromResults(await _source.checkConnectivity());

  Stream<NetworkConnectivityStatus> get watchStatus async* {
    yield await checkStatus();
    yield* statusChanges;
  }

  Stream<NetworkConnectivityStatus> get statusChanges => _source
      .onConnectivityChanged
      .map(NetworkConnectivityStatus.fromResults)
      .distinct();
}

class NetworkConnectivityStatus {
  NetworkConnectivityStatus._(this.interfaces);

  factory NetworkConnectivityStatus.fromResults(
    List<ConnectivityResult> results,
  ) {
    final unique = results.toSet().toList()
      ..sort((left, right) => left.index.compareTo(right.index));
    if (unique.length > 1) unique.remove(ConnectivityResult.none);
    return NetworkConnectivityStatus._(List.unmodifiable(unique));
  }

  final List<ConnectivityResult> interfaces;

  bool get hasNetworkInterface =>
      interfaces.isNotEmpty && !interfaces.contains(ConnectivityResult.none);

  @override
  bool operator ==(Object other) =>
      other is NetworkConnectivityStatus &&
      other.interfaces.length == interfaces.length &&
      other.interfaces.indexed.every(
        (entry) => interfaces[entry.$1] == entry.$2,
      );

  @override
  int get hashCode => Object.hashAll(interfaces);
}
