import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/cashier_pos_models.dart';
import 'printer_bluetooth_service.dart';
import 'printer_models.dart';
import 'printer_preferences_storage.dart';
import 'printer_receipt_builder.dart';
import 'printer_repository.dart';

final printerBluetoothServiceProvider = Provider<PrinterBluetoothService>(
  (ref) => const AndroidPrinterBluetoothService(),
);

final printerPreferencesStorageProvider = Provider<PrinterPreferencesStorage>(
  (ref) => const SharedPreferencesPrinterStorage(),
);

final printerRepositoryProvider = Provider<PrinterRepository>(
  (ref) => PrinterRepository(
    bluetoothService: ref.watch(printerBluetoothServiceProvider),
    storage: ref.watch(printerPreferencesStorageProvider),
  ),
);

final printerControllerProvider =
    NotifierProvider<PrinterController, PrinterState>(PrinterController.new);

class PrinterController extends Notifier<PrinterState> {
  bool _initialized = false;

  @override
  PrinterState build() {
    Future.microtask(ensureInitialized);
    return const PrinterState();
  }

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    await loadAndMaybeReconnect(requestPermissionIfNeeded: false);
  }

  Future<void> loadAndMaybeReconnect({
    bool requestPermissionIfNeeded = false,
  }) async {
    final repo = ref.read(printerRepositoryProvider);
    state = state.copyWith(isLoadingDevices: true, errorMessage: () => null);

    final saved = await repo.readSavedConfig();
    var permission = await repo.checkPermission();
    if (permission == BluetoothPermissionState.denied &&
        requestPermissionIfNeeded) {
      permission = await repo.requestPermission();
    }

    if (permission != BluetoothPermissionState.granted) {
      state = state.copyWith(
        permissionState: permission,
        isBluetoothEnabled: () => null,
        isLoadingDevices: false,
        pairedDevices: const [],
        savedConfig: () => saved,
        connectionStatus: saved == null
            ? PrinterConnectionStatus.notConfigured
            : PrinterConnectionStatus.disconnected,
      );
      return;
    }

    final btEnabled = await repo.isBluetoothEnabled();
    if (!btEnabled) {
      state = state.copyWith(
        permissionState: permission,
        isBluetoothEnabled: () => false,
        isLoadingDevices: false,
        pairedDevices: const [],
        savedConfig: () => saved,
        connectionStatus: saved == null
            ? PrinterConnectionStatus.notConfigured
            : PrinterConnectionStatus.disconnected,
      );
      return;
    }

    final paired = await repo.getPairedDevices();
    var connected = await repo.isConnected();
    var isMissingFromPaired = false;
    var status = saved == null
        ? PrinterConnectionStatus.notConfigured
        : connected
        ? PrinterConnectionStatus.connected
        : PrinterConnectionStatus.disconnected;

    if (saved != null) {
      final isStillPaired = paired.any(
        (d) => d.macAddress.toUpperCase() == saved.macAddress.toUpperCase(),
      );
      isMissingFromPaired = !isStillPaired;

      if (!connected && isStillPaired) {
        final reconnected = await repo.connectToDevice(
          PairedBluetoothDevice(name: saved.name, macAddress: saved.macAddress),
          currentlySaved: saved,
          persistSelection: false,
        );
        connected = reconnected;
        status = reconnected
            ? PrinterConnectionStatus.connected
            : PrinterConnectionStatus.disconnected;
      }
    }

    state = state.copyWith(
      permissionState: permission,
      isBluetoothEnabled: () => true,
      isLoadingDevices: false,
      pairedDevices: paired,
      savedConfig: () => saved,
      connectionStatus: status,
      isSavedDeviceMissingFromPaired: isMissingFromPaired,
    );
  }

  Future<void> refreshDevices() async {
    await loadAndMaybeReconnect(requestPermissionIfNeeded: true);
  }

  Future<bool> connectDevice(PairedBluetoothDevice device) async {
    if (state.isBusy) return false;
    final repo = ref.read(printerRepositoryProvider);

    state = state.copyWith(
      isBusy: true,
      connectionStatus: PrinterConnectionStatus.connecting,
      testPrintOutcome: TestPrintOutcome.idle,
      errorMessage: () => null,
    );

    var permission = await repo.checkPermission();
    if (permission != BluetoothPermissionState.granted) {
      permission = await repo.requestPermission();
    }
    if (permission != BluetoothPermissionState.granted) {
      state = state.copyWith(
        isBusy: false,
        permissionState: permission,
        connectionStatus: state.savedConfig == null
            ? PrinterConnectionStatus.notConfigured
            : PrinterConnectionStatus.disconnected,
        errorMessage: () =>
            'Izin Bluetooth diperlukan untuk menghubungkan printer.',
      );
      return false;
    }

    final btEnabled = await repo.isBluetoothEnabled();
    if (!btEnabled) {
      state = state.copyWith(
        isBusy: false,
        isBluetoothEnabled: () => false,
        connectionStatus: state.savedConfig == null
            ? PrinterConnectionStatus.notConfigured
            : PrinterConnectionStatus.disconnected,
        errorMessage: () => 'Aktifkan Bluetooth Android terlebih dahulu.',
      );
      return false;
    }

    final previousSaved = state.savedConfig;
    final success = await repo.connectToDevice(
      device,
      currentlySaved: previousSaved,
      persistSelection: true,
    );

    if (!success) {
      state = state.copyWith(
        isBusy: false,
        savedConfig: () => previousSaved,
        connectionStatus: previousSaved == null
            ? PrinterConnectionStatus.connectionFailed
            : PrinterConnectionStatus.disconnected,
        errorMessage: () =>
            'Gagal terhubung ke ${device.displayName}. Pastikan printer menyala dan dalam jangkauan.',
      );
      return false;
    }

    final updatedSaved = await repo.readSavedConfig();
    state = state.copyWith(
      isBusy: false,
      savedConfig: () => updatedSaved,
      connectionStatus: PrinterConnectionStatus.connected,
      isSavedDeviceMissingFromPaired: false,
      errorMessage: () => null,
    );
    return true;
  }

  Future<void> disconnect() async {
    if (state.isBusy) return;
    state = state.copyWith(isBusy: true, errorMessage: () => null);
    await ref.read(printerRepositoryProvider).disconnect();
    state = state.copyWith(
      isBusy: false,
      connectionStatus: state.savedConfig == null
          ? PrinterConnectionStatus.notConfigured
          : PrinterConnectionStatus.disconnected,
      testPrintOutcome: TestPrintOutcome.idle,
    );
  }

  Future<void> useWithoutPrinter() async {
    if (state.isBusy) return;
    state = state.copyWith(isBusy: true, errorMessage: () => null);
    await ref.read(printerRepositoryProvider).useWithoutPrinter();
    state = state.copyWith(
      isBusy: false,
      savedConfig: () => null,
      connectionStatus: PrinterConnectionStatus.notConfigured,
      isSavedDeviceMissingFromPaired: false,
      testPrintOutcome: TestPrintOutcome.idle,
    );
  }

  Future<TestPrintOutcome> runDiagnosticTestPrint() async {
    if (state.isBusy) return state.testPrintOutcome;
    final config = state.savedConfig;
    if (config == null || !state.isConnected) {
      state = state.copyWith(
        testPrintOutcome: TestPrintOutcome.notConnected,
        errorMessage: () => 'Printer belum terhubung.',
      );
      return TestPrintOutcome.notConnected;
    }

    state = state.copyWith(
      isBusy: true,
      testPrintOutcome: TestPrintOutcome.idle,
      errorMessage: () => null,
    );

    final outcome = await ref
        .read(printerRepositoryProvider)
        .sendDiagnosticTestPrint(config: config);

    state = state.copyWith(
      isBusy: false,
      testPrintOutcome: outcome,
      connectionStatus: outcome == TestPrintOutcome.notConnected
          ? PrinterConnectionStatus.disconnected
          : state.connectionStatus,
      errorMessage: () => switch (outcome) {
        TestPrintOutcome.notConnected => 'Koneksi printer terputus.',
        TestPrintOutcome.sendFailed =>
          'Gagal mengirim data ESC/POS ke printer.',
        _ => null,
      },
    );
    return outcome;
  }

  void markTestPrintVerified(bool printed) {
    state = state.copyWith(
      testPrintOutcome: printed
          ? TestPrintOutcome.verifiedByOperator
          : TestPrintOutcome.sendFailed,
      errorMessage: () => printed ? null : 'Operator melaporkan struk tidak tercetak. Periksa kertas dan koneksi printer.',
    );
  }

  Future<void> openBluetoothSettings() =>
      ref.read(printerRepositoryProvider).openBluetoothSettings();

  Future<void> openAppSettingsPage() =>
      ref.read(printerRepositoryProvider).openAppSettingsPage();

  Future<ReceiptPrintStatus> printOrderReceipt({
    required CashierOrder order,
    int? cashPaid,
    int? cashChange,
  }) async {
    if (state.isBusy) return ReceiptPrintStatus.printing;
    final repo = ref.read(printerRepositoryProvider);
    final config = state.savedConfig ?? await repo.readSavedConfig();
    if (config == null) {
      return ReceiptPrintStatus.noPrinterConfigured;
    }

    state = state.copyWith(isBusy: true, errorMessage: () => null);
    final status = await repo.printOrderReceipt(
      order: order,
      config: config,
      cashPaid: cashPaid,
      cashChange: cashChange,
    );
    state = state.copyWith(
      isBusy: false,
      savedConfig: () => config,
      connectionStatus: status == ReceiptPrintStatus.printed
          ? PrinterConnectionStatus.connected
          : status == ReceiptPrintStatus.printerDisconnected
          ? PrinterConnectionStatus.disconnected
          : state.connectionStatus,
    );
    return status;
  }
}
