package com.f1ow.slike.app

import android.app.Activity
import android.content.Context
import android.net.VpnService
import android.os.Handler
import android.os.Looper
import com.wireguard.android.backend.GoBackend
import com.wireguard.android.backend.Tunnel
import com.wireguard.config.Config
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.StringReader
import java.util.concurrent.Executors

class WireGuardController(private val appContext: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()

    private var backend: GoBackend? = null
    private var activeTunnel: TunnelImpl? = null
    @Volatile
    private var currentState: Tunnel.State = Tunnel.State.DOWN

    private var pendingPrepareResult: MethodChannel.Result? = null

    private inner class TunnelImpl(private val tunnelName: String) : Tunnel {
        override fun getName(): String = tunnelName

        override fun onStateChange(newState: Tunnel.State) {
            currentState = newState
        }
    }

    private fun getOrCreateBackend(): GoBackend {
        val existing = backend
        if (existing != null) return existing
        val created = GoBackend(appContext)
        backend = created
        return created
    }

    fun isPrepared(): Boolean = VpnService.prepare(appContext) == null

    fun prepare(activity: Activity, requestCode: Int, result: MethodChannel.Result) {
        val intent = VpnService.prepare(appContext)
        if (intent == null) {
            result.success(true)
            return
        }
        if (pendingPrepareResult != null) {
            result.error("already_active", "VPN 授权弹窗已打开", null)
            return
        }
        pendingPrepareResult = result
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, requestCode)
        } catch (e: Exception) {
            pendingPrepareResult = null
            result.error("wg_prepare_failed", e.message, null)
        }
    }

    fun onPrepareActivityResult(resultCode: Int) {
        val pending = pendingPrepareResult
        pendingPrepareResult = null
        pending?.success(resultCode == Activity.RESULT_OK)
    }

    fun up(name: String, confText: String, result: MethodChannel.Result) {
        if (VpnService.prepare(appContext) != null) {
            result.success("denied")
            return
        }
        executor.execute {
            try {
                val cleaned = name.replace(Regex("[^a-zA-Z0-9_=+.-]"), "")
                val safeName = cleaned.ifBlank { "f1ow0" }.take(15)
                val parsedConfig = Config.parse(BufferedReader(StringReader(confText)))
                val go = getOrCreateBackend()
                val previous = activeTunnel
                if (previous != null &&
                    previous.name != safeName &&
                    go.getState(previous) == Tunnel.State.UP
                ) {
                    go.setState(previous, Tunnel.State.DOWN, null)
                }
                val tunnel = TunnelImpl(safeName)
                activeTunnel = tunnel
                val nextState = go.setState(tunnel, Tunnel.State.UP, parsedConfig)
                currentState = nextState
                mainHandler.post {
                    result.success(if (nextState == Tunnel.State.UP) "ok" else "error: state=$nextState")
                }
            } catch (e: Exception) {
                currentState = Tunnel.State.DOWN
                val msg = e.message?.takeIf { it.isNotBlank() } ?: e.javaClass.simpleName
                mainHandler.post { result.success("error: $msg") }
            }
        }
    }

    fun down(result: MethodChannel.Result) {
        executor.execute {
            try {
                val go = backend
                val tunnel = activeTunnel
                if (go != null && tunnel != null) {
                    go.setState(tunnel, Tunnel.State.DOWN, null)
                }
                activeTunnel = null
                currentState = Tunnel.State.DOWN
                mainHandler.post { result.success(true) }
            } catch (_: Exception) {
                activeTunnel = null
                currentState = Tunnel.State.DOWN
                mainHandler.post { result.success(true) }
            }
        }
    }

    fun status(): String = if (currentState == Tunnel.State.UP) "up" else "down"

    fun stats(result: MethodChannel.Result) {
        executor.execute {
            try {
                val go = backend
                val tunnel = activeTunnel
                if (go != null && tunnel != null && currentState == Tunnel.State.UP) {
                    val s = go.getStatistics(tunnel)
                    val payload = mapOf("rxBytes" to s.totalRx(), "txBytes" to s.totalTx())
                    mainHandler.post { result.success(payload) }
                } else {
                    mainHandler.post { result.success(mapOf("rxBytes" to 0L, "txBytes" to 0L)) }
                }
            } catch (_: Exception) {
                mainHandler.post { result.success(mapOf("rxBytes" to 0L, "txBytes" to 0L)) }
            }
        }
    }

    fun shutdown() {
        val pending = pendingPrepareResult
        pendingPrepareResult = null
        pending?.success(false)
        executor.shutdownNow()
    }
}
