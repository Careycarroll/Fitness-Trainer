package com.careycarroll.fitness_trainer.reminders

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.careycarroll.fitness_trainer.widgets.WidgetSnapshotStore
import org.json.JSONObject

object ReminderScheduler {
    const val PREFS_NAME = "ft_reminders_v1"
    const val KEY_PAYLOAD_JSON = "payload_json"
    const val KEY_SCHEDULED_IDS = "scheduled_ids"
    const val KEY_LAST_WORKOUT_DATE = "last_workout_notified_date"

    const val CHANNEL_ID = "ft_workout_reminders"
    const val ACTION_FIRE = "com.careycarroll.fitness_trainer.ACTION_FIRE_REMINDER"
    const val ACTION_SNOOZE = "com.careycarroll.fitness_trainer.ACTION_SNOOZE_REMINDER"

    const val EXTRA_ID = "rem_id"
    const val EXTRA_KIND = "rem_kind"
    const val EXTRA_ISO_DATE = "rem_iso_date"
    const val EXTRA_TITLE = "rem_title"
    const val EXTRA_BODY = "rem_body"
    const val EXTRA_ACTION = "rem_action"
    const val EXTRA_SESSION_ID = "rem_session_id"
    const val EXTRA_SKIP_COMPLETED = "rem_skip_completed"
    const val EXTRA_IS_SNOOZE = "rem_is_snooze"

    private const val SNOOZE_REQUEST_CODE = 98765
    private const val TEST_NOTIF_ID = 98766

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Workout & Meal Reminders",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Scheduled workout, meal logging, weigh-in, and weekly target reminders"
        }
        nm.createNotificationChannel(channel)
    }

    fun canPostNotifications(context: Context): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    }

    fun scheduleFromJson(context: Context, json: String) {
        ensureChannel(context)
        cancelTrackedAlarms(context)

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_PAYLOAD_JSON, json).apply()

        val root = try {
            JSONObject(json)
        } catch (_: Exception) {
            return
        }
        val skipCompleted = root.optBoolean("skipCompletedWorkout", true)
        val arr = root.optJSONArray("reminders") ?: return
        val nowMs = System.currentTimeMillis()
        val scheduledIds = mutableSetOf<String>()

        for (i in 0 until arr.length()) {
            val item = arr.optJSONObject(i) ?: continue
            val id = item.optInt("id", 0)
            val fireAt = item.optLong("fireAtEpochMs", 0L)
            if (id <= 0 || fireAt <= nowMs) continue

            val intent = Intent(context, WorkoutReminderReceiver::class.java).apply {
                action = ACTION_FIRE
                putExtra(EXTRA_ID, id)
                putExtra(EXTRA_KIND, item.optString("kind", "workout"))
                putExtra(EXTRA_ISO_DATE, item.optString("isoDate", ""))
                putExtra(EXTRA_TITLE, item.optString("title", "Fitness Trainer"))
                putExtra(EXTRA_BODY, item.optString("body", ""))
                putExtra(EXTRA_ACTION, item.optString("action", "open_home"))
                if (item.has("sessionId") && !item.isNull("sessionId")) {
                    putExtra(EXTRA_SESSION_ID, item.optString("sessionId"))
                }
                putExtra(EXTRA_SKIP_COMPLETED, skipCompleted)
                putExtra(EXTRA_IS_SNOOZE, false)
            }
            scheduleAlarm(context, id, fireAt, intent)
            scheduledIds.add(id.toString())
        }

        prefs.edit().putStringSet(KEY_SCHEDULED_IDS, scheduledIds).apply()
    }

    fun cancelAll(context: Context) {
        cancelTrackedAlarms(context)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_PAYLOAD_JSON)
            .remove(KEY_SCHEDULED_IDS)
            .apply()
    }

    fun rescheduleSaved(context: Context) {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_PAYLOAD_JSON, null)
        if (!raw.isNullOrBlank()) {
            scheduleFromJson(context, raw)
        }
    }

    fun scheduleSnooze(
        context: Context,
        title: String,
        body: String,
        action: String,
        sessionId: String?,
        isoDate: String?,
    ) {
        ensureChannel(context)
        val fireAt = System.currentTimeMillis() + 60L * 60L * 1000L
        val intent = Intent(context, WorkoutReminderReceiver::class.java).apply {
            this.action = ACTION_FIRE
            putExtra(EXTRA_ID, SNOOZE_REQUEST_CODE)
            putExtra(EXTRA_KIND, "workout")
            putExtra(EXTRA_ISO_DATE, isoDate ?: WidgetSnapshotStore.todayIso())
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_ACTION, action)
            if (!sessionId.isNullOrBlank()) {
                putExtra(EXTRA_SESSION_ID, sessionId)
            }
            putExtra(EXTRA_SKIP_COMPLETED, true)
            putExtra(EXTRA_IS_SNOOZE, true)
        }
        scheduleAlarm(context, SNOOZE_REQUEST_CODE, fireAt, intent)
    }

    fun postTestReminder(context: Context): Boolean {
        ensureChannel(context)
        if (!canPostNotifications(context)) return false
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return false
        val tapIntent = WidgetSnapshotStore.launchActionIntent(
            context,
            TEST_NOTIF_ID,
            "open_home",
            isoDate = WidgetSnapshotStore.todayIso(),
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder
            .setContentTitle("Fitness Trainer Reminder Test")
            .setContentText("Your workout & meal reminders are ready.")
            .setSmallIcon(context.applicationInfo.icon)
            .setAutoCancel(true)
            .setContentIntent(tapIntent)
        nm.notify(TEST_NOTIF_ID, builder.build())
        return true
    }

    private fun cancelTrackedAlarms(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val existing = prefs.getStringSet(KEY_SCHEDULED_IDS, emptySet()) ?: emptySet()
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_NO_CREATE
        }
        for (idStr in existing) {
            val id = idStr.toIntOrNull() ?: continue
            val intent = Intent(context, WorkoutReminderReceiver::class.java).apply {
                action = ACTION_FIRE
            }
            val pi = PendingIntent.getBroadcast(context, id, intent, piFlags)
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
        }
    }

    private fun scheduleAlarm(
        context: Context,
        requestCode: Int,
        fireAtEpochMs: Long,
        intent: Intent,
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pi = PendingIntent.getBroadcast(context, requestCode, intent, piFlags)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (am.canScheduleExactAlarms()) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAtEpochMs, pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAtEpochMs, pi)
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAtEpochMs, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, fireAtEpochMs, pi)
            }
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAtEpochMs, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, fireAtEpochMs, pi)
            }
        }
    }
}
