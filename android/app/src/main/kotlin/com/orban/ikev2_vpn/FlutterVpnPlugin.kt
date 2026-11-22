/**
 * Copyright (C) 2026 Orban
 *
 * This library is free software; you can redistribute it and/or modify it under the terms of the
 * GNU Lesser General Public License as published by the Free Software Foundation; either version
 * 2.1 of the License, or (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without
 * even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
 * Lesser General Public License for more details.
 */
package com.orban.ikev2_vpn

import android.app.Activity.RESULT_OK
import android.app.Service
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.net.VpnService
import android.os.Bundle
import android.os.IBinder
import android.util.Log
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry
import org.strongswan.android.logic.CharonVpnService
import org.strongswan.android.logic.VpnStateService
import java.io.File

class FlutterVpnPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {
    private lateinit var activityBinding: ActivityPluginBinding
    private var appContext: Context? = null

    /// The MethodChannel that will the communication between Flutter and native Android
    ///
    /// This local reference serves to register the plugin with the Flutter Engine and unregister it
    /// when the Flutter Engine is detached from the Activity
    private lateinit var channel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private lateinit var trafficChannel: EventChannel
    private lateinit var trafficHandler: TrafficStreamHandler

    private var vpnStateService: VpnStateService? = null
    private var serviceBound = false
    private val trafficStateListener =
            VpnStateService.VpnStateListener {
                val state = vpnStateService?.state
                if (state == VpnStateService.State.CONNECTED) {
                    trafficHandler.start()
                } else if (state == VpnStateService.State.DISABLED) {
                    trafficHandler.stop()
                }
            }
    private val vpnStateServiceConnection =
            object : ServiceConnection {
                override fun onServiceConnected(name: ComponentName, service: IBinder) {
                    val bound = (service as VpnStateService.LocalBinder).service
                    vpnStateService = bound
                    VpnStateHandler.vpnStateService = bound
                    bound.registerListener(VpnStateHandler)
                    bound.registerListener(trafficStateListener)
                }

                override fun onServiceDisconnected(name: ComponentName) {
                    vpnStateService?.unregisterListener(VpnStateHandler)
                    vpnStateService?.unregisterListener(trafficStateListener)
                    vpnStateService = null
                    VpnStateHandler.vpnStateService = null
                }
            }

    override fun onAttachedToEngine(
            @NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding
    ) {
        val ctx = flutterPluginBinding.applicationContext
        appContext = ctx
        // Load charon bridge
        System.loadLibrary("androidbridge")

        // Register method channel.
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "flutter_vpn")
        channel.setMethodCallHandler(this)

        // Register event channel to handle state change.
        eventChannel = EventChannel(flutterPluginBinding.binaryMessenger, "flutter_vpn_states")
        eventChannel.setStreamHandler(VpnStateHandler)

        trafficHandler = TrafficStreamHandler(ctx)
        trafficChannel = EventChannel(flutterPluginBinding.binaryMessenger, "flutter_vpn_traffic")
        trafficChannel.setStreamHandler(trafficHandler)

