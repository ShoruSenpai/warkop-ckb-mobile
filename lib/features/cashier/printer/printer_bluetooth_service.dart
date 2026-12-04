import 'dart:async';
import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'printer_models.dart';

abstract interface class PrinterBluetoothService {
  Future<BluetoothPermissionState> checkPermissionStatus();
  Future<BluetoothPermissionState> requestPermission();
  Future<bool> isBluetoothEnabled();
  Future<List<PairedBluetoothDevice>> getPairedDevices();
  Future<bool> isConnected();
  Future<bool> connect(String macAddress);
  Future<bool> disconnect();
  Future<bool> writeBytes(List<int> bytes);
  Future<void> openBluetoothSettings();
  Future<void> openAppSettingsPage();
  Future<List<int>> buildDiagnosticTestBytes({
    int paperWidthMm = 58,
    String codePage = 'CP437',
  });
}

class AndroidPrinterBluetoothService implements PrinterBluetoothService {
  const AndroidPrinterBluetoothService();

  static const _channel = MethodChannel(
    'com.example.warkop_ckb_mobile/device_settings',
  );
  static const _connectTimeout = Duration(seconds: 12);

  Future<bool> _requiresRuntimeConnectPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final sdk = await _channel.invokeMethod<int>('getAndroidSdkInt');
      return (sdk ?? 31) >= 31;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  @override
  Future<BluetoothPermissionState> checkPermissionStatus() async {
    if (!Platform.isAndroid) return BluetoothPermissionState.granted;
    if (!await _requiresRuntimeConnectPermission()) {
      return BluetoothPermissionState.granted;
    }
    try {
      final granted =
          await _channel.invokeMethod<bool>('isPrinterPermissionGranted') ??
          false;
      if (granted) return BluetoothPermissionState.granted;
    } on PlatformException {
      // Fall back to permission_handler status check below.
    } on MissingPluginException {
      return BluetoothPermissionState.denied;
    }
    final status = await Permission.bluetoothConnect.status;
    return _mapPermissionStatus(status);
  }

  @override
  Future<BluetoothPermissionState> requestPermission() async {
    if (!Platform.isAndroid) return BluetoothPermissionState.granted;
    if (!await _requiresRuntimeConnectPermission()) {
      return BluetoothPermissionState.granted;
    }
    final status = await Permission.bluetoothConnect.request();
    return _mapPermissionStatus(status);
  }

  BluetoothPermissionState _mapPermissionStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return BluetoothPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return BluetoothPermissionState.permanentlyDenied;
    }
    return BluetoothPermissionState.denied;
  }

  @override
  Future<bool> isBluetoothEnabled() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isBluetoothEnabled') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<List<PairedBluetoothDevice>> getPairedDevices() async {
    if (!Platform.isAndroid) return const [];
    try {
      final raw = await _channel.invokeListMethod<Map<Object?, Object?>>(
        'getPairedPrinters',
      );
      if (raw == null) return const [];
      return raw
          .map(
            (entry) => PairedBluetoothDevice(
              name: (entry['name'] as String?) ?? '',
              macAddress: (entry['macAddress'] as String?) ?? '',
            ),
          )
          .where((device) => device.macAddress.trim().isNotEmpty)
          .toList(growable: false);
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Future<bool> isConnected() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isPrinterConnected') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> connect(String macAddress) async {
    if (!Platform.isAndroid) return false;
    try {
      final response = await _channel
          .invokeMapMethod<Object?, Object?>('connectPrinter', {
            'macAddress': macAddress,
          })
          .timeout(
            _connectTimeout,
            onTimeout: () => const {'connected': false},
          );
      return response?['connected'] == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> disconnect() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('disconnectPrinter') ?? true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return true;
    }
  }

  @override
  Future<bool> writeBytes(List<int> bytes) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('writePrinterBytes', {
            'bytes': Uint8List.fromList(bytes),
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> openBluetoothSettings() async {
    await _channel.invokeMethod<bool>('openBluetoothSettings');
  }

  @override
  Future<void> openAppSettingsPage() async {
    await openAppSettings();
  }

  @override
  Future<List<int>> buildDiagnosticTestBytes({
    int paperWidthMm = 57,
    String codePage = 'CP437',
  }) async {
    final profile = await CapabilityProfile.load();
    final paperSize = paperWidthMm >= 80 ? PaperSize.mm80 : PaperSize.mm58;
    final generator = Generator(paperSize, profile);
    final stylesCenterBold = PosStyles(
      align: PosAlign.center,
      bold: true,
      fontType: PosFontType.fontB,
      codeTable: codePage,
    );
    final stylesCenter = PosStyles(
      align: PosAlign.center,
      fontType: PosFontType.fontB,
      codeTable: codePage,
    );

    final bytes = <int>[];
    bytes.addAll(generator.reset());
    bytes.addAll(generator.setGlobalFont(PosFontType.fontB));
    bytes.addAll(generator.text('WARKOP CAK KEBO', styles: stylesCenterBold));
    bytes.addAll(generator.text('ALGOO AT-58XA', styles: stylesCenter));
    bytes.addAll(generator.text('BLUETOOTH TEST', styles: stylesCenter));
    bytes.addAll(generator.text('RPN02N', styles: stylesCenter));
    bytes.addAll(
      generator.text('CONNECTION SUCCESSFUL', styles: stylesCenterBold),
    );
    bytes.addAll(generator.feed(1));
    return bytes;
  }
}
