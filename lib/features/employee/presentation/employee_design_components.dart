import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../app/responsive/breakpoints.dart';
import '../../../app/responsive/device_classification.dart';
import '../../../app/responsive/responsive_builder.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';

class EmployeePageHeading extends StatelessWidget {
  const EmployeePageHeading({
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.leading,
    this.trailing,
    this.pill,
    this.centered = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? leading;
  final Widget? trailing;
  final Widget? pill;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (centered) ...[
          if (leading != null) ...[
            leading!,
            const SizedBox(height: AppSpacing.x3),
          ],
          _headingText(theme, colors, true),
          if (pill != null) ...[
            const SizedBox(height: AppSpacing.x3),
            pill!,
          ],
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppSpacing.x3),
              ],
              Expanded(child: _headingText(theme, colors, false)),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.x3),
                trailing!,
              ],
            ],
          ),
          if (pill != null) ...[
            const SizedBox(height: AppSpacing.x3),
            pill!,
          ],
        ],
      ],
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        bottom: Radius.circular(AppRadius.feature),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.brandBlue, AppColors.brandBlueDeep],
                ),
              ),
            ),
          ),
          Positioned(
            left: -42,
            top: -54,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.onPrimary.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            right: -28,
            bottom: -44,
            child: Container(
              width: 156,
              height: 156,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.onPrimary.withValues(alpha: 0.06),
              ),
            ),
          ),
          ResponsiveBuilder(
            builder: (context, windowClass) {
              final horizontalPadding = switch (windowClass) {
                WindowClass.compact => AppSpacing.x4,
                WindowClass.medium => AppSpacing.x6,
                WindowClass.expanded => AppSpacing.x8,
              };
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppBreakpoints.maximumContent,
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      MediaQuery.paddingOf(context).top + AppSpacing.x5,
                      horizontalPadding,
                      AppSpacing.x10 + AppSpacing.x6,
                    ),
                    child: content,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _headingText(ThemeData theme, ColorScheme colors, bool centered) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          if (eyebrow != null) ...[
            Text(
              eyebrow!,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onPrimaryContainer.withValues(alpha: 0.85),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: AppSpacing.x1),
          ],
          Text(
            title,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colors.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.x1),
            Text(
              subtitle!,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onPrimaryContainer.withValues(alpha: 0.88),
              ),
            ),
          ],
        ],
      );
}

class EmployeeHeaderBody extends StatelessWidget {
  const EmployeeHeaderBody({
    required this.header,
    required this.body,
    super.key,
  });

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Transform.translate(
          offset: const Offset(0, -12),
          child: ResponsiveBuilder(
            builder: (context, windowClass) {
              final horizontalPadding = switch (windowClass) {
                WindowClass.compact => AppSpacing.x4,
                WindowClass.medium => AppSpacing.x6,
                WindowClass.expanded => AppSpacing.x8,
              };
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppBreakpoints.maximumContent,
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      0,
                      horizontalPadding,
                      AppSpacing.x6,
                    ),
                    child: body,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class EmployeeHeaderPill extends StatelessWidget {
  const EmployeeHeaderPill({
    required this.label,
    this.icon,
    super.key,
  });

  final String label;
  final FaIconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x3,
        vertical: AppSpacing.x1 + 2,
      ),
      decoration: BoxDecoration(
        color: colors.onPrimary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            FaIcon(icon, size: 12, color: colors.onPrimary),
            const SizedBox(width: AppSpacing.x2),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmployeeSectionCard extends StatelessWidget {
  const EmployeeSectionCard({
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
    this.highlighted = false,
    this.accentColor,
    super.key,
  });

  final String title;
  final Widget child;
  final FaIconData? icon;
  final Widget? trailing;
  final bool highlighted;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final resolvedAccent = accentColor ?? colors.primary;
    final resolvedBadgeBg = accentColor != null
        ? resolvedAccent.withValues(alpha: 0.14)
        : colors.secondaryContainer;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: highlighted
              ? resolvedAccent.withValues(alpha: 0.24)
              : AppColors.line,
          width: highlighted ? 1.25 : 1.1,
        ),
        boxShadow: highlighted
            ? [
                BoxShadow(
                  color: resolvedAccent.withValues(alpha: 0.14),
                  blurRadius: 28,
                  spreadRadius: 1,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.07),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: resolvedBadgeBg,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: FaIcon(
                          icon,
                          size: 16,
                          color: resolvedAccent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x3),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                      letterSpacing: 0.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: AppSpacing.x5),
            child,
          ],
        ),
      ),
    );
  }
}

