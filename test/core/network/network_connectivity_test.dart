import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/core/network/connectivity/network_connectivity.dart';

void main() {
  late FakeConnectivitySource source;
  late NetworkConnectivity monitor;

  setUp(() {
    source = FakeConnectivitySource();
    monitor = NetworkConnectivity(source);
  });

  tearDown(() async => source.close());

  test('reports offline when there is no network interface', () async {
    source.current = const [ConnectivityResult.none];
    expect((await monitor.checkStatus()).hasNetworkInterface, false);
  });

  test(
    'reports a network interface without claiming internet access',
    () async {
      source.current = const [ConnectivityResult.wifi];
      final status = await monitor.checkStatus();
      expect(status.hasNetworkInterface, true);
      expect(status.interfaces, [ConnectivityResult.wifi]);
    },
  );

  test('emits distinct network interface changes', () async {
    final observed = <NetworkConnectivityStatus>[];
    final subscription = monitor.statusChanges.listen(observed.add);
    source.changes.add(const [ConnectivityResult.wifi]);
    source.changes.add(const [ConnectivityResult.wifi]);
    source.changes.add(const [ConnectivityResult.none]);
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();

    expect(observed, hasLength(2));
    expect(observed.last.hasNetworkInterface, false);
  });

  test('watch stream starts with current connectivity status', () async {
    source.current = const [ConnectivityResult.mobile];

    expect((await monitor.watchStatus.first).interfaces, [
      ConnectivityResult.mobile,
    ]);
  });
}

class FakeConnectivitySource implements ConnectivitySource {
  final changes = StreamController<List<ConnectivityResult>>.broadcast();
  List<ConnectivityResult> current = const [ConnectivityResult.none];

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => current;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => changes.stream;

  Future<void> close() => changes.close();
}
