import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../data/cashier_pos_models.dart';
import 'cashier_currency_formatter.dart';
import 'cashier_pos_controller.dart';

Future<List<CashierOptionValue>?> showCashierVariantDialog(
  BuildContext context, {
  required CashierProduct product,
  List<CashierOptionValue> initialSelection = const [],
}) {
  return showDialog<List<CashierOptionValue>>(
    context: context,
    builder: (_) => _CashierVariantDialog(
      product: product,
      initialSelection: initialSelection,
    ),
  );
}

class _CashierVariantDialog extends StatefulWidget {
  const _CashierVariantDialog({
    required this.product,
    required this.initialSelection,
  });

  final CashierProduct product;
  final List<CashierOptionValue> initialSelection;

  @override
  State<_CashierVariantDialog> createState() => _CashierVariantDialogState();
}

class _CashierVariantDialogState extends State<_CashierVariantDialog> {
  late final Map<int, List<CashierOptionValue>> _selectedByGroup;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedByGroup = {};
    final initialIds = widget.initialSelection.map((e) => e.id).toSet();
    for (final group in widget.product.optionGroups) {
      final matched = group.values
          .where((v) => initialIds.contains(v.id))
          .toList();
      if (matched.isNotEmpty) {
        _selectedByGroup[group.id] = matched;
      }
    }
  }

  void _toggleOption(CashierOptionGroup group, CashierOptionValue value) {
    setState(() {
      _error = null;
      final current = List<CashierOptionValue>.from(
        _selectedByGroup[group.id] ?? const [],
      );
      final alreadySelected = current.any((v) => v.id == value.id);

      if (group.maxChoices <= 1) {
        if (alreadySelected && !group.isRequired) {
          _selectedByGroup[group.id] = [];
        } else {
          _selectedByGroup[group.id] = [value];
        }
        return;
      }

      if (alreadySelected) {
        current.removeWhere((v) => v.id == value.id);
      } else {
        if (current.length >= group.maxChoices) {
          _error =
              "Pilihan pada '${group.groupName}' maksimal ${group.maxChoices}.";
          return;
        }
        current.add(value);
      }
      _selectedByGroup[group.id] = current;
    });
  }

  void _confirm() {
    final validationError = CashierPosController.validateVariantSelection(
      widget.product,
      _selectedByGroup,
    );
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    final flattened = <CashierOptionValue>[
      for (final group in widget.product.optionGroups)
        ...?_selectedByGroup[group.id],
    ];
    Navigator.of(context).pop(flattened);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final extraTotal = _selectedByGroup.values
        .expand((list) => list)
        .fold<int>(0, (sum, v) => sum + v.extraPrice);
    final estimatedUnit = widget.product.basePrice + extraTotal;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x5,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.feature),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.product.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Estimasi harga: ${formatRupiah(estimatedUnit)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.brandBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.x3),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.x3),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.x3),
              ],
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: widget.product.optionGroups.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.x4),
                  itemBuilder: (context, index) {
                    final group = widget.product.optionGroups[index];
                    final selected = _selectedByGroup[group.id] ?? const [];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                group.groupName,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              group.isRequired
                                  ? 'Wajib · Maks ${group.maxChoices}'
                                  : 'Opsional · Maks ${group.maxChoices}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: group.isRequired
                                    ? colors.error
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.x2),
                        Wrap(
                          spacing: AppSpacing.x2,
                          runSpacing: AppSpacing.x2,
                          children: [
                            for (final val in group.values)
                              FilterChip(
                                selected: selected.any((s) => s.id == val.id),
                                label: Text(
                                  val.extraPrice > 0
                                      ? '${val.optionName} (+${formatRupiah(val.extraPrice)})'
                                      : val.optionName,
                                ),
                                onSelected: (_) => _toggleOption(group, val),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x3),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _confirm,
                      icon: const FaIcon(AppIcons.plus, size: 13),
                      label: const Text('Simpan Varian'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

