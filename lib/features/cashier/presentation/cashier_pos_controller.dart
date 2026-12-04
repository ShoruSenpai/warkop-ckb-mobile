import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/providers/network_providers.dart';
import '../data/cashier_invoice_generator.dart';
import '../data/cashier_pos_models.dart';
import 'cashier_providers.dart';

@immutable
final class CashierCartLine {
  const CashierCartLine({
    required this.lineId,
    required this.product,
    required this.selectedOptions,
    required this.quantity,
  });

  final String lineId;
  final CashierProduct product;
  final List<CashierOptionValue> selectedOptions;
  final int quantity;

  List<int> get optionValueIds =>
      selectedOptions.map((o) => o.id).toList()..sort();

  int get unitEstimatedPrice =>
      product.basePrice +
      selectedOptions.fold<int>(0, (sum, opt) => sum + opt.extraPrice);

  int get estimatedLineSubtotal => unitEstimatedPrice * quantity;

  String get variantSummary =>
      selectedOptions.map((o) => o.optionName).join(', ');

  CashierCartLine copyWith({
    List<CashierOptionValue>? selectedOptions,
    int? quantity,
    String? lineId,
  }) {
    return CashierCartLine(
      lineId: lineId ?? this.lineId,
      product: product,
      selectedOptions: selectedOptions ?? this.selectedOptions,
      quantity: quantity ?? this.quantity,
    );
  }
}

@immutable
final class CashierPosState {
  const CashierPosState({
    this.lines = const [],
    this.selectedCategoryId,
    this.searchQuery = '',
    this.orderType = CashierOrderType.dinein,
    this.paymentMethod = CashierPaymentMethod.cash,
    this.cashReceived,
    this.isSubmitting = false,
    this.isOutcomeUnknown = false,
    this.pendingInvoiceCode,
    this.pendingOrderType,
    this.pendingPaymentMethod,
    this.pendingItems,
    this.submissionError,
    this.lastResult,
    this.lastCashChange,
  });

  final List<CashierCartLine> lines;
  final int? selectedCategoryId;
  final String searchQuery;
  final CashierOrderType orderType;
  final CashierPaymentMethod paymentMethod;
  final int? cashReceived;
  final bool isSubmitting;
  final bool isOutcomeUnknown;
  final String? pendingInvoiceCode;
  final CashierOrderType? pendingOrderType;
  final CashierPaymentMethod? pendingPaymentMethod;
  final List<CashierOrderRequestItem>? pendingItems;
  final String? submissionError;
  final CashierOrderSubmissionResult? lastResult;
  final int? lastCashChange;

  int get totalItems => lines.fold<int>(0, (sum, line) => sum + line.quantity);

  int get estimatedSubtotal =>
      lines.fold<int>(0, (sum, line) => sum + line.estimatedLineSubtotal);

  bool get isCartLocked => isSubmitting || isOutcomeUnknown;

  CashierPosState copyWith({
    List<CashierCartLine>? lines,
    int? Function()? selectedCategoryId,
    String? searchQuery,
    CashierOrderType? orderType,
    CashierPaymentMethod? paymentMethod,
    int? Function()? cashReceived,
    bool? isSubmitting,
    bool? isOutcomeUnknown,
    String? Function()? pendingInvoiceCode,
    CashierOrderType? Function()? pendingOrderType,
    CashierPaymentMethod? Function()? pendingPaymentMethod,
    List<CashierOrderRequestItem>? Function()? pendingItems,
    String? Function()? submissionError,
    CashierOrderSubmissionResult? Function()? lastResult,
    int? Function()? lastCashChange,
  }) {
    return CashierPosState(
      lines: lines ?? this.lines,
      selectedCategoryId: selectedCategoryId != null
          ? selectedCategoryId()
          : this.selectedCategoryId,
      searchQuery: searchQuery ?? this.searchQuery,
      orderType: orderType ?? this.orderType,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      cashReceived: cashReceived != null ? cashReceived() : this.cashReceived,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isOutcomeUnknown: isOutcomeUnknown ?? this.isOutcomeUnknown,
      pendingInvoiceCode: pendingInvoiceCode != null
          ? pendingInvoiceCode()
          : this.pendingInvoiceCode,
      pendingOrderType: pendingOrderType != null
          ? pendingOrderType()
          : this.pendingOrderType,
      pendingPaymentMethod: pendingPaymentMethod != null
          ? pendingPaymentMethod()
          : this.pendingPaymentMethod,
      pendingItems: pendingItems != null ? pendingItems() : this.pendingItems,
      submissionError: submissionError != null
          ? submissionError()
          : this.submissionError,
      lastResult: lastResult != null ? lastResult() : this.lastResult,
      lastCashChange: lastCashChange != null
          ? lastCashChange()
          : this.lastCashChange,
    );
  }
}

final cashierPosControllerProvider =
    NotifierProvider<CashierPosController, CashierPosState>(
      CashierPosController.new,
    );

