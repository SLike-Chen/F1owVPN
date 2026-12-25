package com.f1ow.slike.app

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import com.orban.ikev2_vpn.FlutterVpnPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    companion object {
        private const val AVATAR_CHANNEL = "com.f1ow.slike.app/avatar"
        private const val APPS_CHANNEL = "com.f1ow.slike.app/apps"
        private const val TILE_CHANNEL = "com.f1ow.slike.app/tile"
        private const val AVATAR_PICK_REQUEST = 0x4F71
        private const val WG_PREPARE_REQUEST = 0x4F72
        private const val NOTIF_PERM_REQUEST = 0x4F73
        private const val PREFS_NAME = "f1ow_native_prefs"
        private const val KEY_NOTIF_ASKED = "notif_perm_asked"
        private const val AVATAR_SOURCE_MAX_EDGE = 2048
        private const val AVATAR_FINAL_MAX_EDGE = 512
    }

    private var pendingAvatarResult: MethodChannel.Result? = null
    private val avatarExecutor = Executors.newSingleThreadExecutor()
    private var wireGuardController: WireGuardController? = null
    private var tileChannel: MethodChannel? = null
    private var pendingTileToggle = false
    private var connectivityManager: ConnectivityManager? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private var lastNonVpnNetworkId: Long? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent?.action == F1owTileService.ACTION_TOGGLE_VPN) {
            pendingTileToggle = true
            intent?.action = null
        }
        registerNetworkChangeCallback()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == F1owTileService.ACTION_TOGGLE_VPN) {
            intent.action = null
            val channel = tileChannel
            if (channel != null) {
                channel.invokeMethod("toggleVpn", null)
            } else {
                pendingTileToggle = true
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // strongSwan-backed IKEv2: the vendored module exposes the
        // "flutter_vpn" method/event channels used by Ikev2Native.
        flutterEngine.plugins.add(FlutterVpnPlugin())

        // Official wireguard-android GoBackend controller.
        val wg = WireGuardController(applicationContext)
        wireGuardController = wg
        MethodChannel(messenger, "com.f1ow.slike.app/wireguard").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(true)
                "isPrepared" -> result.success(wg.isPrepared())
                "prepare" -> wg.prepare(this, WG_PREPARE_REQUEST, result)
                "up" -> {
                    val name = call.argument<String>("name") ?: "f1ow0"
                    val config = call.argument<String>("config") ?: ""
                    wg.up(name, config, result)
                }
                "down" -> wg.down(result)
                "status" -> result.success(wg.status())
                "stats" -> wg.stats(result)
                else -> result.notImplemented()
            }
        }

        // Native system image picker + crop & local app-private storage for user avatar
        // (zero external storage permissions needed on Android 8–16).
        MethodChannel(messenger, AVATAR_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickAvatarSource" -> launchAvatarPicker(result)
                "cropAndSaveAvatar" -> {
                    val sourcePath = call.argument<String>("sourcePath") ?: ""
                    val left = call.argument<Number>("left")?.toDouble() ?: 0.0
                    val top = call.argument<Number>("top")?.toDouble() ?: 0.0
                    val right = call.argument<Number>("right")?.toDouble() ?: 1.0
                    val bottom = call.argument<Number>("bottom")?.toDouble() ?: 1.0
                    val quarterTurns = call.argument<Number>("quarterTurns")?.toInt() ?: 0
                    if (sourcePath.isEmpty()) {
                        result.error("invalid_source", "缺少待裁剪图片路径", null)
                        return@setMethodCallHandler
                    }
                    avatarExecutor.execute {
                        cropAndSaveAvatar(
                            sourcePath = sourcePath,
                            left = left,
                            top = top,
                            right = right,
                            bottom = bottom,
                            quarterTurns = quarterTurns,
                            pending = result
                        )
                    }
                }
                "discardAvatarSource" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    if (!sourcePath.isNullOrEmpty()) {
                        avatarExecutor.execute { deleteIfInCache(sourcePath) }
                    }
                    result.success(true)
                }
                "deleteAvatar" -> {
                    try {
                        val dir = File(filesDir, "avatars")
                        dir.listFiles()?.forEach { it.delete() }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("avatar_delete_failed", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // Installed launchable apps list for per-app split tunneling.
        MethodChannel(messenger, APPS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "listLaunchableApps" -> {
                    avatarExecutor.execute {
                        try {
                            val pm = packageManager
                            val queryIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                            val resolved = pm.queryIntentActivities(queryIntent, 0)
                            val seen = HashSet<String>()
                            val apps = ArrayList<Map<String, Any>>()
                            for (info in resolved) {
                                val pkg = info.activityInfo?.packageName ?: continue
                                if (pkg == packageName || !seen.add(pkg)) continue
                                val appInfo = info.activityInfo.applicationInfo
                                val label = try {
                                    info.loadLabel(pm).toString().trim().ifEmpty { pkg }
                                } catch (_: Exception) {
                                    pkg
                                }
                                val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
                                apps.add(
                                    mapOf(
                                        "packageName" to pkg,
                                        "label" to label,
                                        "isSystem" to isSystem
                                    )
                                )
                            }
                            apps.sortBy { (it["label"] as? String ?: "").lowercase() }
                            runOnUiThread { result.success(apps) }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("apps_list_failed", e.message ?: e.javaClass.simpleName, null)
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        // Quick Settings tile & network-change event bridge.
        val tChannel = MethodChannel(messenger, TILE_CHANNEL)
        tileChannel = tChannel
        tChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "syncTileState" -> {
                    val state = call.argument<String>("state") ?: "idle"
                    val nodeName = call.argument<String>("nodeName") ?: ""
                    F1owTileService.updateTile(applicationContext, state, nodeName)
                    result.success(true)
                }
                "consumePendingToggle" -> {
                    val pending = pendingTileToggle
                    pendingTileToggle = false
                    result.success(pending)
                }
                "requestNotificationPermission" -> {
                    result.success(requestNotificationPermissionIfNeeded())
                }
                else -> result.notImplemented()
            }
        }

        // Legacy stub channel kept for older builds; the real IKEv2 bridge is
        // the vendored strongSwan plugin registered above.
        MethodChannel(messenger, "com.f1ow.slike.app/ikev2").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(false)
                "start" -> result.success("unimplemented")
                "stop" -> result.success(true)
                else -> result.notImplemented()
            }
        }

        // OpenVPN bridge (handled directly by openvpn_flutter plugin).
        MethodChannel(messenger, "com.f1ow.slike.app/openvpn").setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(false)
                "start" -> result.success("unimplemented")
                "stop" -> result.success(true)
                else -> result.notImplemented()
            }
        }
    }

    private fun requestNotificationPermissionIfNeeded(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (granted) return true
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (prefs.getBoolean(KEY_NOTIF_ASKED, false)) return false
        prefs.edit().putBoolean(KEY_NOTIF_ASKED, true).apply()
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            NOTIF_PERM_REQUEST
        )
        return false
    }

    private fun launchAvatarPicker(result: MethodChannel.Result) {
        if (pendingAvatarResult != null) {
            result.error("already_active", "头像选择器已打开", null)
            return
        }
        val candidates = ArrayList<Intent>(3)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            candidates.add(
                Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                    type = "image/*"
                }
            )
        }
        candidates.add(
            Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
            }
        )
        candidates.add(
            Intent(Intent.ACTION_GET_CONTENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
            }
        )

        pendingAvatarResult = result
        for (intent in candidates) {
            try {
                @Suppress("DEPRECATION")
                startActivityForResult(intent, AVATAR_PICK_REQUEST)
                return
            } catch (_: ActivityNotFoundException) {
                // Try the next picker action.
            }
        }
        pendingAvatarResult = null
        result.error("no_picker", "未找到系统图片选择器", null)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == WG_PREPARE_REQUEST) {
            wireGuardController?.onPrepareActivityResult(resultCode)
            return
        }
        if (requestCode != AVATAR_PICK_REQUEST) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val pending = pendingAvatarResult
        pendingAvatarResult = null
        if (pending == null) return

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(null)
            return
        }

        avatarExecutor.execute {
            prepareAvatarSource(uri, pending)
        }
    }

    private fun prepareAvatarSource(uri: Uri, pending: MethodChannel.Result) {
        val rawFile = File(cacheDir, "avatar_raw_${System.currentTimeMillis()}")
        var sourceFile: File? = null
        try {
            val input = contentResolver.openInputStream(uri)
                ?: throw IOException("无法读取所选图片")
            input.use { src ->
                FileOutputStream(rawFile).use { out ->
                    src.copyTo(out)
                    out.fd.sync()
                }
            }
            if (rawFile.length() <= 0L) {
                throw IOException("所选图片为空")
            }

            // Clean up any stale crop cache files.
            cacheDir.listFiles()?.forEach { f ->
                if (f.name.startsWith("avatar_crop_src_") && f.isFile) {
                    f.delete()
                }
            }

            val orientation = try {
                ExifInterface(rawFile.absolutePath).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL
                )
            } catch (_: Exception) {
                ExifInterface.ORIENTATION_NORMAL
            }

            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(rawFile.absolutePath, bounds)
            var sampleSize = 1
            while ((bounds.outWidth / sampleSize) > AVATAR_SOURCE_MAX_EDGE * 2 ||
                (bounds.outHeight / sampleSize) > AVATAR_SOURCE_MAX_EDGE * 2
            ) {
                sampleSize *= 2
            }

            val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val decoded = BitmapFactory.decodeFile(rawFile.absolutePath, decodeOpts)
                ?: throw IOException("无法解码所选图片格式")

            val oriented = applyOrientationAndScale(decoded, orientation, AVATAR_SOURCE_MAX_EDGE)
            val outWidth = oriented.width
            val outHeight = oriented.height

            val dest = File(cacheDir, "avatar_crop_src_${System.currentTimeMillis()}.jpg")
            sourceFile = dest
            try {
                FileOutputStream(dest).use { out ->
                    if (!oriented.compress(Bitmap.CompressFormat.JPEG, 95, out)) {
                        throw IOException("临时图片写入失败")
                    }
                    out.fd.sync()
                }
            } finally {
                if (oriented !== decoded) {
                    decoded.recycle()
                }
                oriented.recycle()
            }
            rawFile.delete()

            val payload = mapOf(
                "path" to dest.absolutePath,
                "width" to outWidth,
                "height" to outHeight
            )
            runOnUiThread { pending.success(payload) }
        } catch (e: Exception) {
            rawFile.delete()
            sourceFile?.delete()
            runOnUiThread {
                pending.error(
                    "avatar_source_failed",
                    e.message ?: e.javaClass.simpleName,
                    null
                )
            }
        }
    }

    private fun cropAndSaveAvatar(
        sourcePath: String,
        left: Double,
        top: Double,
        right: Double,
        bottom: Double,
        quarterTurns: Int,
        pending: MethodChannel.Result
    ) {
        val dir = File(filesDir, "avatars").apply { mkdirs() }
        var destFile: File? = null
        try {
            val sourceFile = File(sourcePath)
            if (!sourceFile.exists() || !sourceFile.isFile) {
                throw IOException("待裁剪图片不存在")
            }
            val decoded = BitmapFactory.decodeFile(sourceFile.absolutePath)
                ?: throw IOException("图片解码失败")

            val turns = ((quarterTurns % 4) + 4) % 4
            val rotated = if (turns != 0) {
                val matrix = Matrix().apply { postRotate(turns * 90f) }
                Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true).also {
                    if (it !== decoded) decoded.recycle()
                }
            } else {
                decoded
            }

            val nl = left.coerceIn(0.0, 1.0)
            val nt = top.coerceIn(0.0, 1.0)
            val nr = right.coerceIn(0.0, 1.0)
            val nb = bottom.coerceIn(0.0, 1.0)
            val px = (nl * rotated.width).toInt().coerceIn(0, max(0, rotated.width - 1))
            val py = (nt * rotated.height).toInt().coerceIn(0, max(0, rotated.height - 1))
            val pw = ((nr - nl) * rotated.width).roundToInt()
                .coerceAtLeast(1)
                .coerceAtMost(max(1, rotated.width - px))
            val ph = ((nb - nt) * rotated.height).roundToInt()
                .coerceAtLeast(1)
                .coerceAtMost(max(1, rotated.height - py))

            val cropped = Bitmap.createBitmap(rotated, px, py, pw, ph)
            if (cropped !== rotated) {
                rotated.recycle()
            }

            val longest = max(cropped.width, cropped.height)
            val finalBitmap = if (longest > AVATAR_FINAL_MAX_EDGE) {
                val scale = AVATAR_FINAL_MAX_EDGE.toFloat() / longest.toFloat()
                val targetW = (cropped.width * scale).roundToInt().coerceAtLeast(1)
                val targetH = (cropped.height * scale).roundToInt().coerceAtLeast(1)
                Bitmap.createScaledBitmap(cropped, targetW, targetH, true).also {
                    if (it !== cropped) cropped.recycle()
                }
            } else {
                cropped
            }

            val target = File(dir, "f1ow_avatar_${System.currentTimeMillis()}.jpg")
            destFile = target
            try {
                FileOutputStream(target).use { out ->
                    if (!finalBitmap.compress(Bitmap.CompressFormat.JPEG, 92, out)) {
                        throw IOException("图片压缩失败")
                    }
                    out.fd.sync()
                }
            } finally {
                finalBitmap.recycle()
            }

            dir.listFiles()?.forEach { file ->
                if (file.name != target.name) {
                    file.delete()
                }
            }
            deleteIfInCache(sourcePath)

            runOnUiThread { pending.success(target.absolutePath) }
        } catch (e: Exception) {
            destFile?.delete()
            runOnUiThread {
                pending.error(
                    "avatar_save_failed",
                    e.message ?: e.javaClass.simpleName,
                    null
                )
            }
        }
    }

    private fun deleteIfInCache(path: String) {
        try {
            val file = File(path)
            val cacheCanonical = cacheDir.canonicalPath
            val fileCanonical = file.canonicalPath
            if (file.exists() && fileCanonical.startsWith(cacheCanonical)) {
                file.delete()
            }
        } catch (_: Exception) {}
    }

    private fun applyOrientationAndScale(
        bitmap: Bitmap,
        orientation: Int,
        maxEdge: Int
    ): Bitmap {
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> {
                matrix.postRotate(180f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
        }

        val swapped = orientation == ExifInterface.ORIENTATION_ROTATE_90 ||
            orientation == ExifInterface.ORIENTATION_ROTATE_270 ||
            orientation == ExifInterface.ORIENTATION_TRANSPOSE ||
            orientation == ExifInterface.ORIENTATION_TRANSVERSE
        val orientedW = if (swapped) bitmap.height else bitmap.width
        val orientedH = if (swapped) bitmap.width else bitmap.height
        val longest = max(orientedW, orientedH)
        if (longest > maxEdge) {
            val scale = maxEdge.toFloat() / longest.toFloat()
            matrix.postScale(scale, scale)
        }

        return if (matrix.isIdentity) {
            bitmap
        } else {
            Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
        }
    }

    private fun registerNetworkChangeCallback() {
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return
            connectivityManager = cm
            val request = NetworkRequest.Builder()
                .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
                .build()
            val callback = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    val handle = network.networkHandle
                    val previous = lastNonVpnNetworkId
                    lastNonVpnNetworkId = handle
                    if (previous != null && previous != handle) {
                        runOnUiThread {
                            tileChannel?.invokeMethod("networkChanged", null)
                        }
                    }
                }
            }
            cm.registerNetworkCallback(request, callback)
            networkCallback = callback
        } catch (_: Exception) {}
    }

    override fun onDestroy() {
        networkCallback?.let { cb ->
            try {
                connectivityManager?.unregisterNetworkCallback(cb)
            } catch (_: Exception) {}
        }
        networkCallback = null
        connectivityManager = null
        tileChannel = null
        val pending = pendingAvatarResult
        pendingAvatarResult = null
        pending?.success(null)
        avatarExecutor.shutdownNow()
        wireGuardController?.shutdown()
        super.onDestroy()
    }
}
