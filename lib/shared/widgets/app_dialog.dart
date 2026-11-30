import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

abstract final class AppDialog {
  static Future<void> show({
    required BuildContext context,
    required String title,
    required String message,
    String actionLabel = 'Tutup',
    FaIconData icon = FontAwesomeIcons.circleInfo,
    bool barrierDismissible = true,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (dialogContext) => _AppReferenceDialog(
        title: title,
        message: message,
        icon: icon,
        confirmLabel: actionLabel,
        onConfirm: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  static Future<bool?> confirm({
    required BuildContext context,
    required String title,
    required String message,
    String cancelLabel = 'Batal',
    String confirmLabel = 'Lanjutkan',
    FaIconData icon = FontAwesomeIcons.listCheck,
    bool isDestructive = false,
    bool barrierDismissible = true,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (dialogContext) => _AppReferenceDialog(
        title: title,
        message: message,
        icon: icon,
        cancelLabel: cancelLabel,
        confirmLabel: confirmLabel,
        isDestructive: isDestructive,
        onCancel: () => Navigator.of(dialogContext).pop(false),
        onConfirm: () => Navigator.of(dialogContext).pop(true),
      ),
    );
  }
}

class _AppReferenceDialog extends StatelessWidget {
  const _AppReferenceDialog({
    required this.title,
    required this.message,
    required this.icon,
    required this.confirmLabel,
    required this.onConfirm,
    this.cancelLabel,
    this.onCancel,
    this.isDestructive = false,
  });

  final String title;
  final String message;
  final FaIconData icon;
  final String? cancelLabel;
  final String confirmLabel;
  final VoidCallback? onCancel;
  final VoidCallback onConfirm;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final badgeBackground = isDestructive
        ? colors.error.withValues(alpha: 0.12)
        : AppColors.softPrimary;
    final badgeForeground = isDestructive ? colors.error : AppColors.brandBlue;
    final confirmBackground =
        isDestructive ? colors.error : AppColors.brandBlue;
    final confirmForeground =
        isDestructive ? colors.onError : colors.onPrimary;

    return Dialog(
      backgroundColor: colors.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shadowColor: AppColors.ink.withValues(alpha: 0.16),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x6,
        vertical: AppSpacing.x6,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x6,
            AppSpacing.x6 + AppSpacing.x1,
            AppSpacing.x6,
            AppSpacing.x6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: badgeBackground,
                  ),
                  child: Center(
                    child: FaIcon(icon, size: 22, color: badgeForeground),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.x2),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppSpacing.x6),
              if (cancelLabel != null && onCancel != null)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: onCancel,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.softPrimary,
                          foregroundColor: AppColors.brandBlue,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          cancelLabel!,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppColors.brandBlue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.x3),
                    Expanded(
                      child: FilledButton(
                        onPressed: onConfirm,
                        style: FilledButton.styleFrom(
                          backgroundColor: confirmBackground,
                          foregroundColor: confirmForeground,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          confirmLabel,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: confirmForeground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                FilledButton(
                  onPressed: onConfirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: confirmBackground,
                    foregroundColor: confirmForeground,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    confirmLabel,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: confirmForeground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
