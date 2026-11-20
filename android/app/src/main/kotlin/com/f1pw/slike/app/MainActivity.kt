package com.f1pw.slike.app

import com.orban.ikev2_vpn.FlutterVpnPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // strongSwan-backed IKEv2: the vendored module exposes the
        // "flutter_vpn" method/event channels used by Ikev2Native.
        flutterEngine.plugins.add(FlutterVpnPlugin())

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

        // Legacy stub channel kept for older builds; the real IKEv2 bridge is
        // the vendored strongSwan plugin registered above.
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
