import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/app_error_view.dart';
import '../data/cashier_pos_models.dart';
import '../printer/printer_controller.dart';
import '../printer/printer_receipt_builder.dart';
import 'cashier_checkout_widgets.dart';
import 'cashier_currency_formatter.dart';
import 'cashier_providers.dart';

Future<void> showCashierOrderHistoryDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const CashierOrderHistoryDialog(),
  );
}

class CashierOrderHistoryDialog extends ConsumerStatefulWidget {
  const CashierOrderHistoryDialog({super.key});

  @override
  ConsumerState<CashierOrderHistoryDialog> createState() =>
      _CashierOrderHistoryDialogState();
}

class _CashierOrderHistoryDialogState
    extends ConsumerState<CashierOrderHistoryDialog> {
  int _page = 1;
  int? _selectedOrderId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x4,
        vertical: AppSpacing.x5,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.feature),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (_selectedOrderId != null) ...[
                    IconButton(
                      onPressed: () => setState(() => _selectedOrderId = null),
                      icon: const FaIcon(AppIcons.back, size: 16),
                    ),
                    const SizedBox(width: AppSpacing.x1),
                  ] else ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.softPrimary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: FaIcon(
                          AppIcons.history,
                          size: 16,
                          color: AppColors.brandBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.x3),
                  ],
                  Expanded(
                    child: Text(
                      _selectedOrderId == null
                          ? 'Riwayat Pesanan Shift Aktif'
                          : 'Detail Pesanan #$_selectedOrderId',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      if (_selectedOrderId != null) {
                        ref.invalidate(
                          cashierOrderDetailProvider(_selectedOrderId!),
                        );
                      } else {
                        ref.invalidate(cashierOrderHistoryProvider(_page));
                      }
                    },
                    icon: const FaIcon(AppIcons.refresh, size: 15),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.x3),
              Flexible(
                child: _selectedOrderId == null
                    ? _buildOrderList(context, colors)
                    : _buildOrderDetail(context, _selectedOrderId!),
              ),
              const SizedBox(height: AppSpacing.x4),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderList(BuildContext context, ColorScheme colors) {
    final historyAsync = ref.watch(cashierOrderHistoryProvider(_page));

    return historyAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => AppErrorView(
        message: _mapHistoryError(error),
        onRetry: () => ref.invalidate(cashierOrderHistoryProvider(_page)),
      ),
      data: (page) {
        if (page.data.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.x6),
              child: Text('Belum ada pesanan pada shift aktif ini.'),
            ),
          );
        }

        return Column(
          children: [
            Expanded(
              child: ListView.separated(
                itemCount: page.data.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.x2),
                itemBuilder: (context, index) {
                  final order = page.data[index];
                  return Material(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selectedOrderId = order.id),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.x3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    order.invoiceCode,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${CashierOrderType.fromApi(order.orderType)?.label ?? order.orderType} · '
                                    '${CashierPaymentMethod.fromApi(order.paymentMethod)?.label ?? order.paymentMethod} · '
                                    '${_formatTime(order.transactionTime)}',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatRupiah(order.finalAmount),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: AppColors.brandBlue,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(width: AppSpacing.x2),
                            FaIcon(
                              AppIcons.chevronRight,
                              size: 12,
                              color: colors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (page.lastPage > 1) ...[
              const SizedBox(height: AppSpacing.x3),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton(
                    onPressed: page.currentPage > 1
                        ? () => setState(() => _page = page.currentPage - 1)
                        : null,
                    child: const Text('Sebelumnya'),
                  ),
                  Text('Hal ${page.currentPage} / ${page.lastPage}'),
                  OutlinedButton(
                    onPressed: page.hasMore
                        ? () => setState(() => _page = page.currentPage + 1)
                        : null,
                    child: const Text('Berikutnya'),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildOrderDetail(BuildContext context, int orderId) {
    final detailAsync = ref.watch(cashierOrderDetailProvider(orderId));

    return detailAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => AppErrorView(
        message: _mapHistoryError(error),
        onRetry: () => ref.invalidate(cashierOrderDetailProvider(orderId)),
      ),
      data: (order) => _OrderHistoryDetailReceiptView(order: order),
    );
  }

  String _mapHistoryError(Object error) {
    if (error is ConflictException && error.code == 'NO_ACTIVE_SHIFT') {
      return 'Tidak ada shift kasir yang aktif.';
    }
    if (error is AppException) return error.userMessage;
    return 'Riwayat pesanan belum dapat dimuat.';
  }

  String _formatTime(String? iso) {
    if (iso == null) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    return '${wib.hour.toString().padLeft(2, '0')}:'
        '${wib.minute.toString().padLeft(2, '0')} WIB';
  }
}

class _OrderHistoryDetailReceiptView extends ConsumerStatefulWidget {
  const _OrderHistoryDetailReceiptView({required this.order});

  final CashierOrder order;

  @override
  ConsumerState<_OrderHistoryDetailReceiptView> createState() =>
      _OrderHistoryDetailReceiptViewState();
}

class _OrderHistoryDetailReceiptViewState
    extends ConsumerState<_OrderHistoryDetailReceiptView> {
  ReceiptPrintStatus _printStatus = ReceiptPrintStatus.idle;

  Future<void> _printOrder() async {
    setState(() => _printStatus = ReceiptPrintStatus.printing);
    final status = await ref
        .read(printerControllerProvider.notifier)
        .printOrderReceipt(order: widget.order);
    if (!mounted) return;
    setState(() => _printStatus = status);
  }

  String? _footerNotice() {
    return switch (_printStatus) {
      ReceiptPrintStatus.idle => null,
      ReceiptPrintStatus.printing => 'Mencetak struk 57mm...',
      ReceiptPrintStatus.printed => 'Struk 57mm berhasil dikirim ke printer.',
      ReceiptPrintStatus.noPrinterConfigured =>
        'Mode tanpa printer. Atur printer di Printer Struk.',
      ReceiptPrintStatus.printerDisconnected =>
        'Printer terputus. Hubungkan printer lalu coba lagi.',
      ReceiptPrintStatus.sendFailed =>
        'Gagal mengirim struk ke printer. Periksa koneksi & kertas.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSpacing.x3),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: CashierReceiptCard(
                  order: widget.order,
                  subtitle: 'SALINAN STRUK TRANSAKSI',
                  footerNotice: _footerNotice(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.x3),
        FilledButton.icon(
          onPressed: _printStatus == ReceiptPrintStatus.printing
              ? null
              : _printOrder,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          icon: _printStatus == ReceiptPrintStatus.printing
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const FaIcon(AppIcons.printer, size: 15),
          label: Text(
            _printStatus == ReceiptPrintStatus.printed
                ? 'Cetak Ulang Struk'
                : 'Cetak Struk',
          ),
        ),
      ],
    );
  }
}
