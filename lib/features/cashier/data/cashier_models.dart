final class StoreOperationStatus {
  const StoreOperationStatus({
    required this.isOpen,
    required this.operationalStatus,
    this.operationMode,
    this.reason,
    this.forceClosedUntil,
    this.openTime,
    this.closeTime,
    this.evaluatedAt,
  });

  factory StoreOperationStatus.fromJson(Map<String, Object?> json) {
    return StoreOperationStatus(
      isOpen: json['is_open'] == true,
      operationalStatus: _string(json['operational_status']) ?? 'unknown',
      operationMode: _string(json['operation_mode']),
      reason: _string(json['reason']),
      forceClosedUntil: _string(json['force_closed_until']),
      openTime: _string(json['open_time']),
      closeTime: _string(json['close_time']),
      evaluatedAt: _string(json['evaluated_at']),
    );
  }

  Map<String, Object?> toJson() => {
    'is_open': isOpen,
    'operational_status': operationalStatus,
    'operation_mode': operationMode,
    'reason': reason,
    'force_closed_until': forceClosedUntil,
    'open_time': openTime,
    'close_time': closeTime,
    'evaluated_at': evaluatedAt,
  };

  final bool isOpen;
  final String operationalStatus;
  final String? operationMode;
  final String? reason;
  final String? forceClosedUntil;
  final String? openTime;
  final String? closeTime;
  final String? evaluatedAt;
}

final class CashierScheduleOption {
  const CashierScheduleOption({
    required this.id,
    this.shiftName,
    this.scheduleDate,
    this.startTime,
    this.endTime,
  });

  factory CashierScheduleOption.fromJson(Map<String, Object?> json) {
    return CashierScheduleOption(
      id: _int(json['id']) ?? 0,
      shiftName: _string(json['shift_name']),
      scheduleDate: _string(json['schedule_date']),
      startTime: _string(json['start_time']),
      endTime: _string(json['end_time']),
    );
  }

  final int id;
  final String? shiftName;
  final String? scheduleDate;
  final String? startTime;
  final String? endTime;
}

final class CashierOperator {
  const CashierOperator({
    required this.id,
    this.employeeCode,
    this.fullName,
    this.position,
  });

  factory CashierOperator.fromJson(Map<String, Object?> json) {
    return CashierOperator(
      id: _int(json['id']) ?? 0,
      employeeCode: _string(json['employee_code']),
      fullName: _string(json['full_name']),
      position: _string(json['position']),
    );
  }

  final int id;
  final String? employeeCode;
  final String? fullName;
  final String? position;
}

final class CashierShift {
  const CashierShift({
    required this.id,
    required this.status,
    this.startTime,
    this.endTime,
    this.startingCash = 0,
    this.endingCash,
    this.totalSalesCash = 0,
    this.totalSalesQris = 0,
    this.totalSalesTransfer = 0,
    this.cashier,
    this.schedule,
  });

  factory CashierShift.fromJson(Map<String, Object?> json) {
    final cashierRaw = _asMap(json['cashier']);
    final scheduleRaw = _asMap(json['schedule']);
    return CashierShift(
      id: _int(json['id']) ?? 0,
      status: _string(json['status']) ?? 'open',
      startTime: _string(json['start_time']),
      endTime: _string(json['end_time']),
      startingCash: _int(json['starting_cash']) ?? 0,
      endingCash: _int(json['ending_cash']),
      totalSalesCash: _int(json['total_sales_cash']) ?? 0,
      totalSalesQris: _int(json['total_sales_qris']) ?? 0,
      totalSalesTransfer: _int(json['total_sales_transfer']) ?? 0,
      cashier: cashierRaw == null ? null : CashierOperator.fromJson(cashierRaw),
      schedule: scheduleRaw == null
          ? null
          : CashierScheduleOption.fromJson(scheduleRaw),
    );
  }

  final int id;
  final String status;
  final String? startTime;
  final String? endTime;
  final int startingCash;
  final int? endingCash;
  final int totalSalesCash;
  final int totalSalesQris;
  final int totalSalesTransfer;
  final CashierOperator? cashier;
  final CashierScheduleOption? schedule;
}

final class CashierShiftState {
  const CashierShiftState({required this.status, this.shift});

  factory CashierShiftState.fromJson(Map<String, Object?> json) {
    final shiftRaw = _asMap(json['shift']);
    return CashierShiftState(
      status:
          _string(json['status']) ?? (shiftRaw == null ? 'standby' : 'active'),
      shift: shiftRaw == null ? null : CashierShift.fromJson(shiftRaw),
    );
  }

  final String status;
  final CashierShift? shift;

  bool get isActive => status == 'active' && shift != null;
}

final class CashierAmbiguousScheduleException implements Exception {
  const CashierAmbiguousScheduleException({required this.schedules});

  final List<CashierScheduleOption> schedules;

  String get userMessage =>
      'Terdapat beberapa jadwal hari ini. Pilih jadwal yang akan digunakan.';
}

final class CashierRateLimitException implements Exception {
  const CashierRateLimitException({this.code, this.retryAfter});

  final String? code;
  final int? retryAfter;

  String get userMessage => retryAfter != null
      ? 'Terlalu banyak percobaan. Coba lagi dalam $retryAfter detik.'
      : 'Terlalu banyak percobaan. Silakan coba lagi sebentar.';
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
