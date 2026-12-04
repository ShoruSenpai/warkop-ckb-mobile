import '../data/cashier_pos_models.dart';
import 'printer_bluetooth_service.dart';
import 'printer_models.dart';
import 'printer_preferences_storage.dart';
import 'printer_receipt_builder.dart';

class PrinterRepository {
  const PrinterRepository({
    required PrinterBluetoothService bluetoothService,
    required PrinterPreferencesStorage storage,
  }) : _bluetooth = bluetoothService,
       // ignore: prefer_initializing_formals
       _storage = storage;

  final PrinterBluetoothService _bluetooth;
  final PrinterPreferencesStorage _storage;

  Future<SavedPrinterConfig?> readSavedConfig() => _storage.readConfig();

  Future<void> saveConfig(SavedPrinterConfig config) =>
      _storage.saveConfig(config);

  Future<void> clearConfig() => _storage.clearConfig();

  Future<BluetoothPermissionState> checkPermission() =>
      _bluetooth.checkPermissionStatus();

  Future<BluetoothPermissionState> requestPermission() =>
      _bluetooth.requestPermission();

  Future<bool> isBluetoothEnabled() => _bluetooth.isBluetoothEnabled();

  Future<List<PairedBluetoothDevice>> getPairedDevices() =>
      _bluetooth.getPairedDevices();

  Future<bool> isConnected() => _bluetooth.isConnected();

  Future<bool> connectToDevice(
    PairedBluetoothDevice device, {
    SavedPrinterConfig? currentlySaved,
    bool persistSelection = true,
  }) async {
    if (currentlySaved != null &&
        currentlySaved.macAddress.toUpperCase() !=
            device.macAddress.toUpperCase()) {
      await _bluetooth.disconnect();
    } else if (await _bluetooth.isConnected()) {
      await _bluetooth.disconnect();
    }

    final connected = await _bluetooth.connect(device.macAddress);
    if (!connected) return false;

    if (persistSelection) {
      await _storage.saveConfig(
        SavedPrinterConfig(
          macAddress: device.macAddress,
          name: device.displayName,
          paperWidthMm: 57,
          codePage: 'CP437',
        ),
      );
    }
    return true;
  }

  Future<void> disconnect() async {
    await _bluetooth.disconnect();
  }

  Future<void> useWithoutPrinter() async {
    await _bluetooth.disconnect();
    await _storage.clearConfig();
  }

  Future<TestPrintOutcome> sendDiagnosticTestPrint({
    required SavedPrinterConfig config,
  }) async {
    final connected = await _bluetooth.isConnected();
    if (!connected) {
      return TestPrintOutcome.notConnected;
    }

    try {
      final bytes = await _bluetooth.buildDiagnosticTestBytes(
        paperWidthMm: config.paperWidthMm,
        codePage: config.codePage,
      );
      final accepted = await _bluetooth.writeBytes(bytes);
      return accepted
          ? TestPrintOutcome.bytesAccepted
          : TestPrintOutcome.sendFailed;
    } on Object {
      return TestPrintOutcome.sendFailed;
    }
  }

  Future<void> openBluetoothSettings() => _bluetooth.openBluetoothSettings();

  Future<void> openAppSettingsPage() => _bluetooth.openAppSettingsPage();

  Future<ReceiptPrintStatus> printOrderReceipt({
    required CashierOrder order,
    SavedPrinterConfig? config,
    int? cashPaid,
    int? cashChange,
  }) async {
    final activeConfig = config ?? await _storage.readConfig();
    if (activeConfig == null) {
      return ReceiptPrintStatus.noPrinterConfigured;
    }

    var connected = await _bluetooth.isConnected();
    if (!connected) {
      connected = await _bluetooth.connect(activeConfig.macAddress);
    }
    if (!connected) {
      return ReceiptPrintStatus.printerDisconnected;
    }

    try {
      final bytes = await buildOrderReceiptEscPosBytes(
        order: order,
        cashPaid: cashPaid,
        cashChange: cashChange,
        paperWidthMm: activeConfig.paperWidthMm,
        codePage: activeConfig.codePage,
      );
      final ok = await _bluetooth.writeBytes(bytes);
      return ok ? ReceiptPrintStatus.printed : ReceiptPrintStatus.sendFailed;
    } on Object {
      return ReceiptPrintStatus.sendFailed;
    }
  }
}
