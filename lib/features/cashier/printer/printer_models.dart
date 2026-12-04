import 'package:flutter/foundation.dart';

enum BluetoothPermissionState { unknown, granted, denied, permanentlyDenied }

enum PrinterConnectionStatus {
  notConfigured,
  disconnected,
  connecting,
  connected,
  connectionFailed,
}

enum TestPrintOutcome {
  idle,
  notConnected,
  connectionFailed,
  sendFailed,
  bytesAccepted,
  verifiedByOperator,
}

@immutable
final class PairedBluetoothDevice {
  const PairedBluetoothDevice({required this.name, required this.macAddress});

  final String name;
  final String macAddress;

  String get displayName => name.trim().isEmpty ? 'Perangkat Bluetooth' : name;

  /// Partially masks the MAC address for presentation (`AA:BB:**:**:EE:FF`).
  String get maskedMacAddress {
    final parts = macAddress.split(':');
    if (parts.length == 6) {
      return '${parts[0]}:${parts[1]}:**:**:${parts[4]}:${parts[5]}';
    }
    if (macAddress.length <= 6) return macAddress;
    return '${macAddress.substring(0, 4)}****${macAddress.substring(macAddress.length - 4)}';
  }

  @override
  bool operator ==(Object other) =>
      other is PairedBluetoothDevice &&
      other.macAddress.toUpperCase() == macAddress.toUpperCase();

  @override
  int get hashCode => macAddress.toUpperCase().hashCode;
}

@immutable
final class SavedPrinterConfig {
  const SavedPrinterConfig({
    required this.macAddress,
    required this.name,
    this.paperWidthMm = 57,
    this.codePage = 'CP437',
  });

  final String macAddress;
  final String name;
  final int paperWidthMm;
  final String codePage;

  @override
  bool operator ==(Object other) =>
      other is SavedPrinterConfig &&
      other.macAddress.toUpperCase() == macAddress.toUpperCase() &&
      other.name == name &&
      other.paperWidthMm == paperWidthMm &&
      other.codePage == codePage;

  @override
  int get hashCode =>
      Object.hash(macAddress.toUpperCase(), name, paperWidthMm, codePage);
}

@immutable
final class PrinterState {
  const PrinterState({
    this.permissionState = BluetoothPermissionState.unknown,
    this.isBluetoothEnabled,
    this.isLoadingDevices = false,
    this.pairedDevices = const [],
    this.savedConfig,
    this.connectionStatus = PrinterConnectionStatus.notConfigured,
    this.isSavedDeviceMissingFromPaired = false,
    this.testPrintOutcome = TestPrintOutcome.idle,
    this.errorMessage,
    this.isBusy = false,
  });

  final BluetoothPermissionState permissionState;
  final bool? isBluetoothEnabled;
  final bool isLoadingDevices;
  final List<PairedBluetoothDevice> pairedDevices;
  final SavedPrinterConfig? savedConfig;
  final PrinterConnectionStatus connectionStatus;
  final bool isSavedDeviceMissingFromPaired;
  final TestPrintOutcome testPrintOutcome;
  final String? errorMessage;
  final bool isBusy;

  bool get isConnected => connectionStatus == PrinterConnectionStatus.connected;

  PrinterState copyWith({
    BluetoothPermissionState? permissionState,
    bool? Function()? isBluetoothEnabled,
    bool? isLoadingDevices,
    List<PairedBluetoothDevice>? pairedDevices,
    SavedPrinterConfig? Function()? savedConfig,
    PrinterConnectionStatus? connectionStatus,
    bool? isSavedDeviceMissingFromPaired,
    TestPrintOutcome? testPrintOutcome,
    String? Function()? errorMessage,
    bool? isBusy,
  }) {
    return PrinterState(
      permissionState: permissionState ?? this.permissionState,
      isBluetoothEnabled: isBluetoothEnabled != null
          ? isBluetoothEnabled()
          : this.isBluetoothEnabled,
      isLoadingDevices: isLoadingDevices ?? this.isLoadingDevices,
      pairedDevices: pairedDevices ?? this.pairedDevices,
      savedConfig: savedConfig != null ? savedConfig() : this.savedConfig,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      isSavedDeviceMissingFromPaired:
          isSavedDeviceMissingFromPaired ?? this.isSavedDeviceMissingFromPaired,
      testPrintOutcome: testPrintOutcome ?? this.testPrintOutcome,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      isBusy: isBusy ?? this.isBusy,
    );
  }
}
