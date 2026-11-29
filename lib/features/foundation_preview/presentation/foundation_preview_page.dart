import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../app/responsive/breakpoints.dart';
import '../../../app/responsive/device_classification.dart';
import '../../../app/responsive/responsive_builder.dart';
import '../../../app/responsive/responsive_container.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/theme_mode_controller.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_text_field.dart';
import 'demo_chart_preview.dart';

class FoundationPreviewPage extends ConsumerWidget {
  const FoundationPreviewPage({
    this.sectionTitle = 'Preview komponen',
    this.showComponentPreview = false,
    super.key,
  });

  final String sectionTitle;
  final bool showComponentPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ResponsiveBuilder(
      builder: (context, windowClass) => ResponsiveContainer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useSideBySide =
                windowClass == WindowClass.expanded &&
                constraints.maxWidth >= AppBreakpoints.wideContent;

            return ListView(
              padding: EdgeInsets.zero,
              children: [
                _PreviewHeader(windowClass: windowClass),
                const SizedBox(height: AppSpacing.x6),
                if (showComponentPreview)
                  _PreviewBody(useSideBySide: useSideBySide)
                else
                  _PlaceholderBody(sectionTitle: sectionTitle),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PreviewHeader extends ConsumerWidget {
  const _PreviewHeader({required this.windowClass});

  final WindowClass windowClass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.x6),
      decoration: BoxDecoration(
        color: AppColors.cobalt,
        borderRadius: BorderRadius.circular(AppRadius.feature),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'WARKOP CAK KEBO  /  PREVIEW SEMENTARA',
                  style: textTheme.labelLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: Theme.of(context).brightness == Brightness.light
                    ? 'Aktifkan tema gelap'
                    : 'Aktifkan tema terang',
                onPressed: ref.read(themeModeProvider.notifier).toggle,
                icon: FaIcon(
                  Theme.of(context).brightness == Brightness.light
                      ? FontAwesomeIcons.moon
                      : FontAwesomeIcons.sun,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.cobalt,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.x4),
          Text(
            'Fondasi aplikasi',
            style: textTheme.displaySmall?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.x2),
          Text(
            'Pratinjau tema, komponen bersama, dan layout responsive.',
            style: textTheme.bodyLarge?.copyWith(
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: AppSpacing.x4),
          Text(switch (windowClass) {
            WindowClass.compact => 'Layout compact',
            WindowClass.medium => 'Layout medium',
            WindowClass.expanded => 'Layout expanded',
          }, style: textTheme.labelLarge?.copyWith(color: Colors.white)),
        ],
      ),
    );
  }
}

class _PreviewBody extends StatelessWidget {
  const _PreviewBody({required this.useSideBySide});

  final bool useSideBySide;

  @override
  Widget build(BuildContext context) {
    final statusCard = _StatusCard();
    final componentCard = _ComponentCard();

    if (useSideBySide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: statusCard),
          const SizedBox(width: AppSpacing.x4),
          Expanded(flex: 6, child: componentCard),
        ],
      );
    }

    return Column(
      children: [
        statusCard,
        const SizedBox(height: AppSpacing.x4),
        componentCard,
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fondasi aktif',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.x2),
            const Text(
              'Riverpod dan GoRouter sudah dipasang. Workspace bisnis belum '
              'dibangun pada tahap ini.',
            ),
            const SizedBox(height: AppSpacing.x5),
            const AppEmptyState(
              title: 'Belum ada data fitur',
              message:
                  'Ini adalah status kosong untuk menguji komponen global.',
            ),
          ],
        ),
      ),
    );
  }
}

class _ComponentCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Komponen bersama',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.x4),
            const AppTextField(
              label: 'Contoh input',
              hint: 'Label tetap terlihat saat field kosong',
            ),
            const SizedBox(height: AppSpacing.x4),
            AppButton(
              label: 'Lihat dialog contoh',
              icon: FontAwesomeIcons.commentDots,
              onPressed: () => AppDialog.show(
                context: context,
                title: 'Komponen dialog',
                message: 'Dialog global terbuka dari halaman preview.',
              ),
            ),
            const SizedBox(height: AppSpacing.x3),
            const DemoChartPreview(),
            const SizedBox(height: AppSpacing.x4),
            const Text('Warna utama'),
            const SizedBox(height: AppSpacing.x2),
            const Wrap(
              spacing: AppSpacing.x2,
              runSpacing: AppSpacing.x2,
              children: [
                _ColorSwatch(color: AppColors.cobalt, label: 'Cobalt'),
                _ColorSwatch(color: AppColors.ink, label: 'Ink'),
                _ColorSwatch(color: AppColors.canvas, label: 'Canvas'),
                _ColorSwatch(color: AppColors.accent, label: 'Aksen'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: AppColors.line),
          ),
        ),
        const SizedBox(width: AppSpacing.x1),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _PlaceholderBody extends StatelessWidget {
  const _PlaceholderBody({required this.sectionTitle});

  final String sectionTitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(sectionTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.x2),
            const Text(
              'Item ini hanya membuktikan perpindahan route dan navigasi '
              'workspace. Halaman bisnis dikerjakan pada tahap berikutnya.',
            ),
          ],
        ),
      ),
    );
  }
}
