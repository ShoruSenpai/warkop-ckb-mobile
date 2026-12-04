enum CashierOrderType {
  dinein('dinein', 'Dine In'),
  takeaway('takeaway', 'Take Away');

  const CashierOrderType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static CashierOrderType? fromApi(String? value) => switch (value) {
    'dinein' => CashierOrderType.dinein,
    'takeaway' => CashierOrderType.takeaway,
    _ => null,
  };
}

enum CashierPaymentMethod {
  cash('cash', 'Cash'),
  qris('qris', 'QRIS');

  const CashierPaymentMethod(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static CashierPaymentMethod? fromApi(String? value) => switch (value) {
    'cash' => CashierPaymentMethod.cash,
    'qris' => CashierPaymentMethod.qris,
    _ => null,
  };
}

final class CashierCategory {
  const CashierCategory({required this.id, required this.name});

  factory CashierCategory.fromJson(Map<String, Object?> json) {
    return CashierCategory(
      id: _int(json['id']) ?? 0,
      name: _string(json['name']) ?? '',
    );
  }

  final int id;
  final String name;
}

final class CashierOptionValue {
  const CashierOptionValue({
    required this.id,
    required this.optionName,
    required this.extraPrice,
  });

  factory CashierOptionValue.fromJson(Map<String, Object?> json) {
    return CashierOptionValue(
      id: _int(json['id']) ?? 0,
      optionName: _string(json['option_name']) ?? '',
      extraPrice: _int(json['extra_price']) ?? 0,
    );
  }

  final int id;
  final String optionName;
  final int extraPrice;
}

final class CashierOptionGroup {
  const CashierOptionGroup({
    required this.id,
    required this.groupName,
    required this.isRequired,
    required this.maxChoices,
    required this.values,
  });

  factory CashierOptionGroup.fromJson(Map<String, Object?> json) {
    final rawValues = json['values'];
    final values = rawValues is List
        ? rawValues
              .whereType<Map>()
              .map(
                (v) =>
                    CashierOptionValue.fromJson(Map<String, Object?>.from(v)),
              )
              .toList(growable: false)
        : const <CashierOptionValue>[];

    return CashierOptionGroup(
      id: _int(json['id']) ?? 0,
      groupName: _string(json['group_name']) ?? '',
      isRequired: json['is_required'] == true,
      maxChoices: _int(json['max_choices']) ?? 1,
      values: values,
    );
  }

  final int id;
  final String groupName;
  final bool isRequired;
  final int maxChoices;
  final List<CashierOptionValue> values;
}

final class CashierProduct {
  const CashierProduct({
    required this.id,
    this.categoryId,
    this.category,
    required this.name,
    this.description,
    required this.basePrice,
    this.baseUnit = 'pcs',
    this.stock,
    this.stockType = 'untracked',
    this.imageUrl,
    this.isRecommended = false,
    this.status = 'available',
    required this.isOrderable,
    this.optionGroups = const [],
  });

  factory CashierProduct.fromJson(Map<String, Object?> json) {
    final categoryRaw = _asMap(json['category']);
    final groupsRaw = json['option_groups'];
    final groups = groupsRaw is List
        ? groupsRaw
              .whereType<Map>()
              .map(
                (g) =>
                    CashierOptionGroup.fromJson(Map<String, Object?>.from(g)),
              )
              .toList(growable: false)
        : const <CashierOptionGroup>[];

    return CashierProduct(
      id: _int(json['id']) ?? 0,
      categoryId: _int(json['category_id']),
      category: categoryRaw == null
          ? null
          : CashierCategory.fromJson(categoryRaw),
      name: _string(json['name']) ?? '',
      description: _string(json['description']),
      basePrice: _int(json['base_price']) ?? 0,
      baseUnit: _string(json['base_unit']) ?? 'pcs',
      stock: _int(json['stock']),
      stockType: _string(json['stock_type']) ?? 'untracked',
      imageUrl: _string(json['image_url']),
      isRecommended: json['is_recommended'] == true,
      status: _string(json['status']) ?? 'available',
      isOrderable: json['is_orderable'] == true,
      optionGroups: groups,
    );
  }

  final int id;
  final int? categoryId;
  final CashierCategory? category;
  final String name;
  final String? description;
  final int basePrice;
  final String baseUnit;
  final int? stock;
  final String stockType;
  final String? imageUrl;
  final bool isRecommended;
  final String status;
  final bool isOrderable;
  final List<CashierOptionGroup> optionGroups;

  bool get hasOptions => optionGroups.isNotEmpty;
}

final class CashierOrderRequestItem {
  const CashierOrderRequestItem({
    required this.productId,
    required this.quantity,
    this.optionValueIds = const [],
  });

  final int productId;
  final int quantity;
  final List<int> optionValueIds;

  Map<String, Object?> toJson() => {
    'product_id': productId,
    'quantity': quantity,
    'option_value_ids': List<int>.from(optionValueIds)..sort(),
  };
}

final class CashierOrderItemOption {
  const CashierOrderItemOption({
    this.optionValueId,
    required this.optionGroupNameSnapshot,
    required this.optionNameSnapshot,
    required this.extraPriceSnapshot,
  });

  factory CashierOrderItemOption.fromJson(Map<String, Object?> json) {
    return CashierOrderItemOption(
      optionValueId: _int(json['option_value_id']),
      optionGroupNameSnapshot:
          _string(json['option_group_name_snapshot']) ?? '',
      optionNameSnapshot: _string(json['option_name_snapshot']) ?? '',
      extraPriceSnapshot: _int(json['extra_price_snapshot']) ?? 0,
    );
  }