class CashierPosController extends Notifier<CashierPosState> {
  @override
  CashierPosState build() => const CashierPosState();

  static String buildLineId(int productId, List<CashierOptionValue> options) {
    final ids = options.map((o) => o.id).toList()..sort();
    return '$productId:${ids.join(',')}';
  }

  /// Validates [selectedByGroup] against [product.optionGroups].
  /// Returns null if valid, or a user-facing validation error message.
  static String? validateVariantSelection(
    CashierProduct product,
    Map<int, List<CashierOptionValue>> selectedByGroup,
  ) {
    for (final group in product.optionGroups) {
      final count = selectedByGroup[group.id]?.length ?? 0;
      if (group.isRequired && count < 1) {
        return "Opsi wajib '${group.groupName}' harus dipilih.";
      }
      if (count > group.maxChoices) {
        return "Pilihan pada '${group.groupName}' maksimal ${group.maxChoices}.";
      }
    }
    return null;
  }

  void selectCategory(int? categoryId) {
    state = state.copyWith(selectedCategoryId: () => categoryId);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setOrderType(CashierOrderType type) {
    if (state.isCartLocked) return;
    state = state.copyWith(orderType: type, submissionError: () => null);
  }

  void setPaymentMethod(CashierPaymentMethod method) {
    if (state.isCartLocked) return;
    state = state.copyWith(paymentMethod: method, submissionError: () => null);
  }

  void setCashReceived(int? amount) {
    if (state.isSubmitting) return;
    state = state.copyWith(
      cashReceived: () => amount,
      submissionError: () => null,
    );
  }

  bool addProduct(
    CashierProduct product, {
    List<CashierOptionValue> selectedOptions = const [],
    int quantity = 1,
  }) {
    if (state.isCartLocked || !product.isOrderable || quantity < 1) {
      return false;
    }
    final lineId = buildLineId(product.id, selectedOptions);
    final updated = List<CashierCartLine>.from(state.lines);
    final existingIndex = updated.indexWhere((line) => line.lineId == lineId);
    if (existingIndex >= 0) {
      final existing = updated[existingIndex];
      updated[existingIndex] = existing.copyWith(
        quantity: existing.quantity + quantity,
      );
    } else {
      updated.add(
        CashierCartLine(
          lineId: lineId,
          product: product,
          selectedOptions: List.unmodifiable(selectedOptions),
          quantity: quantity,
        ),
      );
    }
    state = state.copyWith(lines: updated, submissionError: () => null);
    return true;
  }

  void updateQuantity(String lineId, int newQuantity) {
    if (state.isCartLocked) return;
    if (newQuantity <= 0) {
      removeLine(lineId);
      return;
    }
    final updated = [
      for (final line in state.lines)
        if (line.lineId == lineId) line.copyWith(quantity: newQuantity) else line,
    ];
    state = state.copyWith(lines: updated, submissionError: () => null);
  }

  void removeLine(String lineId) {
    if (state.isCartLocked) return;
    state = state.copyWith(
      lines: state.lines.where((l) => l.lineId != lineId).toList(),
      submissionError: () => null,
    );
  }

  void replaceLineVariants(
    String lineId,
    List<CashierOptionValue> newOptions,
  ) {
    if (state.isCartLocked) return;
    final index = state.lines.indexWhere((l) => l.lineId == lineId);
    if (index < 0) return;

    final target = state.lines[index];
    final newLineId = buildLineId(target.product.id, newOptions);
    final updated = List<CashierCartLine>.from(state.lines)..removeAt(index);

    final mergeIndex = updated.indexWhere((l) => l.lineId == newLineId);
    if (mergeIndex >= 0) {
      final existing = updated[mergeIndex];
      updated[mergeIndex] = existing.copyWith(
        quantity: existing.quantity + target.quantity,
      );
    } else {
      updated.insert(
        index,
        target.copyWith(
          lineId: newLineId,
          selectedOptions: List.unmodifiable(newOptions),
        ),
      );
    }
    state = state.copyWith(lines: updated, submissionError: () => null);
  }

  void clearCart() {
    if (state.isCartLocked) return;
    state = state.copyWith(
      lines: const [],
      cashReceived: () => null,
      submissionError: () => null,
    );
  }

  void startNewOrder() {
    if (state.isSubmitting) return;
    state = CashierPosState(
      selectedCategoryId: state.selectedCategoryId,
      searchQuery: state.searchQuery,
    );
  }

  /// Submits the current order (or retries the unresolved pending order with the
  /// exact same invoice code and normalized payload).
  Future<CashierOrderSubmissionResult?> submitOrder({
    required String employeeCode,
  }) async {
    if (state.isSubmitting) return null;

    final isRetry =
        state.isOutcomeUnknown &&
        state.pendingInvoiceCode != null &&
        state.pendingItems != null &&
        state.pendingOrderType != null &&
        state.pendingPaymentMethod != null;

    if (!isRetry && state.lines.isEmpty) {
      state = state.copyWith(submissionError: () => 'Keranjang masih kosong.');
      return null;
    }

    final paymentMethod =
        isRetry ? state.pendingPaymentMethod! : state.paymentMethod;
    if (paymentMethod == CashierPaymentMethod.cash) {
      final received = state.cashReceived;
      final estimated = state.estimatedSubtotal;
      if (received == null || received < estimated) {
        state = state.copyWith(
          submissionError: () =>
              'Nominal uang tunai harus minimal sebesar estimasi total.',
        );
        return null;
      }
    }

    final invoiceCode = isRetry
        ? state.pendingInvoiceCode!
        : CashierInvoiceGenerator.generate(
            employeeCode: employeeCode,
            nowUtc: ref.read(serverTimeProvider),
          );
    final orderType = isRetry ? state.pendingOrderType! : state.orderType;
    final items = isRetry
        ? state.pendingItems!
        : state.lines
              .map(
                (line) => CashierOrderRequestItem(
                  productId: line.product.id,
                  quantity: line.quantity,
                  optionValueIds: line.optionValueIds,
                ),
              )
              .toList(growable: false);

    state = state.copyWith(
      isSubmitting: true,
      pendingInvoiceCode: () => invoiceCode,
      pendingOrderType: () => orderType,
      pendingPaymentMethod: () => paymentMethod,
      pendingItems: () => items,
      submissionError: () => null,
    );

    try {
      final result = await ref
          .read(cashierApiProvider)
          .createOrder(
            invoiceCode: invoiceCode,
            orderType: orderType,
            paymentMethod: paymentMethod,
            items: items,
          );

      final cashChange = paymentMethod == CashierPaymentMethod.cash &&
              state.cashReceived != null
          ? state.cashReceived! - result.order.finalAmount
          : null;

      state = state.copyWith(
        lines: const [],
        cashReceived: () => null,
        isSubmitting: false,
        isOutcomeUnknown: false,
        pendingInvoiceCode: () => null,
        pendingOrderType: () => null,
        pendingPaymentMethod: () => null,
        pendingItems: () => null,
        submissionError: () => null,
        lastResult: () => result,
        lastCashChange: () => cashChange,
      );

      final ownerId = ref.read(cashierOwnerProvider);
      if (ownerId != null) {
        ref.invalidate(cashierOrderHistoryProvider);
        ref.invalidate(cashierCurrentShiftProvider(ownerId));
      }
      return result;
    } on TimeoutException {
      state = state.copyWith(
        isSubmitting: false,
        isOutcomeUnknown: true,
        submissionError: () =>
            'Koneksi melewati batas waktu. Tekan "Coba Kirim Ulang" untuk memakai invoice yang sama ($invoiceCode) tanpa membuat transaksi ganda.',
      );
      return null;
    } on NetworkException {
      state = state.copyWith(
        isSubmitting: false,
        isOutcomeUnknown: true,
        submissionError: () =>
            'Koneksi terputus saat mengirim pesanan. Tekan "Coba Kirim Ulang" dengan invoice yang sama ($invoiceCode).',
      );
      return null;
    } on ConflictException catch (error) {
      final message = switch (error.code) {
        'INVOICE_CODE_REUSED' =>
          'Kode invoice sudah digunakan untuk transaksi lain. Silakan muat ulang atau buat pesanan baru.',
        'NO_ACTIVE_SHIFT' =>
          'Tidak ada shift kasir yang aktif. Buka shift terlebih dahulu.',
        _ => error.userMessage,
      };
      state = state.copyWith(
        isSubmitting: false,
        isOutcomeUnknown: false,
        pendingInvoiceCode: () => null,
        pendingOrderType: () => null,
        pendingPaymentMethod: () => null,
        pendingItems: () => null,
        submissionError: () => message,
      );
      return null;
    } on ValidationException catch (error) {
      final message = switch (error.code) {
        'PRODUCT_UNAVAILABLE' =>
          'Ada produk yang sudah tidak tersedia. Periksa keranjang Anda.',
        'INSUFFICIENT_STOCK' =>
          'Stok produk/bahan baku tidak mencukupi.',
        'INVALID_PRODUCT_OPTION' ||
        'REQUIRED_OPTION_MISSING' ||
        'OPTION_MAX_CHOICES_EXCEEDED' =>
          'Pilihan varian tidak valid. Periksa kembali item di keranjang.',
        'INVALID_INVOICE_DATE' ||
        'INVALID_INVOICE_EMPLOYEE_CODE' ||
        'INVALID_INVOICE_FORMAT' =>
          'Kode invoice tidak sesuai dengan shift/tanggal hari ini.',
        _ => error.userMessage,
      };
      state = state.copyWith(
        isSubmitting: false,
        isOutcomeUnknown: false,
        pendingInvoiceCode: () => null,
        pendingOrderType: () => null,
        pendingPaymentMethod: () => null,
        pendingItems: () => null,
        submissionError: () => message,
      );
      return null;
    } on AppException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        isOutcomeUnknown: false,
        submissionError: () => error.userMessage,
      );
      return null;
    }
  }
}

