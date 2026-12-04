import 'package:shared_preferences/shared_preferences.dart';

import 'printer_models.dart';

/// Device-level printer preferences shared across all accounts on the same
/// Android installation. Never keyed by user, employee, or cashier ID and
/// never persists runtime connection status.
abstract interface class PrinterPreferencesStorage {
  Future<SavedPrinterConfig?> readConfig();
  Future<void> saveConfig(SavedPrinterConfig config);
  Future<void> clearConfig();
}

class SharedPreferencesPrinterStorage implements PrinterPreferencesStorage {
  const SharedPreferencesPrinterStorage();

  static const _macKey = 'device_printer_mac_address';
  static const _nameKey = 'device_printer_name';
  static const _paperWidthKey = 'device_printer_paper_width_mm';
  static const _codePageKey = 'device_printer_code_page';

  @override
  Future<SavedPrinterConfig?> readConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final mac = prefs.getString(_macKey)?.trim();
    if (mac == null || mac.isEmpty) return null;
    final name = prefs.getString(_nameKey)?.trim() ?? 'Printer Bluetooth';
    final paperWidth = prefs.getInt(_paperWidthKey) ?? 57;
    final codePage = prefs.getString(_codePageKey)?.trim() ?? 'CP437';
    return SavedPrinterConfig(
      macAddress: mac,
      name: name,
      paperWidthMm: paperWidth,
      codePage: codePage.isEmpty ? 'CP437' : codePage,
    );
  }

  @override
  Future<void> saveConfig(SavedPrinterConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_macKey, config.macAddress.trim());
    await prefs.setString(_nameKey, config.name.trim());
    await prefs.setInt(_paperWidthKey, config.paperWidthMm);
    await prefs.setString(_codePageKey, config.codePage);
  }

  @override
  Future<void> clearConfig() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_macKey);
    await prefs.remove(_nameKey);
    await prefs.remove(_paperWidthKey);
    await prefs.remove(_codePageKey);
  }
}