  final int? optionValueId;
  final String optionGroupNameSnapshot;
  final String optionNameSnapshot;
  final int extraPriceSnapshot;
}

final class CashierOrderItem {
  const CashierOrderItem({
    required this.id,
    this.productId,
    required this.productNameSnapshot,
    this.variantSummarySnapshot,
    required this.quantity,
    required this.unitPrice,
    required this.optionPrice,
    required this.subtotal,
    required this.discountAmount,
    required this.finalSubtotal,
    this.options = const [],
  });

  factory CashierOrderItem.fromJson(Map<String, Object?> json) {
    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions
              .whereType<Map>()
              .map(
                (o) => CashierOrderItemOption.fromJson(
                  Map<String, Object?>.from(o),
                ),
              )
              .toList(growable: false)
        : const <CashierOrderItemOption>[];

    return CashierOrderItem(
      id: _int(json['id']) ?? 0,
      productId: _int(json['product_id']),
      productNameSnapshot: _string(json['product_name_snapshot']) ?? '',
      variantSummarySnapshot: _string(json['variant_summary_snapshot']),
      quantity: _int(json['quantity']) ?? 0,
      unitPrice: _int(json['unit_price']) ?? 0,
      optionPrice: _int(json['option_price']) ?? 0,
      subtotal: _int(json['subtotal']) ?? 0,
      discountAmount: _int(json['discount_amount']) ?? 0,
      finalSubtotal: _int(json['final_subtotal']) ?? 0,
      options: options,
    );
  }

  final int id;
  final int? productId;
  final String productNameSnapshot;
  final String? variantSummarySnapshot;
  final int quantity;
  final int unitPrice;
  final int optionPrice;
  final int subtotal;
  final int discountAmount;
  final int finalSubtotal;
  final List<CashierOrderItemOption> options;
}

final class CashierOrder {
  const CashierOrder({
    required this.id,
    required this.invoiceCode,
    required this.cashierShiftId,
    this.cashierId,
    required this.cashierNameSnapshot,
    required this.storeNameSnapshot,
    required this.status,
    required this.orderType,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.grossAmount,
    required this.discountAmount,
    required this.finalAmount,
    this.transactionTime,
    this.paidAt,
    this.receiptIssuedAt,
    this.items = const [],
  });

  factory CashierOrder.fromJson(Map<String, Object?> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (i) => CashierOrderItem.fromJson(Map<String, Object?>.from(i)),
              )
              .toList(growable: false)
        : const <CashierOrderItem>[];

    return CashierOrder(
      id: _int(json['id']) ?? 0,
      invoiceCode: _string(json['invoice_code']) ?? '',
      cashierShiftId: _int(json['cashier_shift_id']) ?? 0,
      cashierId: _int(json['cashier_id']),
      cashierNameSnapshot: _string(json['cashier_name_snapshot']) ?? '',
      storeNameSnapshot: _string(json['store_name_snapshot']) ?? '',
      status: _string(json['status']) ?? '',
      orderType: _string(json['order_type']) ?? '',
      paymentMethod: _string(json['payment_method']) ?? '',
      paymentStatus: _string(json['payment_status']) ?? '',
      grossAmount: _int(json['gross_amount']) ?? 0,
      discountAmount: _int(json['discount_amount']) ?? 0,
      finalAmount: _int(json['final_amount']) ?? 0,
      transactionTime: _string(json['transaction_time']),
      paidAt: _string(json['paid_at']),
      receiptIssuedAt: _string(json['receipt_issued_at']),
      items: items,
    );
  }

  final int id;
  final String invoiceCode;
  final int cashierShiftId;
  final int? cashierId;
  final String cashierNameSnapshot;
  final String storeNameSnapshot;
  final String status;
  final String orderType;
  final String paymentMethod;
  final String paymentStatus;
  final int grossAmount;
  final int discountAmount;
  final int finalAmount;
  final String? transactionTime;
  final String? paidAt;
  final String? receiptIssuedAt;
  final List<CashierOrderItem> items;
}

final class CashierOrderSubmissionResult {
  const CashierOrderSubmissionResult({
    required this.order,
    required this.replayed,
  });

  final CashierOrder order;
  final bool replayed;
}

final class CashierOrderPage {
  const CashierOrderPage({
    required this.data,
    required this.currentPage,
    required this.perPage,
    required this.total,
    required this.lastPage,
    required this.hasMore,
  });

  factory CashierOrderPage.fromJson(Map<String, Object?> envelope) {
    final rawList = envelope['data'];
    final items = rawList is List
        ? rawList
              .whereType<Map>()
              .map((o) => CashierOrder.fromJson(Map<String, Object?>.from(o)))
              .toList(growable: false)
        : const <CashierOrder>[];
    final meta = _asMap(envelope['meta']) ?? const <String, Object?>{};
    return CashierOrderPage(
      data: items,
      currentPage: _int(meta['current_page']) ?? 1,
      perPage: _int(meta['per_page']) ?? 15,
      total: _int(meta['total']) ?? items.length,
      lastPage: _int(meta['last_page']) ?? 1,
      hasMore: meta['has_more'] == true,
    );
  }

  final List<CashierOrder> data;
  final int currentPage;
  final int perPage;
  final int total;
  final int lastPage;
  final bool hasMore;
}

String? _string(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

int? _int(Object? value) => switch (value) {
  int v => v,
  num v => v.toInt(),
  String v => int.tryParse(v),
  _ => null,
};

Map<String, Object?>? _asMap(Object? value) {
  if (value is Map && value.keys.every((k) => k is String)) {
    return Map<String, Object?>.from(value);
  }
  return null;
}

