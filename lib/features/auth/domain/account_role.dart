enum AccountRoleKind { employee, cashier, admin, owner, unsupported }

final class AccountRole {
  const AccountRole._({required this.serverValue, required this.kind});

  factory AccountRole.fromServerValue(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      throw const FormatException('User role is required.');
    }

    final kind = switch (normalized) {
      'employee' => AccountRoleKind.employee,
      'cashier' => AccountRoleKind.cashier,
      'admin' => AccountRoleKind.admin,
      'owner' => AccountRoleKind.owner,
      _ => AccountRoleKind.unsupported,
    };

    return AccountRole._(serverValue: normalized, kind: kind);
  }

  final String serverValue;
  final AccountRoleKind kind;

  bool get isSupported => kind != AccountRoleKind.unsupported;

  bool get canAccessMobileWorkspace =>
      kind == AccountRoleKind.employee || kind == AccountRoleKind.cashier;

  @override
  bool operator ==(Object other) =>
      other is AccountRole &&
      other.serverValue == serverValue &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(serverValue, kind);
}
