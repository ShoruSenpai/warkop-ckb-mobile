import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';

class EmployeeCachedDataNotice extends StatelessWidget {
  const EmployeeCachedDataNotice({required this.cachedAt, super.key});

  final DateTime cachedAt;

  @override
  Widget build(BuildContext context) {
    final jakarta = cachedAt.toUtc().add(const Duration(hours: 7));
    final date =
        '${jakarta.day.toString().padLeft(2, '0')}/'
        '${jakarta.month.toString().padLeft(2, '0')}/${jakarta.year}';
    final time =
        '${jakarta.hour.toString().padLeft(2, '0')}:'
        '${jakarta.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x3,
        vertical: AppSpacing.x2,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: FaIcon(FontAwesomeIcons.cloudArrowDown, size: 14),
          ),
          const SizedBox(width: AppSpacing.x2),
          Expanded(
            child: Text(
              'Data tersimpan offline | $date $time WIB. '
              'Validitas token server belum dapat diverifikasi.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
