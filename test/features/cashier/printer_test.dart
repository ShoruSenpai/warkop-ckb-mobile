import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warkop_ckb_mobile/app/router/route_guard.dart';
import 'package:warkop_ckb_mobile/app/workspace/workspace_resolver.dart';
import 'package:warkop_ckb_mobile/core/session/session_state.dart';
import 'package:warkop_ckb_mobile/features/cashier/data/cashier_pos_models.dart';
import 'package:warkop_ckb_mobile/features/cashier/presentation/cashier_checkout_widgets.dart';
import 'package:warkop_ckb_mobile/features/cashier/printer/printer_bluetooth_service.dart';
import 'package:warkop_ckb_mobile/features/cashier/printer/printer_controller.dart';
import 'package:warkop_ckb_mobile/features/cashier/printer/printer_models.dart';
import 'package:warkop_ckb_mobile/features/cashier/printer/printer_preferences_storage.dart';
import 'package:warkop_ckb_mobile/features/cashier/printer/printer_receipt_builder.dart';
import 'package:warkop_ckb_mobile/features/cashier/printer/printer_settings_page.dart';

class _FakePrinterBluetoothService implements PrinterBluetoothService {
  BluetoothPermissionState permissionStatus = BluetoothPermissionState.granted;
  BluetoothPermissionState permissionAfterRequest =
      BluetoothPermissionState.granted;
  bool bluetoothEnabled = true;
  List<PairedBluetoothDevice> pairedDevices = const [];
  bool connected = false;
  String? connectedMac;
  bool nextConnectResult = true;
  bool nextWriteResult = true;
  bool disconnectCalled = false;
  int connectCalls = 0;
  final List<String> connectedMacHistory = [];
  List<int>? lastWrittenBytes;
  bool openedBluetoothSettings = false;
  bool openedAppSettings = false;

  @override
  Future<BluetoothPermissionState> checkPermissionStatus() async =>
      permissionStatus;

  @override
  Future<BluetoothPermissionState> requestPermission() async {
    permissionStatus = permissionAfterRequest;
    return permissionStatus;
  }

  @override
  Future<bool> isBluetoothEnabled() async => bluetoothEnabled;

  @override
  Future<List<PairedBluetoothDevice>> getPairedDevices() async => pairedDevices;

  @override
  Future<bool> isConnected() async => connected;

  @override
  Future<bool> connect(String macAddress) async {
    connectCalls++;
    connectedMacHistory.add(macAddress);
    if (!nextConnectResult) {
      connected = false;
      connectedMac = null;
      return false;
    }
    connected = true;
    connectedMac = macAddress;
    return true;
  }

  @override
  Future<bool> disconnect() async {
    disconnectCalled = true;
    connected = false;
    connectedMac = null;
    return true;
  }

  @override
  Future<bool> writeBytes(List<int> bytes) async {
    lastWrittenBytes = bytes;
    return nextWriteResult;
  }

  @override
  Future<void> openBluetoothSettings() async {
    openedBluetoothSettings = true;
  }

  @override
  Future<void> openAppSettingsPage() async {
    openedAppSettings = true;
  }

  @override
  Future<List<int>> buildDiagnosticTestBytes({
    int paperWidthMm = 58,
    String codePage = 'CP437',
  }) async => <int>[0x1B, 0x40, 0x57, 0x41, 0x52, 0x4B, 0x4F, 0x50];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PairedBluetoothDevice & MAC masking', () {
    test('masks middle octets of standard MAC address', () {
      const device = PairedBluetoothDevice(
        name: 'AT-58XA',
        macAddress: 'AA:BB:CC:DD:EE:FF',
      );
      expect(device.displayName, 'AT-58XA');
      expect(device.maskedMacAddress, 'AA:BB:**:**:EE:FF');
    });

