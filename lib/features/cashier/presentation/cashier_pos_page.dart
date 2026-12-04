import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../app/responsive/device_classification.dart';
import '../../../app/responsive/responsive_builder.dart';
import '../../../app/workspace/workspace_resolver.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/providers/network_providers.dart';
import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_error_view.dart';
import '../../employee/presentation/employee_pull_to_refresh.dart';
import '../data/cashier_models.dart';
import '../data/cashier_pos_models.dart';
import '../data/cashier_read_repository.dart';
import '../printer/printer_controller.dart';
import '../printer/printer_models.dart';
import 'cashier_checkout_widgets.dart';
import 'cashier_currency_formatter.dart';
import 'cashier_order_history_dialog.dart';
import 'cashier_pos_controller.dart';
import 'cashier_providers.dart';
import 'cashier_variant_dialog.dart';

enum _CompactPosStep { catalog, review, payment }

class CashierPosPage extends ConsumerStatefulWidget {
  const CashierPosPage({super.key});

  @override
  ConsumerState<CashierPosPage> createState() => _CashierPosPageState();
}

class _CashierPosPageState extends ConsumerState<CashierPosPage> {
  _CompactPosStep _compactStep = _CompactPosStep.catalog;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ownerId = ref.watch(cashierOwnerProvider);
    if (ownerId == null) {
      return const AppErrorView(
        message: 'Sesi kasir tidak tersedia. Masuk kembali untuk membuka POS.',
      );
    }

    final shiftAsync = ref.watch(cashierCurrentShiftProvider(ownerId));
    final categoriesAsync = ref.watch(cashierCategoriesProvider(ownerId));
    final productsAsync = ref.watch(cashierProductsProvider(ownerId));
    final posState = ref.watch(cashierPosControllerProvider);
    final printerState = ref.watch(printerControllerProvider);
    final connectivity = ref.watch(networkConnectivityStatusProvider).value;

    final shiftState = shiftAsync.value?.data;
    final shift = shiftState?.shift;
    final employeeCode = shift?.cashier?.employeeCode ?? '';

    final isCatalogOffline =
        (categoriesAsync.value?.isOffline ?? false) ||
        (productsAsync.value?.isOffline ?? false);
    final isDeviceOffline = connectivity?.hasNetworkInterface == false;
    final isOffline = isDeviceOffline || isCatalogOffline;

