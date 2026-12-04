package com.example.warkop_ckb_mobile

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.content.ContextCompat
import java.util.UUID
import java.util.concurrent.Executors

object PrinterDiagnostics {
    const val TAG = "CKB_PRINTER_BT"
    private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private val executor = Executors.newSingleThreadExecutor()

    fun maskMac(mac: String?): String {
        if (mac.isNullOrBlank()) return "null"
        val parts = mac.split(":")
        if (parts.size == 6) {
            return "${parts[0]}:${parts[1]}:**:**:${parts[4]}:${parts[5]}"
        }
        if (mac.length <= 6) return mac
        return "${mac.take(4)}****${mac.takeLast(4)}"
    }

    fun logEvent(message: String) {
        Log.i(TAG, message)
    }

    @SuppressLint("MissingPermission")
    fun diagnoseRfcommConnection(
        context: Context,
        macAddress: String,
        callback: (Map<String, Any?>) -> Unit,
    ) {
        executor.execute {
            val maskedMac = maskMac(macAddress)
            val result = linkedMapOf<String, Any?>(
                "maskedMac" to maskedMac,
                "sdkInt" to Build.VERSION.SDK_INT,
            )

            val hasPermission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                ContextCompat.checkSelfPermission(
                    context,
                    Manifest.permission.BLUETOOTH_CONNECT,
                ) == PackageManager.PERMISSION_GRANTED
            } else {
                true
            }
            result["permissionGranted"] = hasPermission
            if (!hasPermission) {
                Log.w(TAG, "diagnose[$maskedMac]: BLUETOOTH_CONNECT permission denied")
                result["status"] = "permission_denied"
                callback(result)
                return@execute
            }

            if (!BluetoothAdapter.checkBluetoothAddress(macAddress)) {
                Log.e(TAG, "diagnose[$maskedMac]: invalid MAC address format")
                result["status"] = "invalid_mac"
                callback(result)
                return@execute
            }

            val bluetoothManager =
                context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
            val adapter = bluetoothManager?.adapter ?: BluetoothAdapter.getDefaultAdapter()
            if (adapter == null) {
                Log.e(TAG, "diagnose[$maskedMac]: BluetoothAdapter unavailable")
                result["status"] = "adapter_unavailable"
                callback(result)
                return@execute
            }

            val isEnabled = adapter.isEnabled
            result["adapterEnabled"] = isEnabled
            if (!isEnabled) {
                Log.w(TAG, "diagnose[$maskedMac]: BluetoothAdapter disabled")
                result["status"] = "adapter_disabled"
                callback(result)
                return@execute
            }

            val bondedDevices = adapter.bondedDevices.orEmpty()
            val matchedDevice = bondedDevices.firstOrNull {
                it.address.equals(macAddress, ignoreCase = true)
            }
            val device: BluetoothDevice = matchedDevice ?: adapter.getRemoteDevice(macAddress)
            val bondState = device.bondState
            val deviceType = when (device.type) {
                BluetoothDevice.DEVICE_TYPE_CLASSIC -> "CLASSIC"
                BluetoothDevice.DEVICE_TYPE_LE -> "LE"
                BluetoothDevice.DEVICE_TYPE_DUAL -> "DUAL"
                else -> "UNKNOWN(${device.type})"
            }
            val uuids = device.uuids?.map { it.uuid.toString() } ?: emptyList()

            result["deviceName"] = device.name
            result["isBonded"] = bondState == BluetoothDevice.BOND_BONDED
            result["bondState"] = bondState
            result["deviceType"] = deviceType
            result["uuids"] = uuids

            Log.i(
                TAG,
                "diagnose[$maskedMac]: name=${device.name}, type=$deviceType, bondState=$bondState, uuids=$uuids",
            )

            if (bondState != BluetoothDevice.BOND_BONDED) {
                Log.w(TAG, "diagnose[$maskedMac]: device not bonded (bondState=$bondState)")
                result["status"] = "device_not_bonded"
                callback(result)
                return@execute
            }

            // Step 1: Test secure RFCOMM with SPP UUID
            val secureAttempt = tryRfcommConnect(
                adapter = adapter,
                device = device,
                maskedMac = maskedMac,
                insecure = false,
            )
            result["secureRfcomm"] = secureAttempt
            if (secureAttempt["connected"] == true) {
                result["status"] = "secure_rfcomm_connected"
                callback(result)
                return@execute
            }

            // Step 2: Test insecure RFCOMM with SPP UUID
            val insecureAttempt = tryRfcommConnect(
                adapter = adapter,
                device = device,
                maskedMac = maskedMac,
                insecure = true,
            )
            result["insecureRfcomm"] = insecureAttempt
            result["status"] = if (insecureAttempt["connected"] == true) {
                "insecure_rfcomm_connected"
            } else {
                "rfcomm_failed"
            }
            callback(result)
        }
    }

    @SuppressLint("MissingPermission")
    private fun tryRfcommConnect(
        adapter: BluetoothAdapter,
        device: BluetoothDevice,
        maskedMac: String,
        insecure: Boolean,
    ): Map<String, Any?> {
        val mode = if (insecure) "insecure" else "secure"
        val startMs = System.currentTimeMillis()
        var socket: BluetoothSocket? = null
        return try {
            socket = if (insecure) {
                device.createInsecureRfcommSocketToServiceRecord(SPP_UUID)
            } else {
                device.createRfcommSocketToServiceRecord(SPP_UUID)
            }
            socket.connect()
            val connected = socket.isConnected
            val elapsedMs = System.currentTimeMillis() - startMs
            Log.i(
                TAG,
                "diagnose[$maskedMac] $mode RFCOMM: isConnected=$connected elapsed=${elapsedMs}ms",
            )
            mapOf(
                "connected" to connected,
                "elapsedMs" to elapsedMs,
            )
        } catch (e: Exception) {
            val elapsedMs = System.currentTimeMillis() - startMs
            Log.e(
                TAG,
                "diagnose[$maskedMac] $mode RFCOMM failed (${elapsedMs}ms): ${e.javaClass.name}: ${e.message}",
                e,
            )
            mapOf(
                "connected" to false,
                "elapsedMs" to elapsedMs,
                "exceptionClass" to e.javaClass.name,
                "exceptionMessage" to e.message,
            )
        } finally {
            try {
                socket?.close()
            } catch (closeErr: Exception) {
                Log.w(
                    TAG,
                    "diagnose[$maskedMac] $mode socket close warning: ${closeErr.javaClass.name}: ${closeErr.message}",
                )
            }
        }
    }
}

