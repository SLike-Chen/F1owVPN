package com.orban.ikev2_vpn

import android.content.Context
import android.net.TrafficStats
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

class TrafficStreamHandler(private val context: Context) : EventChannel.StreamHandler {
    private var eventSink: EventChannel.EventSink? = null
    // Copyright (C) 2026 Orban
    private val handler = Handler(Looper.getMainLooper())
    private val uid = android.os.Process.myUid()

    private var startRxBytes: Long = 0
    private var startTxBytes: Long = 0
    private var startTime: Long = 0

    val prefs = context.getSharedPreferences("vpn_traffic_prefs", Context.MODE_PRIVATE)

    private val trafficRunnable =
            object : Runnable {
                override fun run() {
                    val currentRxBytes = TrafficStats.getUidRxBytes(uid)
                    val currentTxBytes = TrafficStats.getUidTxBytes(uid)
                    val now = System.currentTimeMillis()

                    val duration = (now - startTime) / 1000L
                    val totalDownload = currentRxBytes - startRxBytes
                    val totalUpload = currentTxBytes - startTxBytes
                    val downloadSpeed = totalDownload / (if (duration == 0L) 1L else duration)
                    val uploadSpeed = totalUpload / (if (duration == 0L) 1L else duration)

                    val trafficData =
                            mapOf(
                                    "uploadSpeed" to uploadSpeed,
                                    "downloadSpeed" to downloadSpeed,
                                    "totalUpload" to totalUpload,
                                    "totalDownload" to totalDownload,
                                    "duration" to duration
                            )

                    eventSink?.success(trafficData)
                    handler.postDelayed(this, 1000)
                }
            }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events

        val prefs = context.getSharedPreferences("vpn_traffic_prefs", Context.MODE_PRIVATE)
        startRxBytes = prefs.getLong("startRx", -1)
        startTxBytes = prefs.getLong("startTx", -1)
        startTime = prefs.getLong("startTime", -1)

        val currentRx = TrafficStats.getUidRxBytes(uid)
        val currentTx = TrafficStats.getUidTxBytes(uid)
        val now = System.currentTimeMillis()

        if (startRxBytes == -1L || startTxBytes == -1L || startTime == -1L) {
            startRxBytes = currentRx
            startTxBytes = currentTx
            startTime = now

            prefs.edit()
                    .putLong("startRx", startRxBytes)
                    .putLong("startTx", startTxBytes)
                    .putLong("startTime", startTime)
                    .apply()
        }

        handler.post(trafficRunnable)
    }

    override fun onCancel(arguments: Any?) {
        stop()
    }

    fun start() {
        if (!prefs.contains("startRx")) {
            prefs.edit()
                    .putLong("startRx", TrafficStats.getUidRxBytes(uid))
                    .putLong("startTx", TrafficStats.getUidTxBytes(uid))
                    .putLong("startTime", System.currentTimeMillis())
                    .apply()
        }

        startRxBytes = prefs.getLong("startRx", 0)
        startTxBytes = prefs.getLong("startTx", 0)
        startTime = prefs.getLong("startTime", System.currentTimeMillis())
        handler.post(trafficRunnable)
    }

    fun stop() {
        handler.removeCallbacks(trafficRunnable)

        prefs.edit().clear().apply()
    }
}
