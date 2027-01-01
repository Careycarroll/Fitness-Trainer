package com.careycarroll.fitness_trainer.widgets

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Refreshes all Fitness Trainer home-screen widgets when the local date, clock,
 * timezone, or installed APK version changes—keeping midnight rollover accurate
 * without waking the Flutter engine in the background.
 */
class WidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            -> WidgetSnapshotStore.updateAllWidgets(context)
        }
    }
}
