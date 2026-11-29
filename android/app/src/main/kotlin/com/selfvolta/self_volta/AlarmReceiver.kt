package com.selfvolta.self_volta

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import androidx.core.content.ContextCompat
import org.json.JSONObject

class AlarmReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_FIRE_ALARM = "com.selfvolta.self_volta.ACTION_FIRE_ALARM"
        const val ACTION_DISMISS_ALARM = "com.selfvolta.self_volta.ACTION_DISMISS_ALARM"
        const val ACTION_SNOOZE_ALARM = "com.selfvolta.self_volta.ACTION_SNOOZE_ALARM"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON" -> {
                AlarmScheduler.rescheduleAll(context)
            }

            ACTION_FIRE_ALARM -> {
                val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                val wl = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "selfvolta:receiver")
                try {
                    wl.acquire(15_000L)
                } catch (_: Exception) {
                }
                val id = intent.getIntExtra(AlarmService.EXTRA_ID, 0)
                if (id != 0) {
                    AlarmScheduler.removeEntry(context, id)
                }
                val svc = Intent(context, AlarmService::class.java).apply {
                    action = AlarmService.ACTION_START
                    putExtra(AlarmService.EXTRA_ID, id)
                    putExtra(AlarmService.EXTRA_PAYLOAD, intent.getStringExtra(AlarmService.EXTRA_PAYLOAD) ?: "")
                    putExtra(AlarmService.EXTRA_SOUND, intent.getStringExtra(AlarmService.EXTRA_SOUND) ?: "")
                    putExtra(AlarmService.EXTRA_CUSTOM_URI, intent.getStringExtra(AlarmService.EXTRA_CUSTOM_URI) ?: "")
                    putExtra(AlarmService.EXTRA_VIBRATE, intent.getBooleanExtra(AlarmService.EXTRA_VIBRATE, true))
                }
                try {
                    ContextCompat.startForegroundService(context, svc)
                } catch (_: Exception) {
                    try {
                        context.startService(svc)
                    } catch (_: Exception) {
                    }
                } finally {
                    try {
                        if (wl.isHeld) wl.release()
                    } catch (_: Exception) {
                    }
                }
            }

            ACTION_DISMISS_ALARM -> {
                AlarmService.stop(context)
            }

            ACTION_SNOOZE_ALARM -> {
                val id = intent.getIntExtra(AlarmService.EXTRA_ID, 0)
                val payload = intent.getStringExtra(AlarmService.EXTRA_PAYLOAD) ?: ""
                val sound = intent.getStringExtra(AlarmService.EXTRA_SOUND) ?: ""
                val customUri = intent.getStringExtra(AlarmService.EXTRA_CUSTOM_URI) ?: ""
                val vibrate = intent.getBooleanExtra(AlarmService.EXTRA_VIBRATE, true)
                AlarmService.stop(context)
                if (id != 0 && payload.isNotEmpty()) {
                    val triggerAt = System.currentTimeMillis() + 5 * 60_000L
                    val updatedPayload = try {
                        val cal = java.util.Calendar.getInstance().apply {
                            timeInMillis = triggerAt
                        }
                        JSONObject(payload).apply {
                            put("tm", cal.get(java.util.Calendar.HOUR_OF_DAY) * 60 + cal.get(java.util.Calendar.MINUTE))
                        }.toString()
                    } catch (_: Exception) {
                        payload
                    }
                    AlarmScheduler.schedule(context, id, triggerAt, updatedPayload, sound, customUri, vibrate)
                }
            }
        }
    }
}
