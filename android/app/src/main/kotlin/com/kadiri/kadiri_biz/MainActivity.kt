package com.kadiri.kadiri_biz

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "kadiri/sms"
    private val smsRequestCode = 4021
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasSmsPermission())
                    "requestPermission" -> {
                        if (hasSmsPermission()) {
                            result.success(true)
                        } else if (pendingResult != null) {
                            result.error("busy", "A permission request is already open", null)
                        } else {
                            pendingResult = result
                            requestPermissions(arrayOf(Manifest.permission.READ_SMS), smsRequestCode)
                        }
                    }
                    "readMpesa" -> {
                        val since = (call.argument<Number>("since") ?: 0).toLong()
                        Thread {
                            try {
                                val rows = readMpesa(since)
                                runOnUiThread { result.success(rows) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("read_failed", e.message, null) }
                            }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasSmsPermission(): Boolean =
        checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == smsRequestCode) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingResult?.success(granted)
            pendingResult = null
        }
    }

    // Only messages from the last while whose sender looks like MPESA are returned.
    private fun readMpesa(since: Long): List<Map<String, Any>> {
        val out = ArrayList<Map<String, Any>>()
        val cursor = contentResolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("address", "body", "date"),
            "date > ?",
            arrayOf(since.toString()),
            "date DESC"
        ) ?: return out
        cursor.use {
            val addressCol = it.getColumnIndexOrThrow("address")
            val bodyCol = it.getColumnIndexOrThrow("body")
            val dateCol = it.getColumnIndexOrThrow("date")
            while (it.moveToNext() && out.size < 500) {
                val address = (it.getString(addressCol) ?: "").uppercase().replace("-", "").replace(" ", "")
                if (address.contains("MPESA")) {
                    out.add(mapOf("body" to (it.getString(bodyCol) ?: ""), "date" to it.getLong(dateCol)))
                }
            }
        }
        return out
    }
}
