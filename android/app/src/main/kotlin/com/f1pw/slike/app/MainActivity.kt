package com.f1pw.slike.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // WireGuard bridge (GoBackend not wired yet -> answer honestly).
        MethodChannel(messenger, "com.f1pw.slike.app/wireguard").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(false)
                "up" -> result.success("unimplemented")
                "down" -> result.success(true)
                "status" -> result.success("unimplemented")
                else -> result.notImplemented()
            }
        }

        // IKEv2 bridge (system Ikev2VpnProfile not wired yet -> answer honestly).
        MethodChannel(messenger, "com.f1pw.slike.app/ikev2").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(false)
                "start" -> result.success("unimplemented")
                "stop" -> result.success(true)
                else -> result.notImplemented()
            }
        }

        // OpenVPN bridge (ics-openvpn/OpenVPN3 not wired yet -> answer honestly).
        MethodChannel(messenger, "com.f1pw.slike.app/openvpn").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(false)
                "start" -> result.success("unimplemented")
                "stop" -> result.success(true)
                else -> result.notImplemented()
            }
        }
    }
}
