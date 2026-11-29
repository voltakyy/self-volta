package com.selfvolta.self_volta

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject

/**
 * Penjadwal alarm native menggunakan AlarmManager.setAlarmClock().
 *
 * Berbeda dengan notifikasi terjadwal biasa, setAlarmClock menembus mode Doze,
 * menampilkan ikon alarm sistem, dan memicu AlarmReceiver -> AlarmService
 * agar suara alarm looping & layar penuh langsung aktif tanpa perlu mengetuk notifikasi.
 */
object AlarmScheduler {
    private const val PREFS = "sv_native_alarms_v1"
    private const val KEY_MAP = "alarms"

    fun schedule(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        payloadJson: String,
        sound: String,
        customUri: String,
        vibrate: Boolean
    ): Boolean {
        if (triggerAtMillis <= System.currentTimeMillis()) {
            cancel(context, id)
            return false
        }
        val data = JSONObject().apply {
            put("id", id)
            put("triggerAt", triggerAtMillis)
            put("payload", payloadJson)
            put("sound", sound)
            put("customUri", customUri)
            put("vibrate", vibrate)
        }
        saveEntry(context, id, data)
        return scheduleInternal(context, id, triggerAtMillis, payloadJson, sound, customUri, vibrate)
    }

    private fun scheduleInternal(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        payloadJson: String,
        sound: String,
        customUri: String,
        vibrate: Boolean
    ): Boolean {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val fireIntent = Intent(context, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_FIRE_ALARM
            putExtra(AlarmService.EXTRA_ID, id)
            putExtra(AlarmService.EXTRA_PAYLOAD, payloadJson)
            putExtra(AlarmService.EXTRA_SOUND, sound)
            putExtra(AlarmService.EXTRA_CUSTOM_URI, customUri)
            putExtra(AlarmService.EXTRA_VIBRATE, vibrate)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pending = PendingIntent.getBroadcast(context, requestCodeFor(id), fireIntent, piFlags)

        val showIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(AlarmService.EXTRA_PAYLOAD, payloadJson)
        }
        val showPending = PendingIntent.getActivity(context, requestCodeFor(id) + 1, showIntent, piFlags)

        return try {
            val info = AlarmManager.AlarmClockInfo(triggerAtMillis, showPending)
            am.setAlarmClock(info, pending)
            true
        } catch (_: SecurityException) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
                }
                true
            } catch (_: Exception) {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    fun cancel(context: Context, id: Int) {
        removeEntry(context, id)
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val fireIntent = Intent(context, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_FIRE_ALARM
        }
        val piFlags = PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        val pending = PendingIntent.getBroadcast(context, requestCodeFor(id), fireIntent, piFlags)
        if (pending != null) {
            am.cancel(pending)
            pending.cancel()
        }
    }

    fun cancelAll(context: Context) {
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = sp.getString(KEY_MAP, null) ?: return
        try {
            val map = JSONObject(raw)
            val keys = map.keys()
            while (keys.hasNext()) {
                val id = keys.next().toIntOrNull() ?: continue
                cancel(context, id)
            }
        } catch (_: Exception) {
        }
        sp.edit().remove(KEY_MAP).apply()
    }

    fun rescheduleAll(context: Context) {
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = sp.getString(KEY_MAP, null) ?: return
        val now = System.currentTimeMillis()
        try {
            val map = JSONObject(raw)
            val updated = JSONObject()
            val keys = map.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val obj = map.optJSONObject(key) ?: continue
                val id = obj.optInt("id", 0)
                val triggerAt = obj.optLong("triggerAt", 0L)
                if (id == 0 || triggerAt <= now) continue
                scheduleInternal(
                    context = context,
                    id = id,
                    triggerAtMillis = triggerAt,
                    payloadJson = obj.optString("payload", ""),
                    sound = obj.optString("sound", ""),
                    customUri = obj.optString("customUri", ""),
                    vibrate = obj.optBoolean("vibrate", true)
                )
                updated.put(key, obj)
            }
            sp.edit().putString(KEY_MAP, updated.toString()).apply()
        } catch (_: Exception) {
        }
    }

    fun removeEntry(context: Context, id: Int) {
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = sp.getString(KEY_MAP, null) ?: return
        try {
            val map = JSONObject(raw)
            map.remove(id.toString())
            sp.edit().putString(KEY_MAP, map.toString()).apply()
        } catch (_: Exception) {
        }
    }

    private fun saveEntry(context: Context, id: Int, entry: JSONObject) {
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = sp.getString(KEY_MAP, null)
        val map = try {
            if (raw.isNullOrEmpty()) JSONObject() else JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
        map.put(id.toString(), entry)
        sp.edit().putString(KEY_MAP, map.toString()).apply()
    }

    private fun requestCodeFor(id: Int): Int {
        return 500000 + ((id and 0x7FFFFFFF) % 100000) * 2
    }
}
