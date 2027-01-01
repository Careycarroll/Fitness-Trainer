package com.careycarroll.fitness_trainer.reminders

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import com.careycarroll.fitness_trainer.widgets.WidgetSnapshotStore

class WorkoutReminderReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ReminderScheduler.ACTION_SNOOZE -> handleSnooze(context, intent)
            ReminderScheduler.ACTION_FIRE -> handleFire(context, intent)
        }
    }

    private fun handleSnooze(context: Context, intent: Intent) {
        val notifId = intent.getIntExtra(ReminderScheduler.EXTRA_ID, 0)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        if (notifId != 0) nm?.cancel(notifId)

        ReminderScheduler.scheduleSnooze(
            context = context,
            title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "Workout Reminder",
            body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: "Tap to start your workout",
            action = intent.getStringExtra(ReminderScheduler.EXTRA_ACTION) ?: "open_home",
            sessionId = intent.getStringExtra(ReminderScheduler.EXTRA_SESSION_ID),
            isoDate = intent.getStringExtra(ReminderScheduler.EXTRA_ISO_DATE),
        )
    }

    private fun handleFire(context: Context, intent: Intent) {
        ReminderScheduler.ensureChannel(context)
        if (!ReminderScheduler.canPostNotifications(context)) return

        val id = intent.getIntExtra(ReminderScheduler.EXTRA_ID, 1001)
        val kind = intent.getStringExtra(ReminderScheduler.EXTRA_KIND) ?: "workout"
        val isoDate = intent.getStringExtra(ReminderScheduler.EXTRA_ISO_DATE)
            ?: WidgetSnapshotStore.todayIso()
        val title = intent.getStringExtra(ReminderScheduler.EXTRA_TITLE) ?: "Fitness Trainer"
        val body = intent.getStringExtra(ReminderScheduler.EXTRA_BODY) ?: ""
        val action = intent.getStringExtra(ReminderScheduler.EXTRA_ACTION) ?: "open_home"
        val sessionId = intent.getStringExtra(ReminderScheduler.EXTRA_SESSION_ID)
        val skipCompleted = intent.getBooleanExtra(ReminderScheduler.EXTRA_SKIP_COMPLETED, true)
        val isSnooze = intent.getBooleanExtra(ReminderScheduler.EXTRA_IS_SNOOZE, false)

        val today = WidgetSnapshotStore.todayIso()

        if (kind == "workout") {
            val prefs = context.getSharedPreferences(ReminderScheduler.PREFS_NAME, Context.MODE_PRIVATE)
            // Hard once-a-day cap unless explicitly snoozed
            if (!isSnooze && prefs.getString(ReminderScheduler.KEY_LAST_WORKOUT_DATE, null) == today) {
                return
            }
            // Live snapshot check: suppress if user already started or completed today's workout
            if (skipCompleted && hasActiveOrCompletedWorkoutToday(context, today)) {
                return
            }
            prefs.edit().putString(ReminderScheduler.KEY_LAST_WORKOUT_DATE, today).apply()
        }

        val tapIntent = WidgetSnapshotStore.launchActionIntent(
            context = context,
            requestCode = 70000 + id,
            action = action,
            sessionId = sessionId,
            isoDate = isoDate,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, ReminderScheduler.CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(context.applicationInfo.icon)
            .setAutoCancel(true)
            .setContentIntent(tapIntent)

        if (kind == "workout") {
            val snoozeIntent = Intent(context, WorkoutReminderReceiver::class.java).apply {
                this.action = ReminderScheduler.ACTION_SNOOZE
                putExtra(ReminderScheduler.EXTRA_ID, id)
                putExtra(ReminderScheduler.EXTRA_TITLE, title)
                putExtra(ReminderScheduler.EXTRA_BODY, body)
                putExtra(ReminderScheduler.EXTRA_ACTION, action)
                if (!sessionId.isNullOrBlank()) {
                    putExtra(ReminderScheduler.EXTRA_SESSION_ID, sessionId)
                }
                putExtra(ReminderScheduler.EXTRA_ISO_DATE, isoDate)
            }
            val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val snoozePi = PendingIntent.getBroadcast(context, 80000 + id, snoozeIntent, piFlags)

            @Suppress("DEPRECATION")
            builder.addAction(0, "Start Workout", tapIntent)
            @Suppress("DEPRECATION")
            builder.addAction(0, "Snooze 1h", snoozePi)
        }

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        nm.notify(id, builder.build())
    }

    private fun hasActiveOrCompletedWorkoutToday(context: Context, today: String): Boolean {
        val root = WidgetSnapshotStore.loadSnapshot(context) ?: return false
        val active = WidgetSnapshotStore.parseWorkoutEntry(root.optJSONObject("inProgressSession"))
        if (active != null && active.isoDate == today) return true
        val sessions = WidgetSnapshotStore.parseWeekSessions(root)
        return sessions.any {
            it.isoDate == today && (it.status == "completed" || it.status == "in_progress")
        }
    }
}
