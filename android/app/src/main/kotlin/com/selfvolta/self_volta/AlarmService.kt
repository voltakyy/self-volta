package com.selfvolta.self_volta

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import org.json.JSONObject
import java.io.File

/**
 * ForegroundService khusus alarm penuh SELF VOLTA.
 *
 * Saat waktu alarm tiba:
 * 1. Langsung menyalakan notifikasi prioritas maksimal + fullScreenIntent.
 * 2. Langsung memutar nada alarm secara LOOPING (kustom MP3/WAV, nada HP,
 *    atau bawaan) melalui stream USAGE_ALARM agar user pasti terbangun.
 * 3. Langsung meluncurkan MainActivity agar layar alarm penuh langsung tampil
 *    tanpa menunggu user mengetuk notifikasi (baik layar terkunci maupun menyala).
 */
class AlarmService : Service() {
    companion object {
        const val ACTION_START = "com.selfvolta.self_volta.ALARM_START"
        const val ACTION_STOP = "com.selfvolta.self_volta.ALARM_STOP"
        const val EXTRA_ID = "alarm_id"
        const val EXTRA_PAYLOAD = "alarm_payload"
        const val EXTRA_SOUND = "alarm_sound"
        const val EXTRA_CUSTOM_URI = "alarm_custom_uri"
        const val EXTRA_VIBRATE = "alarm_vibrate"

        private const val CHANNEL_ID = "sv_alarm_ringing_v1"
        private const val NOTIF_ID = 889911
        private const val PREFS_PENDING = "sv_pending_alarm_v1"
        private const val KEY_PAYLOAD = "pending_payload"

        @Volatile
        var isRinging: Boolean = false
            private set

        @Volatile
        var activePayload: String? = null
            private set

        fun stop(context: Context) {
            isRinging = false
            activePayload = null
            clearSavedPending(context)
            try {
                context.stopService(Intent(context, AlarmService::class.java))
            } catch (_: Exception) {
            }
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIF_ID)
        }