    test('provides fallback displayName when name is blank', () {
      const device = PairedBluetoothDevice(
        name: '   ',
        macAddress: '11:22:33:44:55:66',
      );
      expect(device.displayName, 'Perangkat Bluetooth');
    });
  });

  group('SharedPreferencesPrinterStorage (device-level persistence)', () {
    test('persists device-wide config without account/shift keys', () async {
      const storage = SharedPreferencesPrinterStorage();
      await storage.saveConfig(
        const SavedPrinterConfig(
          macAddress: 'AA:BB:CC:DD:EE:FF',
          name: 'Algoo AT-58XA',
        ),
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys(),
        unorderedEquals([
          'device_printer_mac_address',
          'device_printer_name',
          'device_printer_paper_width_mm',
          'device_printer_code_page',
        ]),
      );

      final loaded = await storage.readConfig();
      expect(loaded?.macAddress, 'AA:BB:CC:DD:EE:FF');
      expect(loaded?.name, 'Algoo AT-58XA');
      expect(loaded?.paperWidthMm, 57);
      expect(loaded?.codePage, 'CP437');

      await storage.clearConfig();
      expect(await storage.readConfig(), isNull);
    });
  });

  group('PrinterController lifecycle', () {
    late _FakePrinterBluetoothService fakeService;

    setUp(() {
      fakeService = _FakePrinterBluetoothService();
    });

    ProviderContainer createContainer() {
      final container = ProviderContainer(
        overrides: [
          printerBluetoothServiceProvider.overrideWithValue(fakeService),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('handles denied and permanentlyDenied permission states', () async {
      fakeService.permissionStatus = BluetoothPermissionState.denied;
      fakeService.permissionAfterRequest = BluetoothPermissionState.denied;
      final container = createContainer();

      await container
          .read(printerControllerProvider.notifier)
          .loadAndMaybeReconnect(requestPermissionIfNeeded: false);
      expect(
        container.read(printerControllerProvider).permissionState,
        BluetoothPermissionState.denied,
      );

      fakeService.permissionAfterRequest =
          BluetoothPermissionState.permanentlyDenied;
      await container.read(printerControllerProvider.notifier).refreshDevices();
      expect(
        container.read(printerControllerProvider).permissionState,
        BluetoothPermissionState.permanentlyDenied,
      );
    });

    test('handles Bluetooth disabled and empty paired device list', () async {
      fakeService.bluetoothEnabled = false;
      final container = createContainer();

      await container
          .read(printerControllerProvider.notifier)
          .loadAndMaybeReconnect();
      var state = container.read(printerControllerProvider);
      expect(state.isBluetoothEnabled, isFalse);
      expect(state.pairedDevices, isEmpty);

      fakeService.bluetoothEnabled = true;
      fakeService.pairedDevices = const [];
      await container.read(printerControllerProvider.notifier).refreshDevices();
      state = container.read(printerControllerProvider);
      expect(state.isBluetoothEnabled, isTrue);
      expect(state.pairedDevices, isEmpty);
    });

    test(
      'connects, disconnects previous on switch, preserves previous on failure',
      () async {
        const printerA = PairedBluetoothDevice(
          name: 'Algoo AT-58XA',
          macAddress: 'AA:BB:CC:DD:EE:01',
        );
        const printerB = PairedBluetoothDevice(
          name: 'Thermal B',
          macAddress: 'AA:BB:CC:DD:EE:02',
        );
        fakeService.pairedDevices = const [printerA, printerB];
        final container = createContainer();
        final controller = container.read(printerControllerProvider.notifier);
        await controller.ensureInitialized();

        // Connect A
        final okA = await controller.connectDevice(printerA);
        expect(okA, isTrue);
        var state = container.read(printerControllerProvider);
        expect(state.connectionStatus, PrinterConnectionStatus.connected);
        expect(state.savedConfig?.macAddress, printerA.macAddress);

        // Fail switching to B -> preserves A as savedConfig
        fakeService.nextConnectResult = false;
        final okB = await controller.connectDevice(printerB);
        expect(okB, isFalse);
        expect(fakeService.disconnectCalled, isTrue);
        state = container.read(printerControllerProvider);
        expect(state.savedConfig?.macAddress, printerA.macAddress);
        expect(state.connectionStatus, PrinterConnectionStatus.disconnected);
        expect(state.errorMessage, isNotNull);

        // Succeed switching to B
        fakeService.nextConnectResult = true;
        final okB2 = await controller.connectDevice(printerB);
        expect(okB2, isTrue);
        state = container.read(printerControllerProvider);
        expect(state.connectionStatus, PrinterConnectionStatus.connected);
        expect(state.savedConfig?.macAddress, printerB.macAddress);

        // Disconnect
        await controller.disconnect();
        state = container.read(printerControllerProvider);
        expect(state.connectionStatus, PrinterConnectionStatus.disconnected);
        expect(state.savedConfig?.macAddress, printerB.macAddress);
      },
    );

    test('restores saved printer across new container (account/shift/restart) and handles reconnect failure or missing device', () async {
      const printerA = PairedBluetoothDevice(
        name: 'Algoo AT-58XA',
        macAddress: 'AA:BB:CC:DD:EE:01',
      );
      const storage = SharedPreferencesPrinterStorage();
      await storage.saveConfig(
        const SavedPrinterConfig(
          macAddress: 'AA:BB:CC:DD:EE:01',
          name: 'Algoo AT-58XA',
        ),
      );

      // 1. Reconnect fails on new startup/account -> selected but disconnected
      fakeService.pairedDevices = const [printerA];
      fakeService.nextConnectResult = false;
      final container1 = createContainer();
      await container1
          .read(printerControllerProvider.notifier)
          .loadAndMaybeReconnect();
      var state1 = container1.read(printerControllerProvider);
      expect(state1.savedConfig?.macAddress, printerA.macAddress);
      expect(state1.connectionStatus, PrinterConnectionStatus.disconnected);
      expect(state1.isSavedDeviceMissingFromPaired, isFalse);

      // 2. Saved printer was unpaired in Android Bluetooth Settings
      fakeService.pairedDevices = const [];
      final container2 = createContainer();
      await container2
          .read(printerControllerProvider.notifier)
          .loadAndMaybeReconnect();
      var state2 = container2.read(printerControllerProvider);
      expect(state2.savedConfig?.macAddress, printerA.macAddress);
      expect(state2.isSavedDeviceMissingFromPaired, isTrue);
      expect(state2.connectionStatus, PrinterConnectionStatus.disconnected);

      // 3. Explicit "Gunakan tanpa printer" clears saved config
      await container2
          .read(printerControllerProvider.notifier)
          .useWithoutPrinter();
      state2 = container2.read(printerControllerProvider);
      expect(state2.savedConfig, isNull);
      expect(state2.connectionStatus, PrinterConnectionStatus.notConfigured);
      expect(await storage.readConfig(), isNull);
    });

    test('diagnostic test print distinguishes notConnected, sendFailed, bytesAccepted, and verifiedByOperator', () async {
      const printerA = PairedBluetoothDevice(
        name: 'Algoo AT-58XA',
        macAddress: 'AA:BB:CC:DD:EE:01',
      );
      fakeService.pairedDevices = const [printerA];
      final container = createContainer();
      final controller = container.read(printerControllerProvider.notifier);
      await controller.ensureInitialized();

      // Blocked when not connected
      var outcome = await controller.runDiagnosticTestPrint();
      expect(outcome, TestPrintOutcome.notConnected);

      // Connect and send fails
      await controller.connectDevice(printerA);
      fakeService.nextWriteResult = false;
      outcome = await controller.runDiagnosticTestPrint();
      expect(outcome, TestPrintOutcome.sendFailed);

      // Send succeeds -> bytesAccepted, then operator verifies
      fakeService.nextWriteResult = true;
      outcome = await controller.runDiagnosticTestPrint();
      expect(outcome, TestPrintOutcome.bytesAccepted);
      expect(fakeService.lastWrittenBytes, isNotEmpty);

      controller.markTestPrintVerified(true);
      expect(
        container.read(printerControllerProvider).testPrintOutcome,
        TestPrintOutcome.verifiedByOperator,
      );
    });
  });

  group('PrinterSettingsPage widget', () {
    testWidgets('renders paired devices, connects, and runs test print', (
      tester,
    ) async {
      final fakeService = _FakePrinterBluetoothService()
        ..pairedDevices = const [
          PairedBluetoothDevice(
            name: 'Algoo AT-58XA',
            macAddress: 'AA:BB:CC:DD:EE:01',
          ),
        ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            printerBluetoothServiceProvider.overrideWithValue(fakeService),
          ],
          child: const MaterialApp(home: PrinterSettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Printer Struk'), findsOneWidget);
      expect(find.text('Algoo AT-58XA'), findsOneWidget);
      expect(find.text('AA:BB:**:**:EE:01'), findsOneWidget);
      expect(find.text('Hubungkan'), findsOneWidget);

      await tester.tap(find.text('Hubungkan'));
      await tester.pumpAndSettle();

      expect(find.text('Terhubung'), findsWidgets);
      expect(find.text('Test Print'), findsOneWidget);

      await tester.tap(find.text('Test Print'));
      await tester.pumpAndSettle();

      expect(
        find.text('Apakah struk tes keluar dan terbaca dengan benar?'),
        findsOneWidget,
      );

      await tester.tap(find.text('Ya, Tercetak'));
      await tester.pumpAndSettle();

      expect(find.text('Test Print Terverifikasi'), findsOneWidget);
    });

    testWidgets('shows permission denied state and Bluetooth off state', (
      tester,
    ) async {
      final fakeService = _FakePrinterBluetoothService()
        ..permissionStatus = BluetoothPermissionState.denied;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            printerBluetoothServiceProvider.overrideWithValue(fakeService),
          ],
          child: const MaterialApp(home: PrinterSettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Izin Bluetooth Diperlukan'), findsOneWidget);
      expect(find.text('Izinkan Bluetooth'), findsOneWidget);

      // Grant permission but Bluetooth disabled
      fakeService.permissionAfterRequest = BluetoothPermissionState.granted;
      fakeService.bluetoothEnabled = false;
      await tester.tap(find.text('Izinkan Bluetooth'));
      await tester.pumpAndSettle();

      expect(find.text('Bluetooth Tidak Aktif'), findsOneWidget);
      expect(find.text('Buka Pengaturan Bluetooth'), findsWidgets);
    });
  });

  group('Route guard for /cashier/printer', () {
    test('allows cashier role and blocks employee role', () {
      final cashierSession = SessionState(
        status: SessionStatus.authenticated,
        serverUserId: 'cashier-1',
        serverRole: 'cashier',
      );
      final employeeSession = SessionState(
        status: SessionStatus.authenticated,
        serverUserId: 'employee-1',
        serverRole: 'employee',
        localExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      expect(
        routeGuardRedirect(
          session: cashierSession,
          location: cashierPrinterRoute,
          hasActiveCashierShift: true,
        ),
        isNull,
      );
      expect(
        routeGuardRedirect(
          session: cashierSession,
          location: cashierPrinterRoute,
          hasActiveCashierShift: false,
        ),
        isNull,
      );
      expect(
        routeGuardRedirect(
          session: employeeSession,
          location: cashierPrinterRoute,
        ),
        unsupportedAccessLocation,
      );
    });
  });

  group('57mm receipt printing & checkout auto-print', () {
    const sampleOrder = CashierOrder(
      id: 42,
      invoiceCode: 'CKB-EMP001-03-12-26-ABC123',
      cashierShiftId: 7,
      cashierNameSnapshot: 'Budi',
      storeNameSnapshot: 'Warkop Cak Kebo',
      status: 'completed',
      orderType: 'dinein',
      paymentMethod: 'cash',
      paymentStatus: 'paid',
      grossAmount: 15000,
      discountAmount: 0,
      finalAmount: 15000,
      transactionTime: '2026-12-03T06:00:00Z',
      items: [
        CashierOrderItem(
          id: 1,
          productNameSnapshot: 'Kopi Susu',
          variantSummarySnapshot: 'Dingin',
          quantity: 1,
          unitPrice: 12000,
          optionPrice: 3000,
          subtotal: 15000,
          discountAmount: 0,
          finalSubtotal: 15000,
        ),
      ],
    );

    test(
      'printOrderReceipt handles noPrinter, reconnect, and writeBytes',
      () async {
        final fakeService = _FakePrinterBluetoothService()
          ..pairedDevices = const [
            PairedBluetoothDevice(
              name: 'RPPO2N',
              macAddress: '86:67:11:22:30:BB',
            ),
          ];
        final container = ProviderContainer(
          overrides: [
            printerBluetoothServiceProvider.overrideWithValue(fakeService),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(printerControllerProvider.notifier);
        await controller.ensureInitialized();

        // 1. No printer configured
        expect(
          await controller.printOrderReceipt(order: sampleOrder),
          ReceiptPrintStatus.noPrinterConfigured,
        );

        // 2. Connect and print 57mm receipt
        await controller.connectDevice(fakeService.pairedDevices.first);
        final status = await controller.printOrderReceipt(
          order: sampleOrder,
          cashPaid: 20000,
          cashChange: 5000,
        );
        expect(status, ReceiptPrintStatus.printed);
        expect(fakeService.lastWrittenBytes, isNotEmpty);

        // 3. Disconnected -> auto-reconnects and prints
        await controller.disconnect();
        final reconnectStatus = await controller.printOrderReceipt(
          order: sampleOrder,
        );
        expect(reconnectStatus, ReceiptPrintStatus.printed);
      },
    );

    testWidgets('CashierOrderResultView auto-prints 57mm receipt on entry', (
      tester,
    ) async {
      final fakeService = _FakePrinterBluetoothService()
        ..pairedDevices = const [
          PairedBluetoothDevice(
            name: 'RPPO2N',
            macAddress: '86:67:11:22:30:BB',
          ),
        ];
      const storage = SharedPreferencesPrinterStorage();
      await storage.saveConfig(
        const SavedPrinterConfig(
          macAddress: '86:67:11:22:30:BB',
          name: 'RPPO2N',
          paperWidthMm: 57,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            printerBluetoothServiceProvider.overrideWithValue(fakeService),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: CashierOrderResultView(
                result: const CashierOrderSubmissionResult(
                  order: sampleOrder,
                  replayed: false,
                ),
                cashChange: 5000,
                onNewOrder: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(fakeService.lastWrittenBytes, isNotEmpty);
      expect(
        find.text('Struk 57mm berhasil dikirim ke printer.'),
        findsOneWidget,
      );
      expect(find.text('Cetak Ulang'), findsOneWidget);
      expect(find.text('Pesanan Baru'), findsOneWidget);
    });
  });
}
