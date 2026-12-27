package com.selfvolta.self_volta

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

/**
 * Activity utama + jembatan alarm layar penuh, audio kustom (notifikasi & alarm),
 * serta pintasan izin perangkat Android.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "selfvolta/alarm"
    private var methodChannel: MethodChannel? = null
    private var player: MediaPlayer? = null
    private var bgmPlayer: MediaPlayer? = null
    private var bgmKey: String = ""
    private var wakeLock: PowerManager.WakeLock? = null
    private var pendingPick: MethodChannel.Result? = null
    private var pendingPickSlot: String = ""
    private var pendingSystemPick: MethodChannel.Result? = null
    private var pendingAlarmPayload: String? = null

    companion object {
        private const val REQ_PICK_SOUND = 7711
        private const val REQ_PICK_SYSTEM_SOUND = 7712
        private const val MAX_CUSTOM_BYTES = 25L * 1024L * 1024L
        private const val PREFS_URI = "sv_custom_sound_uri_v1"
        private const val KEY_URI = "notif_uri"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingAlarmIntent(intent, notifyFlutter = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingAlarmIntent(intent, notifyFlutter = true)
    }

    private fun handleIncomingAlarmIntent(intent: Intent?, notifyFlutter: Boolean) {
        val payload = intent?.getStringExtra(AlarmService.EXTRA_PAYLOAD) ?: return
        if (payload.isEmpty()) return
        pendingAlarmPayload = payload
        AlarmService.savePending(this, payload)
        setAlarmMode(true)
        if (notifyFlutter) {
            methodChannel?.invokeMethod("openAlarm", payload)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val sound = call.argument<String>("sound") ?: ""
                    val customUri = call.argument<String>("customUri") ?: ""
                    // Jika AlarmService sudah membunyikan alarm, jangan memulai player ganda.
                    if (!AlarmService.isRinging) {
                        startAlarm(sound, customUri)
                    }
                    result.success(null)
                }
                "stop" -> {
                    stopAlarm()
                    AlarmService.stop(this)
                    result.success(null)
                }
                "playCoinDrop" -> {
                    playCoinDrop()
                    result.success(null)
                }
                "playSfx" -> {
                    val name = call.argument<String>("name") ?: ""
                    playSfx(name)
                    result.success(null)
                }
                "startBgm" -> {
                    val uri = call.argument<String>("uri") ?: ""
                    val vol = (call.argument<Double>("volume") ?: 0.25).toFloat().coerceIn(0f, 1f)
                    startBgm(uri, vol)
                    result.success(null)
                }
                "stopBgm" -> {
                    stopBgm()
                    result.success(null)
                }
                "setBgmVolume" -> {
                    val vol = (call.argument<Double>("volume") ?: 0.25).toFloat().coerceIn(0f, 1f)
                    bgmPlayer?.setVolume(vol, vol)
                    result.success(null)
                }
                "previewUri" -> {
                    val uri = call.argument<String>("uri") ?: ""
                    previewUri(uri)
                    result.success(null)
                }
                "alarmMode" -> {
                    setAlarmMode(call.argument<Boolean>("on") == true)
                    result.success(null)
                }
                "keepScreenOn" -> {
                    if (call.argument<Boolean>("on") == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                "pickCustom" -> pickCustomSound(result, call.argument<String>("slot") ?: "")
                "pickSystemNotif" -> pickSystemNotifSound(result)
                "clearCustom" -> {
                    clearCustomSound(slot = call.argument<String>("slot") ?: "")
                    result.success(null)
                }
                "scheduleAlarm" -> {
                    val id = call.argument<Int>("id") ?: 0
                    val triggerAt = (call.argument<Number>("triggerAtMillis"))?.toLong() ?: 0L
                    val payload = call.argument<String>("payload") ?: ""
                    val sound = call.argument<String>("sound") ?: ""
                    val customUri = call.argument<String>("customUri") ?: ""
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    val ok = if (id != 0 && triggerAt > 0L) {
                        AlarmScheduler.schedule(this, id, triggerAt, payload, sound, customUri, vibrate)
                    } else false
                    result.success(ok)
                }
                "cancelAlarm" -> {
                    val id = call.argument<Int>("id") ?: 0
                    if (id != 0) AlarmScheduler.cancel(this, id)
                    result.success(null)
                }
                "cancelAllAlarms" -> {
                    AlarmScheduler.cancelAll(this)
                    result.success(null)
                }
                "getPendingAlarm" -> {
                    val p = pendingAlarmPayload ?: AlarmService.getSavedPending(this)
                    result.success(p)
                }
                "clearPendingAlarm" -> {
                    pendingAlarmPayload = null
                    AlarmService.clearSavedPending(this)
                    result.success(null)
                }
                "getPermissionStatus" -> {
                    result.success(permissionStatus())
                }
                "openExactAlarmSettings" -> {
                    openExactAlarmSettings()
                    result.success(null)
                }
                "openFullScreenSettings" -> {
                    openFullScreenSettings()
                    result.success(null)
                }
                "openOverlaySettings" -> {
                    openOverlaySettings()
                    result.success(null)
                }
                "openBatterySettings" -> {
                    openBatterySettings()
                    result.success(null)
                }
                "openAppSettings" -> {
                    openAppDetailsSettings()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    // ---- Status izin & pintasan cepat Android ----

    private fun permissionStatus(): Map<String, Any> {
        val notifications = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .areNotificationsEnabled()
        }

        val exactAlarm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
        } else {
            true
        }

        val fullScreen = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .canUseFullScreenIntent()
        } else {
            true
        }

        val overlay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }

        val battery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            (getSystemService(Context.POWER_SERVICE) as PowerManager)
                .isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }

        return mapOf(
            "notifications" to notifications,
            "exactAlarm" to exactAlarm,
            "fullScreen" to fullScreen,
            "overlay" to overlay,
            "battery" to battery,
            "sdk" to Build.VERSION.SDK_INT
        )
    }

    private fun openExactAlarmSettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                startActivity(
                    Intent(
                        Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                        Uri.parse("package:$packageName")
                    )
                )
                return
            }
        } catch (_: Exception) {
        }
        openAppDetailsSettings()
    }

    private fun openFullScreenSettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                        Uri.parse("package:$packageName")
                    )
                )
                return
            }
        } catch (_: Exception) {
        }
        openAppDetailsSettings()
    }

    private fun openOverlaySettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:$packageName")
                    )
                )
                return
            }
        } catch (_: Exception) {
        }
        openAppDetailsSettings()
    }

    private fun openBatterySettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                startActivity(
                    Intent(
                        Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                        Uri.parse("package:$packageName")
                    )
                )
                return
            }
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                return
            } catch (_: Exception) {
            }
        }
        openAppDetailsSettings()
    }

    private fun openAppDetailsSettings() {
        try {
            startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:$packageName")
                )
            )
        } catch (_: Exception) {
        }
    }

    // ---- Nada kustom dari file perangkat & Ringtone Picker sistem ----

    private fun pickCustomSound(result: MethodChannel.Result, slot: String) {
        if (pendingPick != null || pendingSystemPick != null) {
            result.error("busy", "Pemilih suara masih terbuka.", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "audio/*"
        }
        pendingPick = result
        pendingPickSlot = slot.filter { it.isLetterOrDigit() }
        try {
            startActivityForResult(intent, REQ_PICK_SOUND)
        } catch (e: Exception) {
            pendingPick = null
            result.error("picker", e.message ?: "Tidak bisa membuka pemilih file.", null)
        }
    }

    private fun pickSystemNotifSound(result: MethodChannel.Result) {
        if (pendingPick != null || pendingSystemPick != null) {
            result.error("busy", "Pemilih suara masih terbuka.", null)
            return
        }
        val currentUriStr = getSharedPreferences(PREFS_URI, Context.MODE_PRIVATE)
            .getString(KEY_URI, null)
        val existingUri = currentUriStr?.let {
            try { Uri.parse(it) } catch (_: Exception) { null }
        } ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALL)
            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Pilih Nada Notifikasi / Alarm")
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, existingUri)
        }
        pendingSystemPick = result
        try {
            startActivityForResult(intent, REQ_PICK_SYSTEM_SOUND)
        } catch (e: Exception) {
            pendingSystemPick = null
            result.error("picker", e.message ?: "Tidak bisa membuka daftar nada HP.", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_PICK_SYSTEM_SOUND) {
            val result = pendingSystemPick
            pendingSystemPick = null
            if (result == null) return
            if (resultCode != Activity.RESULT_OK || data == null) {
                result.success(null)
                return
            }
            @Suppress("DEPRECATION")
            val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
            } else {
                data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            }
            if (uri == null) {
                result.success(null)
                return
            }
            val title = try {
                RingtoneManager.getRingtone(this, uri)?.getTitle(this)?.trim()
            } catch (_: Exception) {
                null
            }.orEmpty().ifEmpty { "Nada bawaan HP" }
            getSharedPreferences(PREFS_URI, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_URI, uri.toString())
                .apply()
            result.success(mapOf("name" to title, "uri" to uri.toString()))
            return
        }

        if (requestCode != REQ_PICK_SOUND) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingPick
        val slot = pendingPickSlot
        pendingPick = null
        pendingPickSlot = ""
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (result == null) return
        if (uri == null) {
            result.success(null)
            return
        }
        Thread {
            try {
                val imported = importSound(uri, slot)
                runOnUiThread { result.success(imported) }
            } catch (e: Exception) {
                val msg = e.message ?: "File audio tidak bisa dibaca."
                runOnUiThread { result.error("import", msg, null) }
            }
        }.start()
    }

    /**
     * Salin file pilihan user ke penyimpanan app (untuk alarm looping) DAN
     * ekspor ke MediaStore Notifications (API 29+) / FileProvider (API < 29)
     * agar notifikasi biasa juga bisa memutar nada pilihan user!
     */
    private fun importSound(uri: Uri, slot: String): Map<String, String> {
        val prefix = soundPrefix(slot)
        val displayName = queryDisplayName(uri)?.trim().orEmpty()
        val ext = extensionFor(uri, displayName)
        val mime = mimeTypeFor(ext, contentResolver.getType(uri))
        val target = File(filesDir, "$prefix.$ext")
        val temp = File(filesDir, "$prefix.new")
        var copied = 0L
        try {
            val input = contentResolver.openInputStream(uri)
                ?: throw IllegalStateException("File audio tidak bisa dibuka.")
            input.use { src ->
                FileOutputStream(temp).use { out ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = src.read(buf)
                        if (n <= 0) break
                        copied += n
                        if (copied > MAX_CUSTOM_BYTES) {
                            throw IllegalStateException("File terlalu besar. Maksimal 25 MB.")
                        }
                        out.write(buf, 0, n)
                    }
                    out.flush()
                }
            }
            if (copied == 0L) {
                throw IllegalStateException("File audio kosong.")
            }
            clearCustomSound(slot = slot, except = temp.name)
            if (!temp.renameTo(target)) {
                throw IllegalStateException("Gagal menyimpan nada audio.")
            }
        } catch (e: Exception) {
            temp.delete()
            throw e
        }

        val notifUri = publishNotificationUri(target, ext, mime, slot)
        if (notifUri.isNotEmpty()) {
            getSharedPreferences(PREFS_URI, Context.MODE_PRIVATE)
                .edit()
                .putString(uriKey(slot), notifUri)
                .apply()
        }

        val name = if (displayName.isNotEmpty()) displayName else target.name
        return mapOf("name" to name, "uri" to notifUri)
    }

    private fun publishNotificationUri(
        file: File,
        ext: String,
        mime: String,
        slot: String,
    ): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                // Hapus entri lama milik app agar MediaStore tidak menumpuk
                val prev = getSharedPreferences(PREFS_URI, Context.MODE_PRIVATE)
                    .getString(uriKey(slot), null)
                if (isOwnMedia(prev)) {
                    try {
                        contentResolver.delete(Uri.parse(prev), null, null)
                    } catch (_: Exception) {
                    }
                }
                val fileName = "sv_notif_${System.currentTimeMillis()}.$ext"
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Audio.Media.MIME_TYPE, mime)
                    put(
                        MediaStore.Audio.Media.RELATIVE_PATH,
                        "${Environment.DIRECTORY_NOTIFICATIONS}/SelfVolta"
                    )
                    put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
                    put(MediaStore.Audio.Media.IS_ALARM, 1)
                    put(MediaStore.Audio.Media.IS_PENDING, 1)
                }
                val inserted = contentResolver.insert(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    values
                )
                if (inserted != null) {
                    contentResolver.openOutputStream(inserted)?.use { out ->
                        FileInputStream(file).use { src ->
                            src.copyTo(out)
                        }
                    }
                    val readyValues = ContentValues().apply {
                        put(MediaStore.Audio.Media.IS_PENDING, 0)
                    }
                    contentResolver.update(inserted, readyValues, null, null)
                    return inserted.toString()
                }
            } catch (_: Exception) {
            }
        }
        return try {
            val fpUri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            grantUriPermission("com.android.systemui", fpUri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            grantUriPermission("android", fpUri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            fpUri.toString()
        } catch (_: Exception) {
            ""
        }
    }

    private fun mimeTypeFor(ext: String, detected: String?): String {
        if (!detected.isNullOrBlank() && detected.startsWith("audio/")) return detected
        return when (ext) {
            "mp3" -> "audio/mpeg"
            "m4a" -> "audio/mp4"
            "ogg" -> "audio/ogg"
            "wav" -> "audio/wav"
            "flac" -> "audio/flac"
            else -> "audio/mpeg"
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null
            )?.use { c ->
                if (!c.moveToFirst()) return@use null
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx < 0) null else c.getString(idx)
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun extensionFor(uri: Uri, name: String): String {
        val fromName = name.substringAfterLast('.', "")
            .lowercase()
            .filter { it.isLetterOrDigit() }
        if (fromName.isNotEmpty() && fromName.length <= 5) return fromName
        return when (contentResolver.getType(uri)?.lowercase()) {
            "audio/mpeg", "audio/mp3" -> "mp3"
            "audio/mp4", "audio/aac", "audio/x-m4a" -> "m4a"
            "audio/ogg" -> "ogg"
            "audio/wav", "audio/x-wav", "audio/wave" -> "wav"
            "audio/flac", "audio/x-flac" -> "flac"
            else -> "mp3"
        }
    }

    private fun customSoundFile(): File? {
        return try {
            filesDir.listFiles()?.firstOrNull {
                it.name.startsWith("custom_ringtone.") &&
                    !it.name.endsWith(".new") &&
                    it.isFile &&
                    it.length() > 0
            }
        } catch (_: Exception) {
            null
        }
    }

    /**
     * Tiap slot nada (To-Do, waktu sholat, 10 menit sebelum sholat) punya
     * file dan entri MediaStore sendiri, supaya mengganti satu nada tidak
     * menghapus nada milik slot lain.
     */
    private fun soundPrefix(slot: String): String =
        if (slot.isEmpty()) "custom_ringtone" else "slot_${slot}_ringtone"

    private fun uriKey(slot: String): String =
        if (slot.isEmpty()) KEY_URI else "${KEY_URI}_$slot"

    private fun isOwnMedia(uri: String?): Boolean =
        !uri.isNullOrEmpty() && uri.startsWith("content://media/")

    private fun clearCustomSound(slot: String = "", except: String? = null) {
        val prefix = soundPrefix(slot)
        try {
            filesDir.listFiles()?.forEach {
                if (it.name.startsWith("$prefix.") && it.name != except) {
                    it.delete()
                }
            }
            if (except == null) {
                val sp = getSharedPreferences(PREFS_URI, Context.MODE_PRIVATE)
                val prev = sp.getString(uriKey(slot), null)
                if (isOwnMedia(prev)) {
                    try {
                        contentResolver.delete(Uri.parse(prev), null, null)
                    } catch (_: Exception) {
                    }
                }
                sp.edit().remove(uriKey(slot)).apply()
            }
        } catch (_: Exception) {
        }
    }

    private fun soundUri(sound: String): Uri? {
        val res = when (sound) {
            "ding" -> R.raw.notif_ding
            "chime" -> R.raw.notif_chime
            "lembut" -> R.raw.notif_lembut
            "kristal" -> R.raw.notif_kristal
            "pagi" -> R.raw.notif_pagi
            "tegas" -> R.raw.notif_tegas
            else -> 0
        }
        if (res != 0) return Uri.parse("android.resource://$packageName/$res")
        return RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
    }

    private fun startBgm(customUri: String, volume: Float) {
        val key = customUri.ifBlank { "__default__" }
        if (bgmPlayer != null && bgmKey == key) {
            try {
                bgmPlayer?.setVolume(volume, volume)
                if (bgmPlayer?.isPlaying != true) bgmPlayer?.start()
                return
            } catch (_: Exception) {}
        }
        stopBgm()
        try {
            val mp = if (customUri.isNotBlank()) {
                MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    setDataSource(this@MainActivity, Uri.parse(customUri))
                    isLooping = true
                    setVolume(volume, volume)
                    prepare()
                }
            } else {
                // TODO(release): Ganti res/raw/bgm_default.mp3 sebelum rilis publik!
                // Sumber sementara: https://youtu.be/CHKfXKt4H5k (cek hak cipta).
                MediaPlayer.create(this, R.raw.bgm_default)?.apply {
                    isLooping = true
                    setVolume(volume, volume)
                }
            } ?: return
            bgmPlayer = mp
            bgmKey = key
            mp.start()
        } catch (_: Exception) {
            stopBgm()
        }
    }

    private fun stopBgm() {
        try { bgmPlayer?.stop() } catch (_: Exception) {}
        try { bgmPlayer?.release() } catch (_: Exception) {}
        bgmPlayer = null
        bgmKey = ""
    }

    private fun playCoinDrop() = playSfx("coin_drop")

    private fun playSfx(name: String) {
        val resId = when (name) {
            "coin_drop" -> R.raw.coin_drop
            "sfx_ck" -> R.raw.sfx_ck
            "sfx_home" -> R.raw.sfx_home
            "sfx_delete" -> R.raw.sfx_delete
            "sfx_intro_v" -> R.raw.sfx_intro_v
            "sfx_intro_bolt" -> R.raw.sfx_intro_bolt
            "sfx_intro_curtain" -> R.raw.sfx_intro_curtain
            else -> return
        }
        try {
            val mp = MediaPlayer.create(this, resId) ?: return
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            mp.setOnCompletionListener {
                try { it.release() } catch (_: Exception) {}
            }
            mp.start()
        } catch (_: Exception) {}
    }

    private fun previewUri(uriStr: String) {
        stopPlayer()
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            if (uriStr.isNotEmpty()) {
                mp.setDataSource(this, Uri.parse(uriStr))
            } else {
                val file = customSoundFile()
                if (file != null) {
                    mp.setDataSource(file.absolutePath)
                } else {
                    val fallback = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        ?: return
                    mp.setDataSource(this, fallback)
                }
            }
            mp.isLooping = false
            mp.setOnCompletionListener { stopPlayer() }
            mp.prepare()
            mp.start()
            player = mp
        } catch (_: Exception) {
            stopPlayer()
        }
    }

    private fun startAlarm(sound: String, customUri: String) {
        stopPlayer()
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            var sourceSet = false
            val file = customSoundFile()
            if ((sound == "kustom" || (sound.isEmpty() && file != null)) && file != null) {
                mp.setDataSource(file.absolutePath)
                sourceSet = true
            }
            if (!sourceSet && (sound == "kustom" || sound == "hp") && customUri.isNotEmpty()) {
                try {
                    mp.setDataSource(this, Uri.parse(customUri))
                    sourceSet = true
                } catch (_: Exception) {
                }
            }
            if (!sourceSet) {
                val uri = soundUri(sound)
                if (uri != null) {
                    mp.setDataSource(this, uri)
                    sourceSet = true
                }
            }
            if (!sourceSet) return
            mp.isLooping = true
            mp.prepare()
            mp.start()
            player = mp
        } catch (_: Exception) {
            stopPlayer()
        }
    }

    private fun stopPlayer() {
        try {
            player?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (_: Exception) {
        } finally {
            player = null
        }
    }

    private fun setAlarmMode(on: Boolean) {
        if (on) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(true)
                setTurnScreenOn(true)
                try {
                    val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                    km.requestDismissKeyguard(this, null)
                } catch (_: Exception) {
                }
            } else {
                @Suppress("DEPRECATION")
                window.addFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            acquireWakeLock()
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(false)
                setTurnScreenOn(false)
            } else {
                @Suppress("DEPRECATION")
                window.clearFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
            releaseWakeLock()
        }
    }

    private fun acquireWakeLock() {
        if (wakeLock != null) return
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "selfvolta:alarm"
            ).also { it.acquire(10 * 60 * 1000L) }
        } catch (_: Exception) {
            wakeLock = null
        }
    }

    private fun releaseWakeLock() {
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {
        } finally {
            wakeLock = null
        }
    }

    private fun stopAlarm() {
        stopPlayer()
        setAlarmMode(false)
    }

    override fun onDestroy() {
        stopBgm()
        pendingPick?.let { it.error("canceled", "Pemilih file ditutup.", null) }
        pendingPick = null
        pendingSystemPick?.let { it.error("canceled", "Pemilih nada ditutup.", null) }
        pendingSystemPick = null
        stopAlarm()
        super.onDestroy()
    }
}
