import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../app/navigation/workspace_shell.dart';
import '../../../app/responsive/device_classification.dart';
import '../../../app/responsive/responsive_builder.dart';
import '../../../app/responsive/responsive_container.dart';
import '../../../app/workspace/workspace_resolver.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import 'demo_chart_preview.dart';

class ResponsiveDesignPreviewPage extends StatelessWidget {
  const ResponsiveDesignPreviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final display = View.of(context).display;
    final orientationEligibility = DeviceClassifier.orientationEligibility(
      displaySize: display.size,
      devicePixelRatio: display.devicePixelRatio,
    );
    final windowSize = MediaQuery.sizeOf(context);
    final cashierConfiguration = (const WorkspaceResolver().resolveServerRole(
      'cashier',
    ) as ResolvedWorkspace).configuration;

    return ResponsiveBuilder(
      builder: (context, windowClass) => ResponsiveContainer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _PreviewSection(
              title: 'Preview responsive (debug)',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(switch (windowClass) {
                    WindowClass.compact => 'Layout compact',
                    WindowClass.medium => 'Layout medium',
                    WindowClass.expanded => 'Layout expanded',
                  }, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.x2),
                  Text(
                    'Window: ${windowSize.width.toStringAsFixed(0)} × '
                    '${windowSize.height.toStringAsFixed(0)} dp · '
                    '${MediaQuery.orientationOf(context).name}',
                  ),
                  Text(
                    'Orientasi perangkat: ${switch (orientationEligibility) {
                      OrientationEligibility.portraitOnly => 'portrait only',
                      OrientationEligibility.portraitAndLandscape => 'portrait dan landscape',
                    }}',
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: FaIcon(FontAwesomeIcons.userGroup),
                    title: Text('Employee-style shell aktif'),
                    subtitle: Text(
                      'Shell ini adalah container halaman preview. '
                      'Navigasi mengikuti ukuran window saat ini.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.x4),
            _PreviewSection(
              title: 'Cashier shell · DEMO',
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CashierViewportPreview(
                      key: const ValueKey('preview-cashier-compact'),
                      title: 'Compact · 393 dp',
                      width: 393,
                      configuration: cashierConfiguration,
                    ),
                    const SizedBox(width: AppSpacing.x4),
                    _CashierViewportPreview(
                      key: const ValueKey('preview-cashier-expanded'),
                      title: 'Expanded · 960 dp',
                      width: 960,
                      configuration: cashierConfiguration,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.x4),
            _PreviewSection(
              title: 'Global components',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Icon Font Awesome',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  const Wrap(
                    spacing: AppSpacing.x4,
                    runSpacing: AppSpacing.x3,
                    children: [
                      _IconSample(icon: FontAwesomeIcons.house, label: 'Home'),
                      _IconSample(
                        icon: FontAwesomeIcons.clipboardCheck,
                        label: 'Presensi',
                      ),
                      _IconSample(
                        icon: FontAwesomeIcons.cashRegister,
                        label: 'Kasir',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.x4),
                  const AppTextField(
                    label: 'Field demo',
                    hint: 'Komponen global',
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  AppButton(
                    label: 'Buka dialog demo',
                    icon: FontAwesomeIcons.commentDots,
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Komponen dialog'),
                        content: const Text('Dialog dari preview responsive.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Tutup'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  const Text('Chart DEMO · bukan data produksi'),
                  const SizedBox(height: AppSpacing.x2),
                  const DemoChartPreview(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CashierViewportPreview extends StatelessWidget {
  const _CashierViewportPreview({
    required this.title,
    required this.width,
    required this.configuration,
    super.key,
  });

  final String title;
  final double width;
  final WorkspaceConfiguration configuration;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: AppSpacing.x2),
        SizedBox(
          height: 440,
          child: CashierShell(
            configuration: configuration,
            mode: CashierShellMode.orderEntry,
            child: const Text('Menu sample DEMO'),
          ),
        ),
      ],
    ),
  );
}

class _PreviewSection extends StatelessWidget {
  const _PreviewSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.x3),
          child,
        ],
      ),
    ),
  );
}

class _IconSample extends StatelessWidget {
  const _IconSample({required this.icon, required this.label});

  final FaIconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      FaIcon(icon),
      const SizedBox(height: AppSpacing.x1),
      Text(label),
    ],
  );
}
