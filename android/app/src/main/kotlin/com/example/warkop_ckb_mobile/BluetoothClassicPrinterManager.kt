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
import java.io.IOException
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.Executors

object BluetoothClassicPrinterManager {
    private const val TAG = PrinterDiagnostics.TAG
    private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private val executor = Executors.newSingleThreadExecutor()

    private val lock = Any()
    private var activeSocket: BluetoothSocket? = null
    private var activeOutputStream: OutputStream? = null
    private var activeMacAddress: String? = null

    fun hasConnectPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.BLUETOOTH_CONNECT,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun getAdapter(context: Context): BluetoothAdapter? {
        val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter ?: BluetoothAdapter.getDefaultAdapter()
    }

    fun isBluetoothEnabled(context: Context): Boolean {
        return getAdapter(context)?.isEnabled == true
    }

    @SuppressLint("MissingPermission")
    fun getPairedDevices(context: Context): List<Map<String, String>> {
        if (!hasConnectPermission(context)) return emptyList()
        val adapter = getAdapter(context) ?: return emptyList()
        if (!adapter.isEnabled) return emptyList()
        return adapter.bondedDevices
            .orEmpty()
            .map { device ->
                mapOf(
                    "name" to (device.name ?: ""),
                    "macAddress" to device.address,
                )
            }
    }

    fun isConnected(): Boolean {
        synchronized(lock) {
            return activeSocket?.isConnected == true && activeOutputStream != null
        }
    }

    @SuppressLint("MissingPermission")
    fun connect(
        context: Context,
        macAddress: String,
        callback: (Map<String, Any?>) -> Unit,
    ) {
        executor.execute {
            val maskedMac = PrinterDiagnostics.maskMac(macAddress)
            if (!hasConnectPermission(context)) {
                Log.w(TAG, "connect[$maskedMac]: BLUETOOTH_CONNECT denied")
                callback(
                    mapOf(
                        "connected" to false,
                        "reason" to "permission_denied",
                        "message" to "Izin Bluetooth tidak diberikan.",
                    ),
                )
                return@execute
            }

            if (!BluetoothAdapter.checkBluetoothAddress(macAddress)) {
                Log.e(TAG, "connect[$maskedMac]: invalid MAC address")
                callback(
                    mapOf(
                        "connected" to false,
                        "reason" to "invalid_mac",
                        "message" to "Alamat MAC printer tidak valid.",
                    ),
                )
                return@execute
            }

            val adapter = getAdapter(context)
            if (adapter == null || !adapter.isEnabled) {
                Log.w(TAG, "connect[$maskedMac]: BluetoothAdapter unavailable or disabled")
                callback(
                    mapOf(
                        "connected" to false,
                        "reason" to "adapter_disabled",
                        "message" to "Bluetooth Android tidak aktif.",
                    ),
                )
                return@execute
            }

            closeActiveSocketInternal()

            val bondedMatch = adapter.bondedDevices
                .orEmpty()
                .firstOrNull { it.address.equals(macAddress, ignoreCase = true) }
            val device: BluetoothDevice = bondedMatch ?: adapter.getRemoteDevice(macAddress)
            if (device.bondState != BluetoothDevice.BOND_BONDED) {
                Log.w(TAG, "connect[$maskedMac]: device not bonded (bondState=${device.bondState})")
                callback(
                    mapOf(
                        "connected" to false,
                        "reason" to "device_not_bonded",
                        "message" to "Printer belum dipasangkan di Pengaturan Bluetooth Android.",
                    ),
                )
                return@execute
            }

            // Try secure RFCOMM SPP first, then fallback to insecure RFCOMM SPP if needed.
            // Intentionally avoid adapter.cancelDiscovery() because it requires BLUETOOTH_SCAN on Android 12+.
            var lastError: Exception? = null
            for (insecure in listOf(false, true)) {
                val mode = if (insecure) "insecure" else "secure"
                var socket: BluetoothSocket? = null
                try {
                    socket = if (insecure) {
                        device.createInsecureRfcommSocketToServiceRecord(SPP_UUID)
                    } else {
                        device.createRfcommSocketToServiceRecord(SPP_UUID)
                    }
                    socket.connect()
                    if (socket.isConnected) {
                        val stream = socket.outputStream
                        synchronized(lock) {
                            activeSocket = socket
                            activeOutputStream = stream
                            activeMacAddress = device.address
                        }
                        Log.i(TAG, "connect[$maskedMac]: $mode RFCOMM connected")
                        callback(
                            mapOf(
                                "connected" to true,
                                "mode" to mode,
                            ),
                        )
                        return@execute
                    } else {
                        Log.w(TAG, "connect[$maskedMac]: $mode socket.connect() returned but isConnected=false")
                        socket.close()
                    }
                } catch (e: Exception) {
                    lastError = e
                    Log.e(
                        TAG,
                        "connect[$maskedMac]: $mode RFCOMM failed: ${e.javaClass.name}: ${e.message}",
                        e,
                    )
                    try {
                        socket?.close()
                    } catch (_: Exception) {
                    }
                }
            }

            callback(
                mapOf(
                    "connected" to false,
                    "reason" to "rfcomm_failed",
                    "exceptionClass" to lastError?.javaClass?.name,
                    "exceptionMessage" to lastError?.message,
                    "message" to "Gagal membuka koneksi RFCOMM ke printer.",
                ),
            )
        }
    }

    fun disconnect(callback: (Boolean) -> Unit) {
        executor.execute {
            closeActiveSocketInternal()
            callback(true)
        }
    }

    fun writeBytes(
        bytes: ByteArray,
        callback: (Boolean) -> Unit,
    ) {
        executor.execute {
            val stream: OutputStream?
            val maskedMac: String
            synchronized(lock) {
                stream = activeOutputStream
                maskedMac = PrinterDiagnostics.maskMac(activeMacAddress)
            }
            if (stream == null) {
                Log.w(TAG, "writeBytes[$maskedMac]: no active outputStream")
                callback(false)
                return@execute
            }

            try {
                val chunkSize = 4096
                var offset = 0
                while (offset < bytes.size) {
                    val end = minOf(offset + chunkSize, bytes.size)
                    stream.write(bytes, offset, end - offset)
                    stream.flush()
                    offset = end
                }
                Log.i(TAG, "writeBytes[$maskedMac]: wrote ${bytes.size} bytes")
                callback(true)
            } catch (e: IOException) {
                Log.e(
                    TAG,
                    "writeBytes[$maskedMac]: failed: ${e.javaClass.name}: ${e.message}",
                    e,
                )
                closeActiveSocketInternal()
                callback(false)
            } catch (e: Exception) {
                Log.e(
                    TAG,
                    "writeBytes[$maskedMac]: failed: ${e.javaClass.name}: ${e.message}",
                    e,
                )
                closeActiveSocketInternal()
                callback(false)
            }
        }
    }

    private fun closeActiveSocketInternal() {
        synchronized(lock) {
            val maskedMac = PrinterDiagnostics.maskMac(activeMacAddress)
            try {
                activeOutputStream?.close()
            } catch (_: Exception) {
            }
            try {
                activeSocket?.close()
            } catch (_: Exception) {
            }
            if (activeSocket != null || activeOutputStream != null) {
                Log.i(TAG, "disconnect[$maskedMac]: closed active socket")
            }
            activeOutputStream = null
            activeSocket = null
            activeMacAddress = null
        }
    }
}

