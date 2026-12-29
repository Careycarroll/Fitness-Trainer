package com.careycarroll.fitness_trainer

import android.app.ForegroundServiceStartNotAllowedException
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Foreground service keeping workout rest and conditioning countdown notifications
 * alive across backgrounding, Doze, and MainActivity destruction (#255).
 */
class TimerForegroundService : Service() {
    companion object {
        const val ACTION_START_OR_UPDATE =
            "com.careycarroll.fitness_trainer.TIMER_START_OR_UPDATE"
        const val ACTION_STOP = "com.careycarroll.fitness_trainer.TIMER_STOP"
        const val ACTION_TOGGLE_PAUSE =
            "com.careycarroll.fitness_trainer.TIMER_TOGGLE_PAUSE"
        const val ACTION_SKIP = "com.careycarroll.fitness_trainer.TIMER_SKIP"
        const val BROADCAST_TIMER_ACTION =
            "com.careycarroll.fitness_trainer.TIMER_ACTION_EVENT"

        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_REMAINING_SEC = "remainingSec"
        const val EXTRA_IS_RUNNING = "isRunning"
        const val EXTRA_ACTION = "action"

        const val CHANNEL_ONGOING_ID = "timer_ongoing"
        const val NOTIF_ONGOING_ID = 9001
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
                stopSelf()
                return START_NOT_STICKY
            }

            ACTION_TOGGLE_PAUSE -> {
                sendBroadcast(
                    Intent(BROADCAST_TIMER_ACTION)
                        .setPackage(packageName)
                        .putExtra(EXTRA_ACTION, "toggle_pause")
                )
                return START_NOT_STICKY
            }

            ACTION_SKIP -> {
                sendBroadcast(
                    Intent(BROADCAST_TIMER_ACTION)
                        .setPackage(packageName)
                        .putExtra(EXTRA_ACTION, "skip")
                )
                return START_NOT_STICKY
            }

            ACTION_START_OR_UPDATE -> {
                ensureOngoingChannel()
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "Workout Timer"
                val body = intent.getStringExtra(EXTRA_BODY) ?: ""
                val remainingSec = intent.getIntExtra(EXTRA_REMAINING_SEC, 0)
                val isRunning = intent.getBooleanExtra(EXTRA_IS_RUNNING, true)
                val notif = buildNotification(title, body, remainingSec, isRunning)

                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        startForeground(
                            NOTIF_ONGOING_ID,
                            notif,
                            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                        )
                    } else {
                        startForeground(NOTIF_ONGOING_ID, notif)
                    }
                } catch (e: Exception) {
                    // Android 12+ may disallow foreground service starts from background;
                    // fall back to a regular ongoing notification instead of crashing.
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        e is ForegroundServiceStartNotAllowedException
                    ) {
                        nm?.notify(NOTIF_ONGOING_ID, notif)
                    } else {
                        nm?.notify(NOTIF_ONGOING_ID, notif)
                    }
                }
            }
        }
        return START_NOT_STICKY
    }

    private fun ensureOngoingChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val ongoing = NotificationChannel(
            CHANNEL_ONGOING_ID,
            "Active Workout Timer",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Live countdown while a WOD or rest timer is running"
            setSound(null, null)
            enableVibration(false)
        }
        nm.createNotificationChannel(ongoing)
    }

    private fun buildNotification(
        title: String,
        body: String,
        remainingSec: Int,
        isRunning: Boolean
    ): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ONGOING_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(applicationInfo.icon)
            .setOngoing(isRunning)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(launchMainActivityPendingIntent())

        if (isRunning && remainingSec > 0) {
            builder
                .setUsesChronometer(true)
                .setWhen(System.currentTimeMillis() + remainingSec * 1000L)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(true)
            }
        }

        val toggleActionLabel = if (isRunning) "Pause" else "Resume"
        val togglePi = serviceActionPendingIntent(ACTION_TOGGLE_PAUSE, 101)
        val skipPi = serviceActionPendingIntent(ACTION_SKIP, 102)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            builder.addAction(
                Notification.Action.Builder(null, toggleActionLabel, togglePi).build()
            )
            builder.addAction(
                Notification.Action.Builder(null, "Skip", skipPi).build()
            )
        } else {
            @Suppress("DEPRECATION")
            builder.addAction(0, toggleActionLabel, togglePi)
            @Suppress("DEPRECATION")
            builder.addAction(0, "Skip", skipPi)
        }

        return builder.build()
    }

    private fun launchMainActivityPendingIntent(): PendingIntent {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(this, 0, launchIntent, flags)
    }

    private fun serviceActionPendingIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, TimerForegroundService::class.java).apply {
            this.action = action
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getService(this, requestCode, intent, flags)
    }
}
