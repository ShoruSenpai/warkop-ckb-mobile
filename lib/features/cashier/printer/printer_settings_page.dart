import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../app/workspace/workspace_resolver.dart';
import '../../../shared/icons/app_icons.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_radius.dart';
import '../../../shared/theme/app_spacing.dart';
import 'printer_controller.dart';
import 'printer_models.dart';

const _warningAmber = Color(0xFFD97706);

class PrinterSettingsPage extends ConsumerStatefulWidget {
  const PrinterSettingsPage({super.key});

  @override
  ConsumerState<PrinterSettingsPage> createState() =>
      _PrinterSettingsPageState();
}

class _PrinterSettingsPageState extends ConsumerState<PrinterSettingsPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(
      () => ref
          .read(printerControllerProvider.notifier)
          .loadAndMaybeReconnect(requestPermissionIfNeeded: false),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref
          .read(printerControllerProvider.notifier)
          .loadAndMaybeReconnect(requestPermissionIfNeeded: false);
    }
  }

  void _navigateBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(cashierPosRoute);
    }
  }

  Future<void> _confirmUseWithoutPrinter() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Gunakan tanpa printer?'),
          content: const Text(
            'Printer struk terpilih akan dihapus dari perangkat ini. '
            'Transaksi kasir tetap berjalan seperti biasa tanpa mencetak struk.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Ya, Tanpa Printer'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      await ref.read(printerControllerProvider.notifier).useWithoutPrinter();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(printerControllerProvider);
    final controller = ref.read(printerControllerProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _PrinterTopBar(
              state: state,
              onBack: _navigateBack,
              onRefresh: state.isLoadingDevices || state.isBusy
                  ? null
                  : controller.refreshDevices,
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: controller.refreshDevices,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.x4),
                  children: [
                    _ActivePrinterSummaryCard(
                      state: state,
                      onTestPrint: state.isConnected && !state.isBusy
                          ? controller.runDiagnosticTestPrint
                          : null,
                      onDisconnect: state.isConnected && !state.isBusy
                          ? controller.disconnect
                          : null,
                      onVerifyPrint: controller.markTestPrintVerified,
                    ),
                    if (state.errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.x3),
                      _InlineNoticeBanner(
                        icon: AppIcons.warning,
                        color: AppColors.error,
                        backgroundColor: const Color(0xFFFDF2F2),
                        title: 'Perhatian',
                        message: state.errorMessage!,
                      ),
                    ],
                    if (state.isSavedDeviceMissingFromPaired) ...[
                      const SizedBox(height: AppSpacing.x3),
                      _InlineNoticeBanner(
                        icon: AppIcons.warning,
                        color: _warningAmber,
                        backgroundColor: const Color(0xFFFFF8EB),
                        title: 'Printer tersimpan tidak lagi terpasang',
                        message:
                            'Printer ${state.savedConfig?.name ?? ''} tidak ditemukan di daftar perangkat Bluetooth yang dipasangkan. '
                            'Pasangkan ulang di Pengaturan Bluetooth Android atau pilih perangkat lain.',
                      ),
                    ],
                    const SizedBox(height: AppSpacing.x4),
                    _BluetoothSectionHeader(
                      onOpenBluetoothSettings: controller.openBluetoothSettings,
                    ),
                    const SizedBox(height: AppSpacing.x2),
                    _PairedDevicesBody(
                      state: state,
                      onRequestPermission: controller.refreshDevices,
                      onOpenAppSettings: controller.openAppSettingsPage,
                      onOpenBluetoothSettings: controller.openBluetoothSettings,
                      onRefresh: controller.refreshDevices,
                      onConnect: controller.connectDevice,
                      onDisconnect: controller.disconnect,
                      onTestPrint: controller.runDiagnosticTestPrint,
                    ),
                    const SizedBox(height: AppSpacing.x6),
                    if (state.savedConfig != null)
                      OutlinedButton.icon(
                        onPressed: state.isBusy
                            ? null
                            : _confirmUseWithoutPrinter,
                        icon: const FaIcon(AppIcons.powerOff, size: 14),
                        label: const Text('Gunakan tanpa printer'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.slate,
                          side: const BorderSide(color: AppColors.line),
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.x3,
                            horizontal: AppSpacing.x4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrinterTopBar extends StatelessWidget {
  const _PrinterTopBar({
    required this.state,
    required this.onBack,
    required this.onRefresh,
  });

  final PrinterState state;
  final VoidCallback onBack;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final btStatusLabel = switch (state.permissionState) {
      BluetoothPermissionState.denied ||
      BluetoothPermissionState.permanentlyDenied => 'Izin Diperlukan',
      _ => switch (state.isBluetoothEnabled) {
        true => 'Bluetooth Aktif',
        false => 'Bluetooth Nonaktif',
        null => 'Memeriksa...',
      },
    };

    final btStatusColor =
        state.permissionState == BluetoothPermissionState.granted &&
            state.isBluetoothEnabled == true
        ? AppColors.statusSuccess
        : _warningAmber;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x3,
        vertical: AppSpacing.x2,
      ),
      decoration: const BoxDecoration(
        color: AppColors.cardSurface,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            tooltip: 'Kembali ke Kasir',
            icon: const FaIcon(AppIcons.back, size: 18),
          ),
          const SizedBox(width: AppSpacing.x1),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Printer Struk',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    FaIcon(AppIcons.bluetooth, size: 12, color: btStatusColor),
                    const SizedBox(width: 6),
                    Text(
                      btStatusLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: btStatusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onRefresh,
            icon: state.isLoadingDevices
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const FaIcon(AppIcons.refresh, size: 14),
            label: const Text('Muat Ulang'),
          ),
        ],
      ),
    );
  }
}

