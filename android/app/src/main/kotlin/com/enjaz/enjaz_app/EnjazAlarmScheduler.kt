package com.enjaz.enjaz_app

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import org.json.JSONObject

object EnjazAlarmScheduler {
    const val CHANNEL_ID = "enjaz_reminders_channel_v1"
    const val CHANNEL_NAME = "تذكيرات المهام"
    const val CHANNEL_DESC = "تنبيهات وتذكيرات المهام المجدولة في تطبيق إنجاز"
    private const val PREFS_NAME = "enjaz_scheduled_alarms"

    const val EXTRA_NOTIFICATION_ID = "notification_id"
    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = nm.getNotificationChannel(CHANNEL_ID)
            if (existing != null) return

            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val audioAttrs = AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                .build()

            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = CHANNEL_DESC
                enableLights(true)
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 300, 150, 300)
                setSound(soundUri, audioAttrs)
                setShowBadge(true)
            }
            nm.createNotificationChannel(channel)
        }
    }

    fun schedule(
        context: Context,
        notificationId: Int,
        triggerAtMillis: Long,
        title: String,
        body: String
    ) {
        ensureChannel(context)

        // حفظ بيانات المنبّه لإعادة الجدولة تلقائياً عند إعادة تشغيل الهاتف
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val json = JSONObject().apply {
            put("id", notificationId)
            put("triggerAtMillis", triggerAtMillis)
            put("title", title)
            put("body", body)
        }
        prefs.edit().putString(notificationId.toString(), json.toString()).apply()

        armAlarm(context, notificationId, triggerAtMillis, title, body)
    }

    private fun armAlarm(
        context: Context,
        notificationId: Int,
        triggerAtMillis: Long,
        title: String,
        body: String
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, EnjazNotificationReceiver::class.java).apply {
            action = "com.enjaz.enjaz_app.ACTION_FIRE_REMINDER"
            putExtra(EXTRA_NOTIFICATION_ID, notificationId)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getBroadcast(context, notificationId, intent, flags)

        val now = System.currentTimeMillis()
        val target = if (triggerAtMillis <= now) now + 1500L else triggerAtMillis

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (alarmManager.canScheduleExactAlarms()) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    target,
                    pendingIntent
                )
            } else {
                // بديل موثوق يعمل حتى في وضع Doze إن لم تتوفر صلاحية exact alarm
                val showIntent = PendingIntent.getActivity(
                    context,
                    notificationId,
                    Intent(context, MainActivity::class.java),
                    flags
                )
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(target, showIntent),
                    pendingIntent
                )
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                target,
                pendingIntent
            )
        } else {
            alarmManager.setExact(AlarmManager.RTC_WAKEUP, target, pendingIntent)
        }
    }

    fun cancel(context: Context, notificationId: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, EnjazNotificationReceiver::class.java).apply {
            action = "com.enjaz.enjaz_app.ACTION_FIRE_REMINDER"
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getBroadcast(context, notificationId, intent, flags)
        alarmManager.cancel(pendingIntent)

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(notificationId)

        removeStored(context, notificationId)
    }

    fun removeStored(context: Context, notificationId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().remove(notificationId.toString()).apply()
    }

    fun listPendingIds(context: Context): List<Int> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.all.keys.mapNotNull { it.toIntOrNull() }
    }

    fun rescheduleAllAfterBoot(context: Context) {
        ensureChannel(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        for ((key, raw) in prefs.all) {
            val str = raw as? String ?: continue
            try {
                val json = JSONObject(str)
                val id = json.getInt("id")
                val triggerAt = json.getLong("triggerAtMillis")
                val title = json.optString("title", "إنجاز — تذكير بمهمة")
                val body = json.optString("body", "")
                if (triggerAt > now - 60_000L) {
                    armAlarm(context, id, triggerAt, title, body)
                } else {
                    prefs.edit().remove(key).apply()
                }
            } catch (_: Exception) {
                prefs.edit().remove(key).apply()
            }
        }
    }
}