    return SafeArea(
      top: true,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.x2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PosTopBar(
              shift: shift,
              printerState: printerState,
              onPrinterSettings: () => context.push(cashierPrinterRoute),
              onHistory: () => showCashierOrderHistoryDialog(context),
              onCloseShift: () => _confirmCloseShift(context, ownerId),
            ),
            const Divider(height: 1),
            Expanded(
              child: posState.lastResult != null
                  ? CashierOrderResultView(
                      result: posState.lastResult!,
                      cashChange: posState.lastCashChange,
                      onNewOrder: () {
                        ref
                            .read(cashierPosControllerProvider.notifier)
                            .startNewOrder();
                        setState(() => _compactStep = _CompactPosStep.catalog);
                      },
                    )
                  : ResponsiveBuilder(
                      builder: (context, windowClass) {
                        if (shiftAsync.value != null &&
                            shiftState?.isActive != true) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.x5),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Shift kasir belum aktif. Buka shift dari Standby.',
                                  ),
                                  const SizedBox(height: AppSpacing.x3),
                                  FilledButton(
                                    onPressed: () =>
                                        context.go(cashierStandbyRoute),
                                    child: const Text('Kembali ke Standby'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (windowClass == WindowClass.compact) {
                          return _buildCompactBody(
                            context,
                            ownerId: ownerId,
                            employeeCode: employeeCode,
                            categoriesAsync: categoriesAsync,
                            productsAsync: productsAsync,
                            posState: posState,
                            isOffline: isOffline,
                          );
                        }
                        return _buildTabletBody(
                          context,
                          windowClass: windowClass,
                          ownerId: ownerId,
                          employeeCode: employeeCode,
                          categoriesAsync: categoriesAsync,
                          productsAsync: productsAsync,
                          posState: posState,
                          isOffline: isOffline,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactBody(
    BuildContext context, {
    required String ownerId,
    required String employeeCode,
    required AsyncValue<CashierReadResult<List<CashierCategory>>>
    categoriesAsync,
    required AsyncValue<CashierReadResult<List<CashierProduct>>> productsAsync,
    required CashierPosState posState,
    required bool isOffline,
  }) {
    final colors = Theme.of(context).colorScheme;
    switch (_compactStep) {
      case _CompactPosStep.catalog:
        return Stack(
          children: [
            Column(
              children: [
                if (isOffline)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.x4,
                      AppSpacing.x3,
                      AppSpacing.x4,
                      0,
                    ),
                    child: CashierOfflineOrderBanner(),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x4,
                    AppSpacing.x3,
                    AppSpacing.x4,
                    AppSpacing.x2,
                  ),
                  child: _SearchField(
                    controller: _searchController,
                    onChanged: (value) => ref
                        .read(cashierPosControllerProvider.notifier)
                        .setSearchQuery(value),
                  ),
                ),
                _HorizontalCategoryBar(
                  categoriesAsync: categoriesAsync,
                  selectedId: posState.selectedCategoryId,
                  onSelect: (id) => ref
                      .read(cashierPosControllerProvider.notifier)
                      .selectCategory(id),
                ),
                Expanded(
                  child: _ProductGrid(
                    productsAsync: productsAsync,
                    selectedCategoryId: posState.selectedCategoryId,
                    searchQuery: posState.searchQuery,
                    crossAxisCount: 2,
                    bottomPadding: 96,
                    onRefresh: () => _refreshPosData(ownerId),
                    onRetry: () =>
                        ref.invalidate(cashierProductsProvider(ownerId)),
                    onTapProduct: (p) => _handleProductTap(context, p),
                  ),
                ),
              ],
            ),
            if (posState.lines.isNotEmpty)
              Positioned(
                left: AppSpacing.x4,
                right: AppSpacing.x4,
                bottom: AppSpacing.x3,
                child: FilledButton(
                  onPressed: () =>
                      setState(() => _compactStep = _CompactPosStep.review),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: AppColors.brandBlue,
                    foregroundColor: colors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      const FaIcon(AppIcons.cart, size: 16),
                      const SizedBox(width: AppSpacing.x3),
                      Expanded(
                        child: Text(
                          '${posState.totalItems} item · Est. ${formatRupiah(posState.estimatedSubtotal)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Text('Lihat Keranjang'),
                    ],
                  ),
                ),
              ),
          ],
        );

      case _CompactPosStep.review:
        return Column(
          children: [
            _StepHeader(
              title: 'Review Keranjang',
              canBack: !posState.isCartLocked,
              onBack: () =>
                  setState(() => _compactStep = _CompactPosStep.catalog),
            ),
            Expanded(
              child: _CartItemsList(
                posState: posState,
                onEditVariants: (line) =>
                    _handleEditLineVariants(context, line),
                onClearCart: () => _confirmClearCart(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.x4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CashierOrderTypeSelector(
                    selected: posState.orderType,
                    enabled: !posState.isCartLocked,
                    onChanged: (t) => ref
                        .read(cashierPosControllerProvider.notifier)
                        .setOrderType(t),
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  FilledButton(
                    onPressed: posState.lines.isEmpty
                        ? null
                        : () => setState(
                            () => _compactStep = _CompactPosStep.payment,
                          ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(
                      'Lanjut Pembayaran (Est. ${formatRupiah(posState.estimatedSubtotal)})',
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case _CompactPosStep.payment:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StepHeader(
                title: 'Pembayaran',
                canBack: !posState.isCartLocked,
                onBack: () =>
                    setState(() => _compactStep = _CompactPosStep.review),
              ),
              const SizedBox(height: AppSpacing.x3),
              _CheckoutPanel(
                posState: posState,
                employeeCode: employeeCode,
                isOffline: isOffline,
                onSubmit: () => _handleSubmitOrder(context, employeeCode),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildTabletBody(
    BuildContext context, {
    required WindowClass windowClass,
    required String ownerId,
    required String employeeCode,
    required AsyncValue<CashierReadResult<List<CashierCategory>>>
    categoriesAsync,
    required AsyncValue<CashierReadResult<List<CashierProduct>>> productsAsync,
    required CashierPosState posState,
    required bool isOffline,
  }) {
    final isExpanded = windowClass == WindowClass.expanded;
    final cartWidth = isExpanded ? 340.0 : 280.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isExpanded) ...[
          SizedBox(
            width: 168,
            child: _VerticalCategorySidebar(
              categoriesAsync: categoriesAsync,
              selectedId: posState.selectedCategoryId,
              onSelect: (id) => ref
                  .read(cashierPosControllerProvider.notifier)
                  .selectCategory(id),
            ),
          ),
          const VerticalDivider(width: 1),
        ],
        Expanded(
          child: Column(
            children: [
              if (isOffline)
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.x4,
                    AppSpacing.x3,
                    AppSpacing.x4,
                    0,
                  ),
                  child: CashierOfflineOrderBanner(),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.x4,
                  AppSpacing.x3,
                  AppSpacing.x4,
                  AppSpacing.x2,
                ),
                child: _SearchField(
                  controller: _searchController,
                  onChanged: (value) => ref
                      .read(cashierPosControllerProvider.notifier)
                      .setSearchQuery(value),
                ),
              ),
              if (!isExpanded)
                _HorizontalCategoryBar(
                  categoriesAsync: categoriesAsync,
                  selectedId: posState.selectedCategoryId,
                  onSelect: (id) => ref
                      .read(cashierPosControllerProvider.notifier)
                      .selectCategory(id),
                ),
              Expanded(
                child: _ProductGrid(
                  productsAsync: productsAsync,
                  selectedCategoryId: posState.selectedCategoryId,
                  searchQuery: posState.searchQuery,
                  crossAxisCount: isExpanded ? 3 : 2,
                  bottomPadding: AppSpacing.x4,
                  onRefresh: () => _refreshPosData(ownerId),
                  onRetry: () =>
                      ref.invalidate(cashierProductsProvider(ownerId)),
                  onTapProduct: (p) => _handleProductTap(context, p),
                ),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        SizedBox(
          width: cartWidth,
          child: Column(
            children: [
              Expanded(
                child: _CartItemsList(
                  posState: posState,
                  onEditVariants: (line) =>
                      _handleEditLineVariants(context, line),
                  onClearCart: () => _confirmClearCart(context),
                ),
              ),
              const Divider(height: 1),
              SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.x3),
                child: _CheckoutPanel(
                  posState: posState,
                  employeeCode: employeeCode,
                  isOffline: isOffline,
                  onSubmit: () => _handleSubmitOrder(context, employeeCode),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _handleProductTap(
    BuildContext context,
    CashierProduct product,
  ) async {
    if (!product.isOrderable) return;
    if (!product.hasOptions) {
      ref.read(cashierPosControllerProvider.notifier).addProduct(product);
      return;
    }
    final selected = await showCashierVariantDialog(context, product: product);
    if (selected == null || !mounted) return;
    ref
        .read(cashierPosControllerProvider.notifier)
        .addProduct(product, selectedOptions: selected);
  }

  Future<void> _handleEditLineVariants(
    BuildContext context,
    CashierCartLine line,
  ) async {
    if (!line.product.hasOptions) return;
    final selected = await showCashierVariantDialog(
      context,
      product: line.product,
      initialSelection: line.selectedOptions,
    );
    if (selected == null || !mounted) return;
    ref
        .read(cashierPosControllerProvider.notifier)
        .replaceLineVariants(line.lineId, selected);
  }

  Future<void> _confirmClearCart(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kosongkan Keranjang'),
        content: const Text('Hapus seluruh item dari keranjang saat ini?'),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(cashierPosControllerProvider.notifier).clearCart();
    }
  }

  Future<void> _handleSubmitOrder(
    BuildContext context,
    String employeeCode,
  ) async {
    final posState = ref.read(cashierPosControllerProvider);
    if (posState.paymentMethod == CashierPaymentMethod.qris &&
        !posState.isOutcomeUnknown) {
      final confirmed = await showCashierQrisConfirmDialog(
        context,
        estimatedTotal: posState.estimatedSubtotal,
      );
      if (!confirmed || !mounted) return;
    }

    await ref
        .read(cashierPosControllerProvider.notifier)
        .submitOrder(employeeCode: employeeCode);
  }

  Future<void> _refreshPosData(String ownerId) async {
    Future<void> safeRefresh(Future<Object?> Function() run) async {
      try {
        await run();
      } on Object {
        // Providers retain their error state for UI error views.
      }
    }

    await Future.wait<void>([
      safeRefresh(() => ref.refresh(cashierCategoriesProvider(ownerId).future)),
      safeRefresh(() => ref.refresh(cashierProductsProvider(ownerId).future)),
      safeRefresh(
        () => ref.refresh(cashierCurrentShiftProvider(ownerId).future),
      ),
    ]);
  }

  Future<void> _confirmCloseShift(BuildContext context, String ownerId) async {
    final posState = ref.read(cashierPosControllerProvider);
    if (posState.isCartLocked) return;
    final controller = TextEditingController();
    final closed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tutup Shift Kasir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Setelah shift ditutup, perangkat kembali ke Standby tanpa logout terminal.',
            ),
            const SizedBox(height: AppSpacing.x3),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Kas akhir (opsional)',
                prefixText: 'Rp ',
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final raw = controller.text.trim();
              final endingCash = raw.isEmpty ? null : int.tryParse(raw);
              await ref
                  .read(cashierApiProvider)
                  .closeShift(endingCash: endingCash);
              await refreshCashierStandbyData(ref, ownerId);
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Tutup Shift'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (closed == true && context.mounted) {
      context.go(cashierStandbyRoute);
    }
  }
}

class _PosTopBar extends StatelessWidget {
  const _PosTopBar({
    required this.shift,
    required this.printerState,
    required this.onPrinterSettings,
    required this.onHistory,
    required this.onCloseShift,
  });

  final CashierShift? shift;
  final PrinterState printerState;
  final VoidCallback onPrinterSettings;
  final VoidCallback onHistory;
  final VoidCallback onCloseShift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final printerDotColor = switch (printerState.connectionStatus) {
      PrinterConnectionStatus.connected => AppColors.statusSuccess,
      PrinterConnectionStatus.connecting => AppColors.primary,
      PrinterConnectionStatus.disconnected ||
      PrinterConnectionStatus.connectionFailed => const Color(0xFFD97706),
      PrinterConnectionStatus.notConfigured => colors.onSurfaceVariant,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kasir POS',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  shift == null
                      ? 'Memuat shift...'
                      : '${shift!.cashier?.fullName ?? 'Kasir'} · ${shift!.schedule?.shiftName ?? 'Shift Aktif'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Tooltip(
            message: switch (printerState.connectionStatus) {
              PrinterConnectionStatus.connected => 'Printer terhubung',
              PrinterConnectionStatus.connecting => 'Menghubungkan printer',
              PrinterConnectionStatus.disconnected ||
              PrinterConnectionStatus.connectionFailed => 'Printer terputus',
              PrinterConnectionStatus.notConfigured => 'Printer belum diatur',
            },
            child: InkWell(
              onTap: onPrinterSettings,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: printerDotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const FaIcon(AppIcons.printer, size: 14),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Riwayat Shift',
            onPressed: onHistory,
            icon: const FaIcon(AppIcons.history, size: 16),
          ),
          TextButton.icon(
            onPressed: onCloseShift,
            style: TextButton.styleFrom(foregroundColor: colors.error),
            icon: const FaIcon(AppIcons.stop, size: 13),
            label: const Text('Tutup Shift'),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: const InputDecoration(
        hintText: 'Cari menu...',
        prefixIcon: Padding(
          padding: EdgeInsets.all(12),
          child: FaIcon(AppIcons.search, size: 14),
        ),
        isDense: true,
      ),
    );
  }
}

class _HorizontalCategoryBar extends StatelessWidget {
  const _HorizontalCategoryBar({
    required this.categoriesAsync,
    required this.selectedId,
    required this.onSelect,
  });

  final AsyncValue<CashierReadResult<List<CashierCategory>>> categoriesAsync;
  final int? selectedId;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    final categories = categoriesAsync.value?.data ?? const <CashierCategory>[];
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4),
        children: [
          ChoiceChip(
            label: const Text('Semua'),
            selected: selectedId == null,
            onSelected: (_) => onSelect(null),
          ),
          for (final category in categories) ...[
            const SizedBox(width: AppSpacing.x2),
            ChoiceChip(
              label: Text(category.name),
              selected: selectedId == category.id,
              onSelected: (_) => onSelect(category.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _VerticalCategorySidebar extends StatelessWidget {
  const _VerticalCategorySidebar({
    required this.categoriesAsync,
    required this.selectedId,
    required this.onSelect,
  });

  final AsyncValue<CashierReadResult<List<CashierCategory>>> categoriesAsync;
  final int? selectedId;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    final categories = categoriesAsync.value?.data ?? const <CashierCategory>[];
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.x2),
      children: [
        ListTile(
          title: const Text('Semua Menu'),
          selected: selectedId == null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          onTap: () => onSelect(null),
        ),
        for (final category in categories)
          ListTile(
            title: Text(category.name),
            selected: selectedId == category.id,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            onTap: () => onSelect(category.id),
          ),
      ],
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.productsAsync,
    required this.selectedCategoryId,
    required this.searchQuery,
    required this.crossAxisCount,
    required this.bottomPadding,
    required this.onRefresh,
    required this.onRetry,
    required this.onTapProduct,
  });

  final AsyncValue<CashierReadResult<List<CashierProduct>>> productsAsync;
  final int? selectedCategoryId;
  final String searchQuery;
  final int crossAxisCount;
  final double bottomPadding;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;
  final ValueChanged<CashierProduct> onTapProduct;

  @override
  Widget build(BuildContext context) {
    return productsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => EmployeePullToRefresh(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.x5),
              child: AppErrorView(
                message: error is AppException
                    ? error.userMessage
                    : 'Katalog produk belum dapat dimuat.',
                onRetry: onRetry,
              ),
            ),
          ],
        ),
      ),
      data: (result) {
        final query = searchQuery.trim().toLowerCase();
        final filtered = result.data
            .where((p) {
              if (selectedCategoryId != null &&
                  p.categoryId != selectedCategoryId) {
                return false;
              }
              if (query.isNotEmpty && !p.name.toLowerCase().contains(query)) {
                return false;
              }
              return true;
            })
            .toList(growable: false);

        if (filtered.isEmpty) {
          return EmployeePullToRefresh(
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                Padding(
                  padding: EdgeInsets.all(AppSpacing.x6),
                  child: Center(child: Text('Tidak ada produk yang sesuai.')),
                ),
              ],
            ),
          );
        }

        return EmployeePullToRefresh(
          onRefresh: onRefresh,
          child: GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.x4,
              AppSpacing.x3,
              AppSpacing.x4,
              bottomPadding,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: AppSpacing.x3,
              crossAxisSpacing: AppSpacing.x3,
              childAspectRatio: 0.72,
            ),
            itemCount: filtered.length,
            itemBuilder: (context, index) => _ProductCard(
              product: filtered[index],
              onTap: () => onTapProduct(filtered[index]),
            ),
          ),
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final CashierProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final orderable = product.isOrderable;

    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: orderable ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.x3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: orderable
                  ? colors.outlineVariant
                  : colors.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 84,
                  width: double.infinity,
                  child: product.imageUrl != null
                      ? Image.network(
                          product.imageUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 360,
                          errorBuilder: (_, _, _) =>
                              const _EmptyProductImageSlot(),
                        )
                      : const _EmptyProductImageSlot(),
                ),
              ),
              const SizedBox(height: AppSpacing.x2),
              Row(
                children: [
                  if (product.isRecommended)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softPrimary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Favorit',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandBlue,
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (!orderable)
                    Text(
                      'Habis',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else if (product.stock != null)
                    Text(
                      'Stok: ${product.stock}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.x1),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: orderable ? null : colors.onSurfaceVariant,
                      ),
                    ),
                    if (product.hasOptions)
                      Text(
                        'Pilih varian',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.brandBlue,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                formatRupiah(product.basePrice),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: orderable
                      ? AppColors.brandBlue
                      : colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyProductImageSlot extends StatelessWidget {
  const _EmptyProductImageSlot();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerLow,
      child: Center(
        child: FaIcon(
          AppIcons.mugHot,
          size: 22,
          color: colors.onSurfaceVariant.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

class _CartItemsList extends ConsumerWidget {
  const _CartItemsList({
    required this.posState,
    required this.onEditVariants,
    required this.onClearCart,
  });

  final CashierPosState posState;
  final ValueChanged<CashierCartLine> onEditVariants;
  final VoidCallback onClearCart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locked = posState.isCartLocked;

    if (posState.lines.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.x4),
          child: Text('Keranjang kosong. Pilih menu untuk memulai.'),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Keranjang (${posState.totalItems})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: locked ? null : onClearCart,
                icon: const FaIcon(AppIcons.trash, size: 12),
                label: const Text('Kosongkan'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x3),
            itemCount: posState.lines.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.x2),
            itemBuilder: (context, index) {
              final line = posState.lines[index];
              return Container(
                padding: const EdgeInsets.all(AppSpacing.x2),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            line.product.name,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          formatRupiah(line.estimatedLineSubtotal),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (line.variantSummary.isNotEmpty)
                      Text(
                        line.variantSummary,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    Row(
                      children: [
                        if (line.product.hasOptions)
                          TextButton(
                            onPressed: locked
                                ? null
                                : () => onEditVariants(line),
                            child: const Text('Ubah varian'),
                          ),
                        const Spacer(),
                        IconButton(
                          onPressed: locked
                              ? null
                              : () async {
                                  if (line.quantity <= 1) {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (dialogContext) => AlertDialog(
                                        title: const Text('Hapus Pesanan'),
                                        content: Text(
                                          'Hapus "${line.product.name}" dari keranjang?',
                                        ),
                                        actions: [
                                          OutlinedButton(
                                            onPressed: () =>
                                                Navigator.of(dialogContext)
                                                    .pop(false),
                                            child: const Text('Batal'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.of(dialogContext)
                                                    .pop(true),
                                            style: FilledButton.styleFrom(
                                              backgroundColor: colors.error,
                                              foregroundColor: colors.onError,
                                            ),
                                            child: const Text('Hapus'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirmed == true) {
                                      ref
                                          .read(
                                            cashierPosControllerProvider
                                                .notifier,
                                          )
                                          .removeLine(line.lineId);
                                    }
                                    return;
                                  }
                                  ref
                                      .read(
                                        cashierPosControllerProvider.notifier,
                                      )
                                      .updateQuantity(
                                        line.lineId,
                                        line.quantity - 1,
                                      );
                                },
                          icon: FaIcon(
                            line.quantity <= 1
                                ? AppIcons.trash
                                : AppIcons.minus,
                            size: 13,
                            color: line.quantity <= 1 ? colors.error : null,
                          ),
                        ),
                        Text('${line.quantity}'),
                        IconButton(
                          onPressed: locked
                              ? null
                              : () => ref
                                    .read(cashierPosControllerProvider.notifier)
                                    .updateQuantity(
                                      line.lineId,
                                      line.quantity + 1,
                                    ),
                          icon: const FaIcon(AppIcons.plus, size: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CheckoutPanel extends ConsumerWidget {
  const _CheckoutPanel({
    required this.posState,
    required this.employeeCode,
    required this.isOffline,
    required this.onSubmit,
  });

  final CashierPosState posState;
  final String employeeCode;
  final bool isOffline;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canSubmit =
        !posState.isSubmitting &&
        !isOffline &&
        employeeCode.isNotEmpty &&
        (posState.lines.isNotEmpty || posState.isOutcomeUnknown);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (posState.submissionError != null) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.x3),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Text(
              posState.submissionError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.x3),
        ],
        CashierOrderTypeSelector(
          selected: posState.orderType,
          enabled: !posState.isCartLocked,
          onChanged: (t) =>
              ref.read(cashierPosControllerProvider.notifier).setOrderType(t),
        ),
        const SizedBox(height: AppSpacing.x3),
        CashierPaymentMethodSelector(
          selected: posState.paymentMethod,
          enabled: !posState.isCartLocked,
          onChanged: (m) => ref
              .read(cashierPosControllerProvider.notifier)
              .setPaymentMethod(m),
        ),
        if (posState.paymentMethod == CashierPaymentMethod.cash) ...[
          const SizedBox(height: AppSpacing.x3),
          CashierCashInputSection(
            cashReceived: posState.cashReceived,
            estimatedSubtotal: posState.estimatedSubtotal,
            enabled: !posState.isSubmitting,
            onChanged: (v) => ref
                .read(cashierPosControllerProvider.notifier)
                .setCashReceived(v),
          ),
        ],
        const SizedBox(height: AppSpacing.x3),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text('Estimasi Total', overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: AppSpacing.x2),
            Text(
              formatRupiah(posState.estimatedSubtotal),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.brandBlue,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.x3),
        FilledButton(
          onPressed: canSubmit ? onSubmit : null,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: posState.isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  posState.isOutcomeUnknown
                      ? 'Coba Kirim Ulang'
                      : 'Kirim Pesanan',
                ),
        ),
      ],
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.title,
    required this.canBack,
    required this.onBack,
  });

  final String title;
  final bool canBack;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: canBack ? onBack : null,
          icon: const FaIcon(AppIcons.back, size: 16),
        ),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