        serviceBound =
                ctx.bindService(
                        Intent(ctx, VpnStateService::class.java),
                        vpnStateServiceConnection,
                        Service.BIND_AUTO_CREATE
                )
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        vpnStateService?.unregisterListener(VpnStateHandler)
        vpnStateService?.unregisterListener(trafficStateListener)
        VpnStateHandler.vpnStateService = null
        vpnStateService = null
        if (serviceBound) {
            serviceBound = false
            try {
                binding.applicationContext.unbindService(vpnStateServiceConnection)
            } catch (_: Exception) {}
        }
        appContext = null
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        trafficChannel.setStreamHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
    }

    override fun onDetachedFromActivity() {}

    override fun onDetachedFromActivityForConfigChanges() {}

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activityBinding = binding
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        when (call.method) {
            "prepare" -> {
                val intent = VpnService.prepare(activityBinding.activity.applicationContext)
                if (intent != null) {
                    var listener: PluginRegistry.ActivityResultListener? = null
                    listener =
                            PluginRegistry.ActivityResultListener { req, res, _ ->
                                result.success(req == 0 && res == RESULT_OK)
                                listener?.let { activityBinding.removeActivityResultListener(it) }
                                true
                            }
                    activityBinding.addActivityResultListener(listener)
                    activityBinding.activity.startActivityForResult(intent, 0)
                } else {
                    // Already prepared if intent is null.
                    result.success(true)
                }
            }
            "prepared" -> {
                val intent = VpnService.prepare(activityBinding.activity.applicationContext)
                result.success(intent == null)
            }
            "startTrafficMonitor" -> {
                trafficHandler.start()
                result.success(true)
            }
            "connect" -> {
                val intent = VpnService.prepare(activityBinding.activity.applicationContext)
                if (intent != null) {
                    // Not prepared yet.
                    result.success(false)
                    return
                }

                val args = call.arguments as Map<*, *>

                // 👇 Map 'Type' from Dart to internal 'VpnType'
                val type = (args["Type"] as? String)?.lowercase()
                val vpnType =
                        when (type) {
                            "ikev2" -> "ikev2-eap"
                            "ikev2psk" -> "ikev2-psk"
                            else -> "ikev2-eap" // fallback
                        }

                val profileInfo = Bundle()
                profileInfo.putString("VpnType", vpnType)
                profileInfo.putString("Server", args["Server"] as String)
                profileInfo.putString("Username", args["Username"] as String)
                profileInfo.putString("Password", args["Password"] as String)

                // Optional fields
                val server = args["Server"] as String
                val remoteId = (args["RemoteId"] as? String)?.takeIf { it.isNotEmpty() } ?: server
                profileInfo.putString("RemoteId", remoteId)

                val localId = (args["LocalId"] as? String)?.takeIf { it.isNotEmpty() }
                if (localId != null) {
                    profileInfo.putString("LocalId", localId)
                }

                if (args["Name"] != null) {
                    profileInfo.putString("Name", args["Name"] as String)
                }

                if (vpnType == "ikev2-psk" && args["Secret"] != null) {
                    profileInfo.putString("Secret", args["Secret"] as String)
                }

                (args["MTU"] as? Number)?.let { profileInfo.putInt("MTU", it.toInt()) }
                (args["Port"] as? Number)?.let { profileInfo.putInt("Port", it.toInt()) }
                (args["NATKeepAlive"] as? Number)?.let { profileInfo.putInt("NATKeepAlive", it.toInt()) }
                (args["IkeProposal"] as? String)?.takeIf { it.isNotEmpty() }?.let {
                    profileInfo.putString("IkeProposal", it)
                }
                (args["EspProposal"] as? String)?.takeIf { it.isNotEmpty() }?.let {
                    profileInfo.putString("EspProposal", it)
                }

                val suppressCertReqs = args["SuppressCertReqs"] as? Boolean ?: false
                val disableCrl = args["DisableCrl"] as? Boolean ?: true
                val disableOcsp = args["DisableOcsp"] as? Boolean ?: true
                val strictRevocation = args["StrictRevocation"] as? Boolean ?: false
                var flags = 0
                if (suppressCertReqs) flags = flags or 1 // FLAGS_SUPPRESS_CERT_REQS
                if (disableCrl) flags = flags or 2 // FLAGS_DISABLE_CRL
                if (disableOcsp) flags = flags or 4 // FLAGS_DISABLE_OCSP
                if (strictRevocation) flags = flags or 8 // FLAGS_STRICT_REVOCATION
                Log.i(
                        "FlutterVpnPlugin",
                        "Connecting with Flags: $flags (suppressCertReqs=$suppressCertReqs, disableCrl=$disableCrl, disableOcsp=$disableOcsp, strictRevocation=$strictRevocation)"
                )
                profileInfo.putInt("Flags", flags)

                val service = vpnStateService
                if (service == null) {
                    Log.w("FlutterVpnPlugin", "VpnStateService is not bound yet; aborting connect")
                    result.success(false)
                    return
                }

                service.connect(profileInfo, true)
                result.success(true)
            }
            "getCurrentState" -> {
                if (vpnStateService?.errorState != VpnStateService.ErrorState.NO_ERROR)
                        result.success(4)
                else result.success(vpnStateService?.state?.ordinal)
            }
            "getCharonErrorState" -> result.success(vpnStateService?.errorState?.ordinal)
            "getCharonLog" -> {
                val ctx = appContext
                if (ctx == null) {
                    result.success("")
                    return
                }
                try {
                    val file = File(ctx.filesDir, CharonVpnService.LOG_FILE)
                    if (!file.exists()) {
                        result.success("")
                    } else {
                        val tail =
                                file.readLines()
                                        .map { it.trim() }
                                        .filter { it.isNotEmpty() }
                                        .takeLast(25)
                                        .joinToString("\n")
                        result.success(tail)
                    }
                } catch (_: Exception) {
                    result.success("")
                }
            }
            "disconnect" -> {
                vpnStateService?.disconnect()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }
}