        fun savePending(context: Context, payload: String) {
            activePayload = payload
            context.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_PAYLOAD, payload)
                .apply()
        }

        fun getSavedPending(context: Context): String? {
            return activePayload ?: context.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                .getString(KEY_PAYLOAD, null)
        }

        fun clearSavedPending(context: Context) {
            activePayload = null
            context.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_PAYLOAD)
                .apply()
        }
    }

    private var player: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var vibrator: Vibrator? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopEverything()
            stopSelf()
            return START_NOT_STICKY
        }

        val id = intent?.getIntExtra(EXTRA_ID, 0) ?: 0
        val payload = intent?.getStringExtra(EXTRA_PAYLOAD).orEmpty()
        val sound = intent?.getStringExtra(EXTRA_SOUND).orEmpty()
        val customUri = intent?.getStringExtra(EXTRA_CUSTOM_URI).orEmpty()
        val vibrate = intent?.getBooleanExtra(EXTRA_VIBRATE, true) ?: true

        if (payload.isNotEmpty()) {
            savePending(this, payload)
        }

        val title = try {
            JSONObject(payload).optString("t", "Alarm Rutinitas")
        } catch (_: Exception) {
            "Alarm Rutinitas"
        }

        ensureChannel()
        acquireWakeLock()

        val fullScreenIntent = Intent(this, MainActivity::class.java).apply {
            action = "com.selfvolta.self_volta.OPEN_ALARM"
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            )
            putExtra(EXTRA_PAYLOAD, payload)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val fullScreenPending = PendingIntent.getActivity(this, NOTIF_ID, fullScreenIntent, piFlags)

        val dismissIntent = Intent(this, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_DISMISS_ALARM
            putExtra(EXTRA_ID, id)
        }
        val dismissPending = PendingIntent.getBroadcast(this, NOTIF_ID + 1, dismissIntent, piFlags)

        val snoozeIntent = Intent(this, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_SNOOZE_ALARM
            putExtra(EXTRA_ID, id)
            putExtra(EXTRA_PAYLOAD, payload)
            putExtra(EXTRA_SOUND, sound)
            putExtra(EXTRA_CUSTOM_URI, customUri)
            putExtra(EXTRA_VIBRATE, vibrate)
        }
        val snoozePending = PendingIntent.getBroadcast(this, NOTIF_ID + 2, snoozeIntent, piFlags)

        val notif = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Waktunya: $title")
            .setContentText("Alarm aktif · ketuk untuk membuka atau matikan")
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setSilent(true) // MediaPlayer service memutar audio looping USAGE_ALARM
            .setContentIntent(fullScreenPending)
            .setFullScreenIntent(fullScreenPending, true)
            .addAction(0, "+5 Menit", snoozePending)
            .addAction(0, "Matikan", dismissPending)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceCompat.startForeground(
                this,
                NOTIF_ID,
                notif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIF_ID, notif)
        }

        isRinging = true
        startLoopingSound(sound, customUri)
        if (vibrate) startVibration()

        // Buka Activity langsung agar layar alarm muncul otomatis baik saat HP
        // menyala/tidak terkunci (dengan izin overlay) maupun lewat fullScreenIntent.
        try {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || Settings.canDrawOverlays(this)) {
                startActivity(fullScreenIntent)
            }
        } catch (_: Exception) {
        }

        return START_STICKY
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        val ch = NotificationChannel(
            CHANNEL_ID,
            "Alarm Layar Penuh Berdering",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Menampilkan alarm penuh SELF VOLTA saat jadwal tiba"
            lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
            setSound(null, null)
            enableVibration(false)
            setBypassDnd(true)
        }
        nm.createNotificationChannel(ch)
    }

    private fun customRingtoneFile(): File? {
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

    private fun startLoopingSound(sound: String, customUri: String) {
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

            // 1) Jika ada file audio kustom tersimpan (atau dipilih 'kustom'), prioritaskan untuk alarm penuh
            val file = customRingtoneFile()
            if ((sound == "kustom" || (sound.isEmpty() && file != null)) && file != null) {
                mp.setDataSource(file.absolutePath)
                sourceSet = true
            }

            // 2) Jika memakai URI kustom / nada bawaan HP
            if (!sourceSet && (sound == "kustom" || sound == "hp") && customUri.isNotEmpty()) {
                try {
                    mp.setDataSource(this, Uri.parse(customUri))
                    sourceSet = true
                } catch (_: Exception) {
                }
            }

            // 3) Preset bawaan aplikasi
            if (!sourceSet) {
                val res = when (sound) {
                    "ding" -> R.raw.notif_ding
                    "chime" -> R.raw.notif_chime
                    "lembut" -> R.raw.notif_lembut
                    "kristal" -> R.raw.notif_kristal
                    "pagi" -> R.raw.notif_pagi
                    "tegas" -> R.raw.notif_tegas
                    else -> 0
                }
                if (res != 0) {
                    mp.setDataSource(this, Uri.parse("android.resource://$packageName/$res"))
                    sourceSet = true
                }
            }

            // 4) Fallback nada alarm default perangkat
            if (!sourceSet) {
                val fallback = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                if (fallback != null) {
                    mp.setDataSource(this, fallback)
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

    private fun startVibration() {
        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            vibrator = vib
            val pattern = longArrayOf(0, 600, 400, 600, 800)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vib.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(pattern, 0)
            }
        } catch (_: Exception) {
        }
    }

    private fun stopVibration() {
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        } finally {
            vibrator = null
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

    private fun acquireWakeLock() {
        if (wakeLock != null) return
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            @Suppress("DEPRECATION")
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "selfvolta:alarm_svc"
            ).also { it.acquire(10 * 60 * 1000L) }
        } catch (_: Exception) {
            try {
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "selfvolta:alarm_svc")
                    .also { it.acquire(10 * 60 * 1000L) }
            } catch (_: Exception) {
                wakeLock = null
            }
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

    private fun stopEverything() {
        isRinging = false
        stopPlayer()
        stopVibration()
        releaseWakeLock()
    }

    override fun onDestroy() {
        stopEverything()
        super.onDestroy()
    }
}
