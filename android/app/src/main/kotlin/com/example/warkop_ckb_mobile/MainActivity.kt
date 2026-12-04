package com.example.warkop_ckb_mobile

import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.warkop_ckb_mobile/device_settings",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openBluetoothSettings" -> {
                    val intent = Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                }
                "getAndroidSdkInt" -> result.success(Build.VERSION.SDK_INT)
                "isPrinterPermissionGranted" ->
                    result.success(BluetoothClassicPrinterManager.hasConnectPermission(applicationContext))
                "isBluetoothEnabled" ->
                    result.success(BluetoothClassicPrinterManager.isBluetoothEnabled(applicationContext))
                "getPairedPrinters" ->
                    result.success(BluetoothClassicPrinterManager.getPairedDevices(applicationContext))
                "isPrinterConnected" ->
                    result.success(BluetoothClassicPrinterManager.isConnected())
                "connectPrinter" -> {
                    val macAddress = call.argument<String>("macAddress") ?: ""
                    BluetoothClassicPrinterManager.connect(
                        context = applicationContext,
                        macAddress = macAddress,
                    ) { response ->
                        runOnUiThread {
                            result.success(response)
                        }
                    }
                }
                "disconnectPrinter" -> {
                    BluetoothClassicPrinterManager.disconnect { ok ->
                        runOnUiThread {
                            result.success(ok)
                        }
                    }
                }
                "writePrinterBytes" -> {
                    val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                    BluetoothClassicPrinterManager.writeBytes(bytes) { ok ->
                        runOnUiThread {
                            result.success(ok)
                        }
                    }
                }
                "logPrinterEvent" -> {
                    val message = call.argument<String>("message") ?: ""
                    if (message.isNotBlank()) {
                        PrinterDiagnostics.logEvent(message)
                    }
                    result.success(true)
                }
                "diagnosePrinterConnection" -> {
                    val macAddress = call.argument<String>("macAddress") ?: ""
                    PrinterDiagnostics.diagnoseRfcommConnection(
                        context = applicationContext,
                        macAddress = macAddress,
                    ) { diagnosticResult ->
                        runOnUiThread {
                            result.success(diagnosticResult)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
