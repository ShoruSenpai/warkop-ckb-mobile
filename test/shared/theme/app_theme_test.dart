import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warkop_ckb_mobile/shared/theme/app_colors.dart';
import 'package:warkop_ckb_mobile/shared/theme/app_theme.dart';

void main() {
  test('light theme uses the supplied Warkop Cak Kebo palette', () {
    final theme = AppTheme.light;

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, const Color(0xFF003EB2));
    expect(theme.colorScheme.secondary, const Color(0xFF4C5C91));
    expect(theme.colorScheme.tertiary, const Color(0xFF842B00));
    expect(theme.colorScheme.error, const Color(0xFFBA1A1A));
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF4F6FB));
    expect(theme.colorScheme.surface, const Color(0xFFF4F6FB));
    expect(theme.colorScheme.primaryContainer, AppColors.brandBlue);
    expect(theme.navigationBarTheme.indicatorColor, AppColors.brandBlue);
    expect(theme.navigationRailTheme.indicatorColor, AppColors.brandBlue);
    expect(AppColors.brandBlueDeep, const Color(0xFF123BA8));
    expect(AppColors.statusLive, const Color(0xFF22C55E));
    expect(AppColors.statusSuccess, const Color(0xFF16A34A));
    expect(AppColors.badgeAlert, const Color(0xFFEF4444));
  });
}
