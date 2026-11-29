import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/providers/network_providers.dart';
import '../core/session/session_manager.dart';
import '../core/sync/outbox_foreground_sync.dart';
import '../core/sync/sync_providers.dart';
import '../shared/theme/app_theme.dart';
import '../shared/theme/theme_mode_controller.dart';
import 'responsive/orientation_manager.dart';
import 'router/app_router.dart';

class WarkopCakKeboApp extends ConsumerStatefulWidget {
  const WarkopCakKeboApp({super.key});

  @override
  ConsumerState<WarkopCakKeboApp> createState() => _WarkopCakKeboAppState();
}

class _WarkopCakKeboAppState extends ConsumerState<WarkopCakKeboApp>
    with WidgetsBindingObserver {
  late final OutboxForegroundSync _foregroundSync;

  @override
  void initState() {
    super.initState();
    _foregroundSync = OutboxForegroundSync(
      readSession: () async => ref.read(sessionManagerProvider).value,
      checkConnectivity: () =>
          ref.read(networkConnectivityProvider).checkStatus(),
      sync: ({required session, required hasNetworkInterface}) => ref
          .read(outboxSyncCoordinatorProvider)
          .syncPending(
            session: session,
            hasNetworkInterface: hasNetworkInterface,
          ),
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(sessionManagerProvider.notifier).expireIfInactive());
      unawaited(_foregroundSync.appResumed());
    } else {
      _foregroundSync.appBecameInactive();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sessionManagerProvider);
    ref.listen(sessionManagerProvider, (previous, next) {
      unawaited(_foregroundSync.sessionChanged(next.value));
    });
    ref.listen(networkConnectivityStatusProvider, (previous, next) {
      final status = next.value;
      if (status != null) {
        unawaited(_foregroundSync.connectivityChanged(status));
      }
    });
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Warkop Cak Kebo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
      builder: (context, child) =>
          OrientationManager(child: child ?? const SizedBox.shrink()),
    );
  }
}
