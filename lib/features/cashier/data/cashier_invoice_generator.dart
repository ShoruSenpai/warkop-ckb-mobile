import 'dart:math';

/// Generates POS invoice codes matching Laravel's `StoreOrderRequest` contract:
/// `CKB-{employee_code}-{DD-MM-YY}-{6 RANDOM UPPERCASE ALPHANUMERIC}`.
abstract final class CashierInvoiceGenerator {
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  static String generate({
    required String employeeCode,
    DateTime? nowUtc,
    Random? random,
  }) {
    final normalizedCode = employeeCode.trim();
    if (normalizedCode.isEmpty) {
      throw ArgumentError.value(
        employeeCode,
        'employeeCode',
        'Employee code must not be empty',
      );
    }

    final jakartaNow = (nowUtc ?? DateTime.now().toUtc()).toUtc().add(
      const Duration(hours: 7),
    );
    final dd = jakartaNow.day.toString().padLeft(2, '0');
    final mm = jakartaNow.month.toString().padLeft(2, '0');
    final yy = (jakartaNow.year % 100).toString().padLeft(2, '0');

    final rng = random ?? Random.secure();
    final suffix = List<String>.generate(
      6,
      (_) => _alphabet[rng.nextInt(_alphabet.length)],
      growable: false,
    ).join();

    return 'CKB-$normalizedCode-$dd-$mm-$yy-$suffix';
  }
}

