package com.f1ow.slike.app

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

class F1owTileService : TileService() {
    companion object {
        const val PREFS_NAME = "f1ow_tile_prefs"
        const val KEY_STATE = "state"
        const val KEY_NODE = "node"
        const val ACTION_TOGGLE_VPN = "com.f1ow.slike.app.ACTION_TOGGLE_VPN"

        fun updateTile(context: Context, state: String, nodeName: String) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString(KEY_STATE, state)
                .putString(KEY_NODE, nodeName)
                .apply()
            try {
                requestListeningState(
                    context,
                    ComponentName(context, F1owTileService::class.java)
                )
            } catch (_: Exception) {}
        }
    }

    override fun onStartListening() {
        super.onStartListening()
        refreshTile()
    }

    override fun onClick() {
        super.onClick()
        unlockAndRun {
            val intent = Intent(this, MainActivity::class.java).apply {
                action = ACTION_TOGGLE_VPN
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val pendingIntent = PendingIntent.getActivity(
                    this,
                    0,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                startActivityAndCollapse(pendingIntent)
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(intent)
            }
        }
    }

    private fun refreshTile() {
        val tile = qsTile ?: return
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val state = prefs.getString(KEY_STATE, "idle") ?: "idle"
        val node = prefs.getString(KEY_NODE, "") ?: ""

        tile.label = "F1ow"
        when (state) {
            "connected" -> {
                tile.state = Tile.STATE_ACTIVE
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    tile.subtitle = node.ifEmpty { "已连接" }
                }
            }
            "connecting" -> {
                tile.state = Tile.STATE_ACTIVE
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    tile.subtitle = "连接中…"
                }
            }
            else -> {
                tile.state = Tile.STATE_INACTIVE
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    tile.subtitle = "未连接"
                }
            }
        }
        tile.updateTile()
    }
}
