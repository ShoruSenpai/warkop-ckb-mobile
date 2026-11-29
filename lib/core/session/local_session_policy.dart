import 'package:flutter_riverpod/flutter_riverpod.dart';

const employeeLocalSessionWindow = Duration(minutes: 1440);

final sessionClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

class LocalSessionPolicy {
  const LocalSessionPolicy();

  bool isExpired({
    required String role,
    required DateTime? loginAt,
    required DateTime now,
  }) {
    switch (role) {
      case 'employee':
        if (loginAt == null) return true;
        final currentTime = now.toUtc();
        final sessionStart = loginAt.toUtc();
        if (sessionStart.isAfter(currentTime)) return true;
        return currentTime.difference(sessionStart) >=
            employeeLocalSessionWindow;
      case 'cashier':
        return false;
      default:
        return true;
    }
  }
}
