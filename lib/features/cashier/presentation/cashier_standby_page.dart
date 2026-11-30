import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../employee/presentation/employee_design_components.dart';

class CashierStandbyPage extends StatelessWidget {
  const CashierStandbyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        EmployeeHeaderBody(
          header: EmployeePageHeading(
            title: 'Rest / Standby',
            eyebrow: 'Workspace Kasir',
            subtitle: 'Mode siaga sebelum shift kasir dibuka.',
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.onPrimary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: FaIcon(
                  FontAwesomeIcons.cashRegister,
                  size: 20,
                  color: colors.onPrimary,
                ),
              ),
            ),
            pill: const EmployeeHeaderPill(
              icon: FontAwesomeIcons.circleCheck,
              label: 'Kasir siaga',
            ),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmployeeSectionCard(
                title: 'Status kasir',
                icon: FontAwesomeIcons.cashRegister,
                highlighted: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EmployeeInsetBox(
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.softPrimary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: FaIcon(
                                FontAwesomeIcons.mugHot,
                                size: 18,
                                color: AppColors.brandBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.x4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mode Standby Aktif',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.x1),
                                Text(
                                  'Kasir siap. Aktifkan shift untuk melanjutkan.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
