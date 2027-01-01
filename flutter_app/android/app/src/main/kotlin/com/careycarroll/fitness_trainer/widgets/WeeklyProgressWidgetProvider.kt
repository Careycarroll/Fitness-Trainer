package com.careycarroll.fitness_trainer.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Color
import android.os.Bundle
import android.widget.RemoteViews
import com.careycarroll.fitness_trainer.R
import java.util.Calendar

class WeeklyProgressWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (widgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, widgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateWidget(context, appWidgetManager, appWidgetId)
    }

    companion object {
        private val GREEN = Color.parseColor("#FF3FB950")
        private val DAY_LABELS = arrayOf("M", "T", "W", "T", "F", "S", "S")
        private val DAY_IDS = intArrayOf(
            R.id.tv_day_0,
            R.id.tv_day_1,
            R.id.tv_day_2,
            R.id.tv_day_3,
            R.id.tv_day_4,
            R.id.tv_day_5,
            R.id.tv_day_6,
        )

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_weekly_progress)
            val root = WidgetSnapshotStore.loadSnapshot(context)
            val theme = WidgetSnapshotStore.parseTheme(root)
            val weekly = root?.optJSONObject("weeklyProgress")

            views.setInt(R.id.widget_bg, "setColorFilter", theme.surface)
            views.setTextColor(R.id.tv_streak_title, theme.onSurface)
            views.setTextColor(R.id.tv_adherence_footer, theme.onSurfaceVariant)

            val savedWeekStart = weekly?.optString("weekStartIso", "") ?: ""
            val currentWeekStart = WidgetSnapshotStore.currentMondayIso()
            val isSameWeek = savedWeekStart.isNotEmpty() && savedWeekStart == currentWeekStart

            val target = weekly?.optInt("target", 4) ?: 4
            val completed = if (isSameWeek) (weekly?.optInt("completed", 0) ?: 0) else 0
            val streak = weekly?.optInt("streak", 0) ?: 0
            val adherentLast8 = weekly?.optInt("adherentLast8", 0) ?: 0

            val dayStates = mutableListOf<Int>()
            val rawDays = weekly?.optJSONArray("dayStates")
            for (i in 0 until 7) {
                val st = if (isSameWeek && rawDays != null) rawDays.optInt(i, 0) else 0
                dayStates.add(st)
            }

            val cal = Calendar.getInstance()
            val dow = cal.get(Calendar.DAY_OF_WEEK)
            val todayMon0 = if (dow == Calendar.SUNDAY) 6 else dow - Calendar.MONDAY

            views.setImageViewBitmap(
                R.id.iv_weekly_ring,
                WidgetCanvasRenderer.renderProgressRing(completed, target, theme),
            )

            // Native Mon..Sun indicator text (zero bitmap text stretching)
            for (i in 0 until 7) {
                val st = dayStates[i]
                val lbl = DAY_LABELS[i]
                when {
                    st == 2 -> {
                        views.setTextViewText(DAY_IDS[i], "$lbl●")
                        views.setTextColor(DAY_IDS[i], GREEN)
                    }
                    st == 1 -> {
                        views.setTextViewText(DAY_IDS[i], "$lbl○")
                        views.setTextColor(DAY_IDS[i], theme.accent)
                    }
                    i == todayMon0 -> {
                        views.setTextViewText(DAY_IDS[i], "[$lbl]")
                        views.setTextColor(DAY_IDS[i], theme.onSurface)
                    }
                    else -> {
                        views.setTextViewText(DAY_IDS[i], lbl)
                        views.setTextColor(DAY_IDS[i], theme.onSurfaceVariant)
                    }
                }
            }

            val streakLabel = if (streak == 1) "1 wk streak" else "$streak wk streak"
            views.setTextViewText(R.id.tv_streak_title, streakLabel)
            views.setTextViewText(R.id.tv_adherence_footer, "$adherentLast8/8 wks on target")

            views.setOnClickPendingIntent(
                R.id.widget_root,
                WidgetSnapshotStore.launchActionIntent(context, appWidgetId * 31 + 10, "open_trends"),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
