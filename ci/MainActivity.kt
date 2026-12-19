package `in`.robotrac.steer

import android.os.Bundle
import android.view.WindowManager
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.hardware.usb.UsbManager
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDeviceConnection
import android.content.Context
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity : FlutterActivity() {
    private var socket: BluetoothSocket? = null
    private var usb: UsbDeviceConnection? = null
    @Volatile private var generation = 0
    private val lock = Any()
    private val buffer = ArrayList<Int>()
    @Volatile private var status = "OFFLINE"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }
    private fun stop() {
        generation++
        try { socket?.close() } catch (_: Exception) {}
        try { usb?.close() } catch (_: Exception) {}
        socket = null
        usb = null
        synchronized(lock) { buffer.clear() }
        status = "OFFLINE"
    }
    private fun append(data: ByteArray, count: Int, token: Int) {
        synchronized(lock) {
            if (token != generation) return
            for (i in 0 until count) {
                if (buffer.size >= 8192) buffer.clear()
                buffer.add(data[i].toInt() and 255)
            }
        }
    }
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "robotrac/gnss_read").setMethodCallHandler { call, result ->
            try {
                val bt = getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager
                val manager = getSystemService(Context.USB_SERVICE) as UsbManager
                when (call.method) {
                    "permission" -> {
                        if (Build.VERSION.SDK_INT >= 31) requestPermissions(arrayOf("android.permission.BLUETOOTH_CONNECT", "android.permission.BLUETOOTH_SCAN"), 41)
                        result.success(null)
                    }
                    "devices" -> {
                        val devices = mutableListOf<Map<String,String>>()
                        try { bt.adapter?.bondedDevices?.forEach { devices.add(mapOf("id" to ("bt:" + it.address), "name" to (it.name ?: it.address))) } } catch (_: SecurityException) {}
                        manager.deviceList.values.forEach { devices.add(mapOf("id" to ("usb:" + it.deviceName), "name" to ("USB " + it.vendorId + ":" + it.productId))) }
                        result.success(devices)
                    }
                    "stop" -> { stop(); result.success(null) }
                    "poll" -> {
                        val bytes = synchronized(lock) { val copy = buffer.toList(); buffer.clear(); copy }
                        result.success(mapOf("status" to status, "bytes" to bytes))
                    }
                    "connect" -> {
                        stop()
                        val id = call.argument<String>("id") ?: error("Missing device")
                        val token = generation
                        if (id.startsWith("bt:")) {
                            val device = bt.adapter?.bondedDevices?.firstOrNull { it.address == id.substring(3) } ?: error("Pair receiver first")
                            val s = device.createRfcommSocketToServiceRecord(UUID.fromString("00001101-0000-1000-8000-00805F9B34FB"))
                            socket = s
                            status = "CONNECTING"
                            Thread {
                                try {
                                    s.connect()
                                    if (token == generation) status = "BLUETOOTH READ ONLY"
                                    val data = ByteArray(1024)
                                    while (token == generation) {
                                        val n = s.inputStream.read(data)
                                        if (n < 0) break
                                        append(data,n,token)
                                    }
                                } catch (_: Exception) {} finally {
                                    try { s.close() } catch (_: Exception) {}
                                    if (token == generation) status = "DISCONNECTED"
                                }
                            }.start()
                        } else if (id.startsWith("usb:")) {
                            val device = manager.deviceList.values.firstOrNull { it.deviceName == id.substring(4) } ?: error("USB disconnected")
                            if (!manager.hasPermission(device)) {
                                val intent = Intent(packageName + ".USB_PERMISSION").setPackage(packageName)
                                manager.requestPermission(device, PendingIntent.getBroadcast(this, 0, intent, PendingIntent.FLAG_IMMUTABLE))
                                result.success("Grant USB permission then reconnect")
                                return@setMethodCallHandler
                            }
                            val iface = (0 until device.interfaceCount).map { device.getInterface(it) }.firstOrNull { i ->
                                (0 until i.endpointCount).any { j -> val e = i.getEndpoint(j); e.direction == UsbConstants.USB_DIR_IN && e.type == UsbConstants.USB_ENDPOINT_XFER_BULK }
                            } ?: error("No USB bulk IN endpoint")
                            val endpoint = (0 until iface.endpointCount).map { iface.getEndpoint(it) }.first { it.direction == UsbConstants.USB_DIR_IN && it.type == UsbConstants.USB_ENDPOINT_XFER_BULK }
                            val c = manager.openDevice(device) ?: error("USB open failed")
                            if (!c.claimInterface(iface, false)) { c.close(); error("USB claim failed") }
                            usb = c
                            status = "USB READ ONLY"
                            Thread {
                                try {
                                    val data = ByteArray(1024)
                                    while (token == generation && manager.deviceList.containsKey(device.deviceName)) {
                                        val n = c.bulkTransfer(endpoint, data, data.size, 500)
                                        if (n > 0) append(data,n,token)
                                    }
                                } catch (_: Exception) {} finally {
                                    try { c.close() } catch (_: Exception) {}
                                    if (token == generation) status = "DISCONNECTED"
                                }
                            }.start()
                        } else error("Unsupported transport")
                        result.success("Read-only connection requested")
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) { result.error("GNSS", "Receiver unavailable or permission denied", null) }
        }
    }
    override fun onStop() { stop(); super.onStop() }
    override fun onDestroy() { stop(); super.onDestroy() }
}