class _ActivePrinterSummaryCard extends StatelessWidget {
  const _ActivePrinterSummaryCard({
    required this.state,
    required this.onTestPrint,
    required this.onDisconnect,
    required this.onVerifyPrint,
  });

  final PrinterState state;
  final VoidCallback? onTestPrint;
  final VoidCallback? onDisconnect;
  final ValueChanged<bool> onVerifyPrint;

  @override
  Widget build(BuildContext context) {
    final saved = state.savedConfig;
    final (
      statusLabel,
      statusColor,
      statusBg,
    ) = switch (state.connectionStatus) {
      PrinterConnectionStatus.connected => (
        'Terhubung',
        AppColors.statusSuccess,
        const Color(0xFFEAF7EF),
      ),
      PrinterConnectionStatus.connecting => (
        'Menghubungkan...',
        AppColors.primary,
        AppColors.softPrimary,
      ),
      PrinterConnectionStatus.connectionFailed => (
        'Gagal Terhubung',
        AppColors.error,
        const Color(0xFFFDF2F2),
      ),
      PrinterConnectionStatus.disconnected => (
        'Terputus',
        _warningAmber,
        const Color(0xFFFFF8EB),
      ),
      PrinterConnectionStatus.notConfigured => (
        'Belum Diatur',
        AppColors.slate,
        AppColors.background,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.x4),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                alignment: Alignment.center,
                child: FaIcon(AppIcons.printer, size: 18, color: statusColor),
              ),
              const SizedBox(width: AppSpacing.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      saved?.name ?? 'Belum ada printer terpilih',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      saved == null
                          ? 'Mode kasir berjalan tanpa printer struk.'
                          : 'Kertas ${saved.paperWidthMm}mm • ${saved.codePage} • Pengaturan perangkat',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.slate),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (saved != null && state.isConnected) ...[
            const SizedBox(height: AppSpacing.x3),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onTestPrint,
                    icon: const FaIcon(AppIcons.printer, size: 14),
                    label: const Text('Test Print'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.x2),
                OutlinedButton(
                  onPressed: onDisconnect,
                  child: const Text('Putuskan'),
                ),
              ],
            ),
          ],
          if (state.testPrintOutcome == TestPrintOutcome.bytesAccepted) ...[
            const SizedBox(height: AppSpacing.x3),
            Container(
              padding: const EdgeInsets.all(AppSpacing.x3),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8EB),
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: _warningAmber.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Data test print telah dikirim ke printer.',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Apakah struk tes keluar dan terbaca dengan benar?',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.slate),
                  ),
                  const SizedBox(height: AppSpacing.x2),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: () => onVerifyPrint(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.statusSuccess,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Ya, Tercetak'),
                      ),
                      const SizedBox(width: AppSpacing.x2),
                      OutlinedButton(
                        onPressed: () => onVerifyPrint(false),
                        child: const Text('Tidak Tercetak'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (state.testPrintOutcome ==
              TestPrintOutcome.verifiedByOperator) ...[
            const SizedBox(height: AppSpacing.x3),
            const _InlineNoticeBanner(
              icon: AppIcons.solidCircleCheck,
              color: AppColors.statusSuccess,
              backgroundColor: Color(0xFFEAF7EF),
              title: 'Test Print Terverifikasi',
              message: 'Printer siap digunakan untuk mencetak struk.',
            ),
          ],
        ],
      ),
    );
  }
}

