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

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import org.strongswan.android.logic.VpnStateService

object VpnStateHandler : EventChannel.StreamHandler, VpnStateService.VpnStateListener {
    // Handle event in main thread.
    private val handler = Handler(Looper.getMainLooper())
    // The charon VPN service will update state through the sink if not `null`.
    private var eventSink: EventChannel.EventSink? = null
    // Will be registered when service bound successfully.
    var vpnStateService: VpnStateService? = null

    override fun stateChanged() {
        if (vpnStateService?.errorState != VpnStateService.ErrorState.NO_ERROR)
                handler.post { eventSink?.success(4) }
        else eventSink?.success(vpnStateService?.state?.ordinal)
    }

    override fun onListen(p0: Any?, sink: EventChannel.EventSink) {
        eventSink = sink
    }

    override fun onCancel(p0: Any?) {
        eventSink = null
    }
}
