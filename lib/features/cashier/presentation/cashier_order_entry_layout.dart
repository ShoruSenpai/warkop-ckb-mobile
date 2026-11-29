import 'package:flutter/material.dart';

import '../../../app/responsive/adaptive_layout.dart';
import '../../../app/responsive/device_classification.dart';
import '../../../app/responsive/responsive_builder.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';

class CashierOrderEntryLayout extends StatefulWidget {
  const CashierOrderEntryLayout({required this.menuContent, super.key});

  final Widget menuContent;

  @override
  State<CashierOrderEntryLayout> createState() =>
      _CashierOrderEntryLayoutState();
}

class _CashierOrderEntryLayoutState extends State<CashierOrderEntryLayout> {
  final _menuContentKey = GlobalKey(debugLabel: 'cashier-menu-content');

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      builder: (context, windowClass) {
        final keyedMenuContent = KeyedSubtree(
          key: _menuContentKey,
          child: widget.menuContent,
        );
        return windowClass == WindowClass.expanded
            ? _ExpandedCashierLayout(menuContent: keyedMenuContent)
            : _CompactCashierLayout(menuContent: keyedMenuContent);
      },
    );
  }
}

class _CompactCashierLayout extends StatelessWidget {
  const _CompactCashierLayout({required this.menuContent});

  final Widget menuContent;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('cashier-compact-pos'),
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x4,
            AppSpacing.x4,
            AppSpacing.x4,
            132,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _DemoPanel(
                title: 'Kategori · DEMO',
                description: 'Area navigasi kategori.',
              ),
              const SizedBox(height: AppSpacing.x4),
              _DemoPanel(title: 'Menu · DEMO', child: menuContent),
              const SizedBox(height: AppSpacing.x4),
              const _DemoPanel(
                title: 'Detail produk · DEMO',
                description: 'Detail dan varian akan tampil pada langkahnya.',
              ),
            ],
          ),
        ),
        const Positioned(
          left: AppSpacing.x4,
          right: AppSpacing.x4,
          bottom: AppSpacing.x3,
          child: _DemoCartSummary(),
        ),
      ],
    );
  }
}

class _ExpandedCashierLayout extends StatelessWidget {
  const _ExpandedCashierLayout({required this.menuContent});

  final Widget menuContent;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const ValueKey('cashier-expanded-pos'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x4),
        child: AdaptiveLayout(
          gap: AppSpacing.x4,
          mediumSidePanelWidth: 320,
          expandedSidePanelWidth: 360,
          primary: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                width: 160,
                child: _DemoPanel(
                  title: 'Kategori · DEMO',
                  description: 'Area navigasi kategori.',
                ),
              ),
              const SizedBox(width: AppSpacing.x4),
              Expanded(
                child: _DemoPanel(title: 'Menu · DEMO', child: menuContent),
              ),
            ],
          ),
          sidePanel: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(
                child: _DemoPanel(
                  title: 'Detail produk · DEMO',
                  description: 'Area detail dan varian produk.',
                ),
              ),
              const SizedBox(height: AppSpacing.x4),
              const _DemoCartSummary(),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoPanel extends StatelessWidget {
  const _DemoPanel({required this.title, this.description, this.child});

  final String title;
  final String? description;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            if (description != null) ...[
              const SizedBox(height: AppSpacing.x2),
              Text(description!),
            ],
            if (child != null) ...[
              const SizedBox(height: AppSpacing.x3),
              child!,
            ],
          ],
        ),
      ),
    );
  }
}

class _DemoCartSummary extends StatelessWidget {
  const _DemoCartSummary();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.x4),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Keranjang · DEMO', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.x2),
          const Text('Ringkasan pesanan DEMO · belum ada item.'),
          const SizedBox(height: AppSpacing.x2),
          Text(
            'Checkout belum tersedia',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