class _BluetoothSectionHeader extends StatelessWidget {
  const _BluetoothSectionHeader({required this.onOpenBluetoothSettings});

  final VoidCallback onOpenBluetoothSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Perangkat yang sudah dipasangkan',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
        ),
        TextButton(
          onPressed: onOpenBluetoothSettings,
          child: const Text('Buka Pengaturan Bluetooth'),
        ),
      ],
    );
  }
}

class _PairedDevicesBody extends StatelessWidget {
  const _PairedDevicesBody({
    required this.state,
    required this.onRequestPermission,
    required this.onOpenAppSettings,
    required this.onOpenBluetoothSettings,
    required this.onRefresh,
    required this.onConnect,
    required this.onDisconnect,
    required this.onTestPrint,
  });

  final PrinterState state;
  final VoidCallback onRequestPermission;
  final VoidCallback onOpenAppSettings;
  final VoidCallback onOpenBluetoothSettings;
  final VoidCallback onRefresh;
  final ValueChanged<PairedBluetoothDevice> onConnect;
  final VoidCallback onDisconnect;
  final VoidCallback onTestPrint;

  @override
  Widget build(BuildContext context) {
    if (state.permissionState == BluetoothPermissionState.denied) {
      return _ActionStateCard(
        icon: AppIcons.bluetooth,
        title: 'Izin Bluetooth Diperlukan',
        message: 'Aplikasi membutuhkan izin Bluetooth untuk membaca daftar printer yang sudah dipasangkan dan menghubungkan ke printer.',
        primaryLabel: 'Izinkan Bluetooth',
        onPrimary: onRequestPermission,
      );
    }

    if (state.permissionState == BluetoothPermissionState.permanentlyDenied) {
      return _ActionStateCard(
        icon: AppIcons.warning,
        title: 'Izin Bluetooth Ditolak Permanen',
        message: 'Aktifkan izin Perangkat Sekitar / Bluetooth di Pengaturan Aplikasi Android agar printer dapat dihubungkan.',
        primaryLabel: 'Buka Pengaturan Aplikasi',
        onPrimary: onOpenAppSettings,
      );
    }

    if (state.isBluetoothEnabled == false) {
      return _ActionStateCard(
        icon: AppIcons.bluetooth,
        title: 'Bluetooth Tidak Aktif',
        message: 'Nyalakan Bluetooth Android terlebih dahulu, lalu kembali ke halaman ini.',
        primaryLabel: 'Buka Pengaturan Bluetooth',
        onPrimary: onOpenBluetoothSettings,
        secondaryLabel: 'Muat Ulang',
        onSecondary: onRefresh,
      );
    }

    if (state.isLoadingDevices && state.pairedDevices.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.x6),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (state.pairedDevices.isEmpty) {
      return _ActionStateCard(
        icon: AppIcons.printer,
        title: 'Belum Ada Perangkat Terpasang',
        message:
            '1. Nyalakan printer thermal Algoo AT-58XA.\n'
            '2. Pasangkan (pair) printer melalui Pengaturan Bluetooth Android.\n'
            '3. Kembali ke halaman ini lalu tekan Muat Ulang.',
        primaryLabel: 'Buka Pengaturan Bluetooth',
        onPrimary: onOpenBluetoothSettings,
        secondaryLabel: 'Muat Ulang',
        onSecondary: onRefresh,
      );
    }

    final savedMac = state.savedConfig?.macAddress.toUpperCase();

    return Column(
      children: state.pairedDevices.map((device) {
        final isSelected = savedMac == device.macAddress.toUpperCase();
        final isConnected = isSelected && state.isConnected;
        final isConnecting =
            state.isBusy &&
            state.connectionStatus == PrinterConnectionStatus.connecting;

        return Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.x2),
          padding: const EdgeInsets.all(AppSpacing.x3),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(
              color: isConnected
                  ? AppColors.statusSuccess
                  : isSelected
                  ? AppColors.primary
                  : AppColors.line,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isConnected
                      ? const Color(0xFFEAF7EF)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                alignment: Alignment.center,
                child: FaIcon(
                  AppIcons.printer,
                  size: 16,
                  color: isConnected
                      ? AppColors.statusSuccess
                      : AppColors.slate,
                ),
              ),
              const SizedBox(width: AppSpacing.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            device.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                          ),
                        ),
                        if (isConnected) ...[
                          const SizedBox(width: 6),
                          const _SmallBadge(
                            label: 'Terhubung',
                            color: AppColors.statusSuccess,
                            backgroundColor: Color(0xFFEAF7EF),
                          ),
                        ] else if (isSelected) ...[
                          const SizedBox(width: 6),
                          const _SmallBadge(
                            label: 'Terpilih',
                            color: AppColors.primary,
                            backgroundColor: AppColors.softPrimary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      device.maskedMacAddress,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.slate),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.x2),
              if (isConnected)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: state.isBusy ? null : onTestPrint,
                      child: const Text('Test'),
                    ),
                    OutlinedButton(
                      onPressed: state.isBusy ? null : onDisconnect,
                      child: const Text('Putuskan'),
                    ),
                  ],
                )
              else
                FilledButton(
                  onPressed: state.isBusy || isConnecting
                      ? null
                      : () => onConnect(device),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Hubungkan'),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  const _SmallBadge({
    required this.label,
    required this.color,
    required this.backgroundColor,
  });

  final String label;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _InlineNoticeBanner extends StatelessWidget {
  const _InlineNoticeBanner({
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.title,
    required this.message,
  });

  final FaIconData icon;
  final Color color;
  final Color backgroundColor;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.x3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: FaIcon(icon, size: 15, color: color),
          ),
          const SizedBox(width: AppSpacing.x2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.slate),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionStateCard extends StatelessWidget {
  const _ActionStateCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final FaIconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.x4),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          FaIcon(icon, size: 28, color: AppColors.slate),
          const SizedBox(height: AppSpacing.x3),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.x1),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.slate),
          ),
          const SizedBox(height: AppSpacing.x3),
          Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x2,
            alignment: WrapAlignment.center,
            children: [
              FilledButton(
                onPressed: onPrimary,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: Text(primaryLabel),
              ),
              if (secondaryLabel != null && onSecondary != null)
                OutlinedButton(
                  onPressed: onSecondary,
                  child: Text(secondaryLabel!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
