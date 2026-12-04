import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../data/cashier_pos_models.dart';
import '../printer/printer_controller.dart';
import '../printer/printer_receipt_builder.dart';
import 'cashier_currency_formatter.dart';

class CashierOrderTypeSelector extends StatelessWidget {
  const CashierOrderTypeSelector({
    required this.selected,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final CashierOrderType selected;
  final bool enabled;
  final ValueChanged<CashierOrderType> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<CashierOrderType>(
      segments: const [
        ButtonSegment(value: CashierOrderType.dinein, label: Text('Dine In')),
        ButtonSegment(
          value: CashierOrderType.takeaway,
          label: Text('Take Away'),
        ),
      ],
      selected: {selected},
      onSelectionChanged: enabled ? (set) => onChanged(set.first) : null,
    );
  }
}

class CashierPaymentMethodSelector extends StatelessWidget {
  const CashierPaymentMethodSelector({
    required this.selected,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final CashierPaymentMethod selected;
  final bool enabled;
  final ValueChanged<CashierPaymentMethod> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<CashierPaymentMethod>(
      segments: const [
        ButtonSegment(
          value: CashierPaymentMethod.cash,
          icon: FaIcon(AppIcons.cash, size: 14),
          label: Text('Cash'),
        ),
        ButtonSegment(
          value: CashierPaymentMethod.qris,
          icon: FaIcon(AppIcons.qris, size: 14),
          label: Text('QRIS'),
        ),
      ],
      selected: {selected},
      onSelectionChanged: enabled ? (set) => onChanged(set.first) : null,
    );
  }
}

class CashierCashInputSection extends StatefulWidget {
  const CashierCashInputSection({
    required this.cashReceived,
    required this.estimatedSubtotal,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final int? cashReceived;
  final int estimatedSubtotal;
  final bool enabled;
  final ValueChanged<int?> onChanged;

  @override
  State<CashierCashInputSection> createState() =>
      _CashierCashInputSectionState();
}

class _CashierCashInputSectionState extends State<CashierCashInputSection> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.cashReceived?.toString() ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant CashierCashInputSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final expected = widget.cashReceived?.toString() ?? '';
    if (widget.cashReceived != oldWidget.cashReceived &&
        _controller.text != expected) {
      _controller.text = expected;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final received = widget.cashReceived;
    final estimatedDiff = received == null
        ? null
        : received - widget.estimatedSubtotal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Uang tunai diterima',
            hintText: 'Masukkan nominal tunai',
            prefixText: 'Rp ',
          ),
          onChanged: (raw) {
            final trimmed = raw.trim();
            widget.onChanged(trimmed.isEmpty ? null : int.tryParse(trimmed));
          },
        ),
        const SizedBox(height: AppSpacing.x2),
        if (estimatedDiff != null)
          Text(
            estimatedDiff >= 0
                ? 'Estimasi kembalian: ${formatRupiah(estimatedDiff)} (dihitung ulang dari total server)'
                : 'Uang tunai kurang ${formatRupiah(estimatedDiff.abs())} dari estimasi',
            style: theme.textTheme.bodySmall?.copyWith(
              color: estimatedDiff >= 0
                  ? AppColors.statusSuccess
                  : theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

Future<bool> showCashierQrisConfirmDialog(
  BuildContext context, {
  required int estimatedTotal,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Konfirmasi Pembayaran QRIS'),
      content: Text(
        'Pastikan pembayaran QRIS pelanggan (estimasi ${formatRupiah(estimatedTotal)}) '
        'telah benar-benar diterima sebelum mengirim pesanan.',
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Sudah Diterima & Kirim'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class CashierOfflineOrderBanner extends StatelessWidget {
  const CashierOfflineOrderBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.x3),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        children: [
          FaIcon(AppIcons.warning, size: 15, color: colors.onErrorContainer),
          const SizedBox(width: AppSpacing.x2),
          Expanded(
            child: Text(
              'Koneksi internet terputus. Pengiriman pesanan dinonaktifkan saat offline.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CashierOrderResultView extends ConsumerStatefulWidget {
  const CashierOrderResultView({
    required this.result,
    required this.cashChange,
    required this.onNewOrder,
    super.key,
  });

  final CashierOrderSubmissionResult result;
  final int? cashChange;
  final VoidCallback onNewOrder;

  @override
  ConsumerState<CashierOrderResultView> createState() =>
      _CashierOrderResultViewState();
}

class _CashierOrderResultViewState
    extends ConsumerState<CashierOrderResultView> {
  ReceiptPrintStatus _printStatus = ReceiptPrintStatus.idle;
  int? _lastPrintedOrderId;

  @override
  void initState() {
    super.initState();
    _scheduleAutoPrint();
  }

  @override
  void didUpdateWidget(covariant CashierOrderResultView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.result.order.id != widget.result.order.id) {
      _scheduleAutoPrint();
    }
  }

  void _scheduleAutoPrint() {
    final orderId = widget.result.order.id;
    if (_lastPrintedOrderId == orderId) return;
    _lastPrintedOrderId = orderId;
    Future.microtask(_printReceipt);
  }

  Future<void> _printReceipt() async {
    if (!mounted) return;
    final order = widget.result.order;
    final cashPaid = widget.cashChange == null
        ? null
        : order.finalAmount + widget.cashChange!;
    setState(() => _printStatus = ReceiptPrintStatus.printing);
    final status = await ref
        .read(printerControllerProvider.notifier)
        .printOrderReceipt(
          order: order,
          cashPaid: cashPaid,
          cashChange: widget.cashChange,
        );
    if (!mounted) return;
    setState(() => _printStatus = status);
  }

  String _printStatusLabel(ReceiptPrintStatus status) {
    return switch (status) {
      ReceiptPrintStatus.idle => 'Menyiapkan cetak struk 57mm...',
      ReceiptPrintStatus.printing => 'Mencetak struk 57mm...',
      ReceiptPrintStatus.printed => 'Struk 57mm berhasil dikirim ke printer.',
      ReceiptPrintStatus.noPrinterConfigured =>
        'Mode tanpa printer. Atur printer di Printer Struk.',
      ReceiptPrintStatus.printerDisconnected =>
        'Printer terputus. Hubungkan printer lalu tekan Cetak Ulang.',
      ReceiptPrintStatus.sendFailed =>
        'Gagal mengirim struk ke printer. Periksa koneksi & kertas.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.result.order;
    final colors = Theme.of(context).colorScheme;
    final cashPaid = widget.cashChange == null
        ? null
        : order.finalAmount + widget.cashChange!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x4,
              AppSpacing.x4,
              AppSpacing.x4,
              AppSpacing.x5,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: CashierReceiptCard(
                  order: order,
                  subtitle: widget.result.replayed
                      ? 'STRUK TRANSAKSI (REPLAY)'
                      : 'STRUK TRANSAKSI',
                  cashPaid: cashPaid,
                  cashChange: widget.cashChange,
                  footerNotice: _printStatusLabel(_printStatus),
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x4,
            AppSpacing.x3,
            AppSpacing.x4,
            AppSpacing.x4,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _printStatus == ReceiptPrintStatus.printing
                      ? null
                      : _printReceipt,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.x3,
                    ),
                  ),
                  icon: _printStatus == ReceiptPrintStatus.printing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const FaIcon(AppIcons.printer, size: 15),
                  label: Text(
                    _printStatus == ReceiptPrintStatus.printed
                        ? 'Cetak Ulang'
                        : 'Cetak',
                  ),
                ),
                const SizedBox(width: AppSpacing.x3),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: widget.onNewOrder,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    icon: const FaIcon(AppIcons.cart, size: 15),
                    label: const Text('Pesanan Baru'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class CashierReceiptCard extends StatelessWidget {
  const CashierReceiptCard({
    required this.order,
    this.subtitle = 'STRUK TRANSAKSI',
    this.cashPaid,
    this.cashChange,
    this.footerNotice,
    super.key,
  });

  final CashierOrder order;
  final String subtitle;
  final int? cashPaid;
  final int? cashChange;
  final String? footerNotice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.x5),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: colors.onSurface.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.statusLive.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: FaIcon(
                  AppIcons.solidCircleCheck,
                  size: 20,
                  color: AppColors.statusSuccess,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.x2),
          Text(
            order.storeNameSnapshot.isEmpty
                ? 'Warkop Cak Kebo'
                : order.storeNameSnapshot,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.statusSuccess,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.x4),
          const _ReceiptDashedDivider(),
          const SizedBox(height: AppSpacing.x3),
          _ReceiptKeyValue(
            label: 'No. Invoice',
            value: order.invoiceCode,
            boldValue: true,
          ),
          _ReceiptKeyValue(label: 'Order ID', value: '#${order.id}'),
          if (order.transactionTime != null)
            _ReceiptKeyValue(
              label: 'Waktu',
              value: _formatWibDateTime(order.transactionTime!),
            ),
          _ReceiptKeyValue(label: 'Kasir', value: order.cashierNameSnapshot),
          _ReceiptKeyValue(
            label: 'Tipe',
            value:
                CashierOrderType.fromApi(order.orderType)?.label ??
                order.orderType,
          ),
          _ReceiptKeyValue(
            label: 'Pembayaran',
            value:
                CashierPaymentMethod.fromApi(order.paymentMethod)?.label ??
                order.paymentMethod,
          ),
          const SizedBox(height: AppSpacing.x3),
          const _ReceiptDashedDivider(),
          const SizedBox(height: AppSpacing.x3),
          for (final item in order.items) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.x2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productNameSnapshot,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (item.variantSummarySnapshot != null)
                          Text(
                            item.variantSummarySnapshot!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        Text(
                          '${item.quantity} x ${formatRupiah(item.unitPrice + item.optionPrice)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x3),
                  Text(
                    formatRupiah(item.finalSubtotal),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.x2),
          const _ReceiptDashedDivider(),
          const SizedBox(height: AppSpacing.x3),
          _ReceiptKeyValue(
            label: 'Subtotal',
            value: formatRupiah(order.grossAmount),
          ),
          if (order.discountAmount > 0)
            _ReceiptKeyValue(
              label: 'Diskon',
              value: '-${formatRupiah(order.discountAmount)}',
            ),
          const SizedBox(height: AppSpacing.x1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Bayar',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                formatRupiah(order.finalAmount),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandBlue,
                ),
              ),
            ],
          ),
          if (cashPaid != null && cashChange != null) ...[
            const SizedBox(height: AppSpacing.x2),
            _ReceiptKeyValue(label: 'Tunai', value: formatRupiah(cashPaid!)),
            _ReceiptKeyValue(
              label: 'Kembalian',
              value: formatRupiah(cashChange!),
              boldValue: true,
            ),
          ],
          const SizedBox(height: AppSpacing.x4),
          const _ReceiptDashedDivider(),
          const SizedBox(height: AppSpacing.x3),
          Text(
            'Terima kasih telah berkunjung',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (footerNotice != null && footerNotice!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              footerNotice!,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatWibDateTime(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    return '${wib.day.toString().padLeft(2, '0')}/'
        '${wib.month.toString().padLeft(2, '0')}/${wib.year} · '
        '${wib.hour.toString().padLeft(2, '0')}:'
        '${wib.minute.toString().padLeft(2, '0')} WIB';
  }
}

class _ReceiptKeyValue extends StatelessWidget {
  const _ReceiptKeyValue({
    required this.label,
    required this.value,
    this.boldValue = false,
  });

  final String label;
  final String value;
  final bool boldValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.x3),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: boldValue ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptDashedDivider extends StatelessWidget {
  const _ReceiptDashedDivider();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outlineVariant;
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 8).floor().clamp(10, 80);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) =>
                SizedBox(width: 4, height: 1, child: ColoredBox(color: color)),
          ),
        );
      },
    );
  }
}
