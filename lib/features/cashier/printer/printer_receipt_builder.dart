import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../data/cashier_pos_models.dart';
import '../presentation/cashier_currency_formatter.dart';

enum ReceiptPrintStatus {
  idle,
  printing,
  printed,
  noPrinterConfigured,
  printerDisconnected,
  sendFailed,
}

Future<List<int>> buildOrderReceiptEscPosBytes({
  required CashierOrder order,
  int? cashPaid,
  int? cashChange,
  int paperWidthMm = 57,
  String codePage = 'CP437',
}) async {
  final profile = await CapabilityProfile.load();
  final paperSize = paperWidthMm >= 80 ? PaperSize.mm80 : PaperSize.mm58;
  final generator = Generator(paperSize, profile);

  final centerBold = PosStyles(
    align: PosAlign.center,
    bold: true,
    fontType: PosFontType.fontB,
    codeTable: codePage,
  );
  final center = PosStyles(
    align: PosAlign.center,
    fontType: PosFontType.fontB,
    codeTable: codePage,
  );
  final left = PosStyles(
    align: PosAlign.left,
    fontType: PosFontType.fontB,
    codeTable: codePage,
  );
  final leftBold = PosStyles(
    align: PosAlign.left,
    bold: true,
    fontType: PosFontType.fontB,
    codeTable: codePage,
  );
  final right = PosStyles(
    align: PosAlign.right,
    fontType: PosFontType.fontB,
    codeTable: codePage,
  );
  final rightBold = PosStyles(
    align: PosAlign.right,
    bold: true,
    fontType: PosFontType.fontB,
    codeTable: codePage,
  );

  final storeName = order.storeNameSnapshot.trim().isEmpty
      ? 'WARKOP CAK KEBO'
      : order.storeNameSnapshot.trim();
  final orderTypeLabel =
      CashierOrderType.fromApi(order.orderType)?.label ?? order.orderType;
  final paymentLabel =
      CashierPaymentMethod.fromApi(order.paymentMethod)?.label ??
      order.paymentMethod;

  final bytes = <int>[];
  bytes.addAll(generator.reset());
  bytes.addAll(generator.setGlobalFont(PosFontType.fontB));
  bytes.addAll(generator.text(storeName, styles: centerBold));
  bytes.addAll(generator.text('STRUK TRANSAKSI', styles: center));
  bytes.addAll(generator.hr());

  bytes.addAll(generator.text('Invoice: ${order.invoiceCode}', styles: left));
  bytes.addAll(generator.text('Order  : #${order.id}', styles: left));
  if (order.transactionTime != null && order.transactionTime!.isNotEmpty) {
    bytes.addAll(
      generator.text(
        'Waktu  : ${_formatWibDateTime(order.transactionTime!)}',
        styles: left,
      ),
    );
  }
  bytes.addAll(
    generator.text('Kasir  : ${order.cashierNameSnapshot}', styles: left),
  );
  bytes.addAll(generator.text('Tipe   : $orderTypeLabel', styles: left));
  bytes.addAll(generator.text('Bayar  : $paymentLabel', styles: left));
  bytes.addAll(generator.hr());

  for (final item in order.items) {
    bytes.addAll(generator.text(item.productNameSnapshot, styles: leftBold));
    if (item.variantSummarySnapshot != null &&
        item.variantSummarySnapshot!.trim().isNotEmpty) {
      bytes.addAll(
        generator.text(
          '  ${item.variantSummarySnapshot!.trim()}',
          styles: left,
        ),
      );
    }
    final unitTotal = item.unitPrice + item.optionPrice;
    bytes.addAll(
      generator.row([
        PosColumn(
          text: '${item.quantity}x ${formatRupiah(unitTotal)}',
          width: 7,
          styles: left,
        ),
        PosColumn(
          text: formatRupiah(item.finalSubtotal),
          width: 5,
          styles: rightBold,
        ),
      ]),
    );
  }

  bytes.addAll(generator.hr());
  bytes.addAll(
    generator.row([
      PosColumn(text: 'Subtotal', width: 6, styles: left),
      PosColumn(text: formatRupiah(order.grossAmount), width: 6, styles: right),
    ]),
  );
  if (order.discountAmount > 0) {
    bytes.addAll(
      generator.row([
        PosColumn(text: 'Diskon', width: 6, styles: left),
        PosColumn(
          text: '-${formatRupiah(order.discountAmount)}',
          width: 6,
          styles: right,
        ),
      ]),
    );
  }
  bytes.addAll(
    generator.row([
      PosColumn(text: 'Total Bayar', width: 6, styles: leftBold),
      PosColumn(
        text: formatRupiah(order.finalAmount),
        width: 6,
        styles: rightBold,
      ),
    ]),
  );

  if (cashPaid != null && cashChange != null) {
    bytes.addAll(
      generator.row([
        PosColumn(text: 'Tunai', width: 6, styles: left),
        PosColumn(text: formatRupiah(cashPaid), width: 6, styles: right),
      ]),
    );
    bytes.addAll(
      generator.row([
        PosColumn(text: 'Kembalian', width: 6, styles: leftBold),
        PosColumn(text: formatRupiah(cashChange), width: 6, styles: rightBold),
      ]),
    );
  }

  bytes.addAll(generator.hr());
  bytes.addAll(generator.text('Terima kasih telah berkunjung', styles: center));
  bytes.addAll(generator.feed(1));
  return bytes;
}

String _formatWibDateTime(String iso) {
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  final wib = parsed.toUtc().add(const Duration(hours: 7));
  return '${wib.day.toString().padLeft(2, '0')}/'
      '${wib.month.toString().padLeft(2, '0')}/${wib.year} '
      '${wib.hour.toString().padLeft(2, '0')}:'
      '${wib.minute.toString().padLeft(2, '0')} WIB';
}