class EmployeeInsetBox extends StatelessWidget {
  const EmployeeInsetBox({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.x4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class EmployeeStatusBadge extends StatelessWidget {
  const EmployeeStatusBadge({required this.status, super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Status $status',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x3,
          vertical: AppSpacing.x1 + 2,
        ),
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          status,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: colors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class EmployeeAvatar extends StatelessWidget {
  const EmployeeAvatar({
    required this.name,
    this.radius = 30,
    this.inverse = false,
    super.key,
  });

  final String? name;
  final double radius;
  final bool inverse;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final initials = _initials(name);
    final background = inverse
        ? colors.secondaryContainer
        : colors.secondaryContainer;
    final foreground = colors.primary;
    return Tooltip(
      message: initials == null
          ? 'Nama pegawai belum tersedia'
          : 'Inisial $initials',
      child: inverse
          ? Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.onPrimary,
              ),
              child: _avatarCircle(
                radius: radius - 3,
                background: background,
                foreground: foreground,
                initials: initials,
                context: context,
              ),
            )
          : _avatarCircle(
              radius: radius,
              background: background,
              foreground: foreground,
              initials: initials,
              context: context,
            ),
    );
  }

  Widget _avatarCircle({
    required double radius,
    required Color background,
    required Color foreground,
    required String? initials,
    required BuildContext context,
  }) => CircleAvatar(
    radius: radius,
    backgroundColor: background,
    foregroundColor: foreground,
    child: initials == null
        ? FaIcon(FontAwesomeIcons.user, size: radius * 0.65)
        : Text(
            initials,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: radius * 0.65,
            ),
          ),
  );

  String? _initials(String? value) {
    final parts = value
        ?.trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts == null || parts.isEmpty) return null;
    return parts
        .take(2)
        .map((part) => part.substring(0, 1).toUpperCase())
        .join();
  }
}

class EmployeeInfoField extends StatelessWidget {
  const EmployeeInfoField({
    required this.label,
    required this.value,
    super.key,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.x1),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Computes a human-readable Indonesian relative day label (`Hari ini`,
/// `Kemarin`, `N hari lalu`) from an ISO `yyyy-MM-dd` attendance date string,
/// evaluated in `Asia/Jakarta` (UTC+7).
String? formatRelativeAttendanceDay(
  String? attendanceDate, {
  DateTime? nowUtc,
}) {
  if (attendanceDate == null) return null;
  final parts = attendanceDate.trim().split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;

  final jakartaNow = (nowUtc ?? DateTime.now().toUtc()).toUtc().add(
    const Duration(hours: 7),
  );
  final todayDate = DateTime.utc(
    jakartaNow.year,
    jakartaNow.month,
    jakartaNow.day,
  );
  final targetDate = DateTime.utc(year, month, day);
  final diffDays = todayDate.difference(targetDate).inDays;

  if (diffDays == 0) return 'Hari ini';
  if (diffDays == 1) return 'Kemarin';
  if (diffDays > 1) return '$diffDays hari lalu';
  return null;
}

class EmployeeRelativeDayBadge extends StatelessWidget {
  const EmployeeRelativeDayBadge({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (label) {
      'Hari ini' => (
        AppColors.statusLive.withValues(alpha: 0.14),
        AppColors.statusSuccess,
      ),
      'Besok' => (const Color(0xFFE0F2FE), const Color(0xFF0369A1)),
      'Kemarin' => (AppColors.softPrimary, AppColors.brandBlue),
      _ => (const Color(0xFFFEF3C7), const Color(0xFFB45309)),
    };

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x3,
          vertical: AppSpacing.x1 + 2,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: fg.withValues(alpha: 0.28)),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
