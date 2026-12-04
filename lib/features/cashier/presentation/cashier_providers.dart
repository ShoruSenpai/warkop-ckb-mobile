import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/providers/network_providers.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/session/session_state.dart';
import '../../../core/storage/local/providers/local_storage_providers.dart';
import '../data/cashier_api.dart';
import '../data/cashier_models.dart';
import '../data/cashier_pos_models.dart';
import '../data/cashier_read_repository.dart';

final cashierApiProvider = Provider<CashierApi>(
  (ref) => CashierApi(ref.watch(apiClientProvider)),
);

final cashierReadRepositoryProvider = Provider<CashierReadRepository>(
  (ref) => CashierReadRepository(
    api: ref.watch(cashierApiProvider),
    cache: ref.watch(getResponseCacheRepositoryProvider),
  ),
);

final cashierOwnerProvider = Provider<String?>((ref) {
  final session = ref.watch(sessionManagerProvider).asData?.value;
  if (session?.status != SessionStatus.authenticated ||
      session?.serverRole != 'cashier') {
    return null;
  }
  return session?.serverUserId;
});

final cashierStoreStatusProvider = FutureProvider.autoDispose
    .family<CashierReadResult<StoreOperationStatus>, String>(
      (ref, ownerId) => ref
          .watch(cashierReadRepositoryProvider)
          .getStoreStatus(ownerUserId: ownerId),
      retry: (_, _) => null,
    );

final cashierCurrentShiftProvider = FutureProvider.autoDispose
    .family<CashierReadResult<CashierShiftState>, String>(
      (ref, ownerId) => ref
          .watch(cashierReadRepositoryProvider)
          .getCurrentShift(ownerUserId: ownerId),
      retry: (_, _) => null,
    );

final cashierCategoriesProvider = FutureProvider.autoDispose
    .family<CashierReadResult<List<CashierCategory>>, String>(
      (ref, ownerId) => ref
          .watch(cashierReadRepositoryProvider)
          .getCategories(ownerUserId: ownerId),
      retry: (_, _) => null,
    );

final cashierProductsProvider = FutureProvider.autoDispose
    .family<CashierReadResult<List<CashierProduct>>, String>(
      (ref, ownerId) => ref
          .watch(cashierReadRepositoryProvider)
          .getProducts(ownerUserId: ownerId),
      retry: (_, _) => null,
    );

final cashierOrderHistoryProvider = FutureProvider.autoDispose
    .family<CashierOrderPage, int>(
      (ref, page) => ref.watch(cashierApiProvider).getOrders(page: page),
      retry: (_, _) => null,
    );

final cashierOrderDetailProvider = FutureProvider.autoDispose
    .family<CashierOrder, int>(
      (ref, orderId) => ref.watch(cashierApiProvider).getOrder(orderId),
      retry: (_, _) => null,
    );

/// Tracks whether the authenticated Cashier currently has an active shift.
///
/// `null` means shift state is not yet known (loading or unavailable offline
/// without cached data).
final cashierShiftActiveProvider = Provider<bool?>((ref) {
  final ownerId = ref.watch(cashierOwnerProvider);
  if (ownerId == null) return null;
  final shiftAsync = ref.watch(cashierCurrentShiftProvider(ownerId));
  return shiftAsync.asData?.value.data.isActive;
});

Future<void> refreshCashierStandbyData(WidgetRef ref, String ownerId) async {
  Future<void> safeRefresh(Future<Object?> Function() run) async {
    try {
      await run();
    } on Object {
      // Individual providers retain their error state for UI error views.
    }
  }

  await Future.wait<void>([
    safeRefresh(() => ref.refresh(cashierStoreStatusProvider(ownerId).future)),
    safeRefresh(() => ref.refresh(cashierCurrentShiftProvider(ownerId).future)),
  ]);
}
