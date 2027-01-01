package com.careycarroll.fitness_trainer.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.careycarroll.fitness_trainer.R

class TodayWorkoutWidgetProvider : AppWidgetProvider() {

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
        private val EX_IDS = intArrayOf(
            R.id.tv_ex_0,
            R.id.tv_ex_1,
            R.id.tv_ex_2,
            R.id.tv_ex_3,
            R.id.tv_ex_4,
        )

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_today_workout)
            val root = WidgetSnapshotStore.loadSnapshot(context)
            val theme = WidgetSnapshotStore.parseTheme(root)
            val today = WidgetSnapshotStore.todayIso()

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 160)
            val isWide = minWidthDp >= 240
            val isCompact = minWidthDp < 185

            // Apply theme colors
            views.setInt(R.id.widget_bg, "setColorFilter", theme.surface)
            views.setTextColor(R.id.tv_workout_title, theme.onSurface)
            views.setTextColor(R.id.tv_workout_subtitle, theme.onSurfaceVariant)
            views.setTextColor(R.id.tv_more_badge, theme.onSurfaceVariant)
            views.setTextColor(R.id.tv_ex_header, theme.onSurfaceVariant)
            views.setTextColor(R.id.tv_ex_more, theme.onSurfaceVariant)
            for (exId in EX_IDS) {
                views.setTextColor(exId, theme.onSurface)
            }
            views.setInt(R.id.btn_primary_bg, "setColorFilter", theme.accent)
            views.setTextColor(R.id.tv_primary_action, theme.onAccent)
            views.setInt(R.id.btn_secondary_bg, "setColorFilter", theme.surfaceVariant)
            views.setTextColor(R.id.tv_secondary_action, theme.onSurface)

            val active = WidgetSnapshotStore.parseWorkoutEntry(root?.optJSONObject("inProgressSession"))
            val weekSessions = WidgetSnapshotStore.parseWeekSessions(root)
            val todaySessions = weekSessions.filter { it.isoDate == today }
            val nextPlanned = weekSessions.firstOrNull { it.isoDate > today && it.status == "planned" }

            // Root tap opens Home
            views.setOnClickPendingIntent(
                R.id.widget_root,
                WidgetSnapshotStore.launchActionIntent(context, appWidgetId * 31 + 1, "open_home"),
            )

            var displayedExercises: List<String> = emptyList()

            when {
                active != null -> {
                    displayedExercises = active.exerciseNames
                    views.setTextViewText(R.id.tv_status_badge, "IN PROGRESS")
                    views.setTextColor(R.id.tv_status_badge, theme.accent)
                    views.setTextViewText(R.id.tv_workout_title, active.title)
                    val sub = if (active.totalSets > 0) {
                        "${active.completedSets} / ${active.totalSets} sets logged"
                    } else if (active.exerciseCount > 0) {
                        "${active.exerciseCount} exercises"
                    } else {
                        "Active workout session"
                    }
                    views.setTextViewText(R.id.tv_workout_subtitle, sub)
                    views.setTextViewText(R.id.tv_primary_action, "Resume")
                    views.setOnClickPendingIntent(
                        R.id.btn_primary_action,
                        WidgetSnapshotStore.launchActionIntent(
                            context,
                            appWidgetId * 31 + 2,
                            "resume_session",
                            sessionId = active.id,
                        ),
                    )
                    views.setViewVisibility(R.id.btn_secondary_action, View.GONE)
                    views.setViewVisibility(R.id.tv_more_badge, View.GONE)
                }

                todaySessions.any { it.status == "planned" } -> {
                    val planned = todaySessions.first { it.status == "planned" }
                    displayedExercises = planned.exerciseNames
                    views.setTextViewText(R.id.tv_status_badge, "TODAY")
                    views.setTextColor(R.id.tv_status_badge, theme.accent)
                    views.setTextViewText(R.id.tv_workout_title, planned.title)
                    val sub = if (planned.exerciseCount > 0) {
                        "${planned.exerciseCount} exercises · Scheduled"
                    } else {
                        "Scheduled for today"
                    }
                    views.setTextViewText(R.id.tv_workout_subtitle, sub)
                    views.setTextViewText(R.id.tv_primary_action, if (isCompact) "Start" else "Start Workout")
                    views.setOnClickPendingIntent(
                        R.id.btn_primary_action,
                        WidgetSnapshotStore.launchActionIntent(
                            context,
                            appWidgetId * 31 + 2,
                            "start_session",
                            sessionId = planned.id,
                            isoDate = today,
                        ),
                    )
                    if (todaySessions.size > 1) {
                        views.setViewVisibility(R.id.tv_more_badge, View.VISIBLE)
                        views.setTextViewText(R.id.tv_more_badge, "+${todaySessions.size - 1} more")
                    } else {
                        views.setViewVisibility(R.id.tv_more_badge, View.GONE)
                    }
                    views.setViewVisibility(
                        R.id.btn_secondary_action,
                        if (isCompact) View.GONE else View.VISIBLE,
                    )
                    views.setTextViewText(R.id.tv_secondary_action, "WOD")
                    views.setOnClickPendingIntent(
                        R.id.btn_secondary_action,
                        WidgetSnapshotStore.launchActionIntent(
                            context,
                            appWidgetId * 31 + 3,
                            "quick_wod",
                            isoDate = today,
                        ),
                    )
                }

                todaySessions.any { it.status == "completed" } -> {
                    val done = todaySessions.first { it.status == "completed" }
                    displayedExercises = nextPlanned?.exerciseNames ?: done.exerciseNames
                    views.setTextViewText(R.id.tv_status_badge, "DONE ✓")
                    views.setTextColor(R.id.tv_status_badge, GREEN)
                    views.setTextViewText(R.id.tv_workout_title, done.title)
                    views.setTextViewText(
                        R.id.tv_workout_subtitle,
                        if (nextPlanned != null) "Next: ${nextPlanned.isoDate} · ${nextPlanned.title}" else "Workout completed today",
                    )
                    views.setTextViewText(R.id.tv_primary_action, "Quick WOD")
                    views.setOnClickPendingIntent(
                        R.id.btn_primary_action,
                        WidgetSnapshotStore.launchActionIntent(
                            context,
                            appWidgetId * 31 + 2,
                            "quick_wod",
                            isoDate = today,
                        ),
                    )
                    views.setViewVisibility(R.id.btn_secondary_action, View.GONE)
                    views.setViewVisibility(R.id.tv_more_badge, View.GONE)
                }

                else -> {
                    displayedExercises = nextPlanned?.exerciseNames ?: emptyList()
                    views.setTextViewText(R.id.tv_status_badge, "REST DAY")
                    views.setTextColor(R.id.tv_status_badge, theme.onSurfaceVariant)
                    views.setTextViewText(
                        R.id.tv_workout_title,
                        if (nextPlanned != null) "Next: ${nextPlanned.title}" else "No workout scheduled",
                    )
                    views.setTextViewText(
                        R.id.tv_workout_subtitle,
                        if (nextPlanned != null) "Scheduled for ${nextPlanned.isoDate}" else "Launch a Quick WOD or empty session",
                    )
                    views.setTextViewText(R.id.tv_primary_action, "Quick WOD")
                    views.setOnClickPendingIntent(
                        R.id.btn_primary_action,
                        WidgetSnapshotStore.launchActionIntent(
                            context,
                            appWidgetId * 31 + 2,
                            "quick_wod",
                            isoDate = today,
                        ),
                    )
                    views.setViewVisibility(
                        R.id.btn_secondary_action,
                        if (isCompact) View.GONE else View.VISIBLE,
                    )
                    views.setTextViewText(R.id.tv_secondary_action, "+ Empty")
                    views.setOnClickPendingIntent(
                        R.id.btn_secondary_action,
                        WidgetSnapshotStore.launchActionIntent(
                            context,
                            appWidgetId * 31 + 3,
                            "new_empty_workout",
                            isoDate = today,
                        ),
                    )
                    views.setViewVisibility(R.id.tv_more_badge, View.GONE)
                }
            }

            // Show actual exercises panel when resized wide on tablet/phone
            if (isWide && displayedExercises.isNotEmpty()) {
                views.setViewVisibility(R.id.ll_exercises_panel, View.VISIBLE)
                val maxEx = EX_IDS.size
                for (i in 0 until maxEx) {
                    if (i < displayedExercises.size) {
                        views.setViewVisibility(EX_IDS[i], View.VISIBLE)
                        views.setTextViewText(EX_IDS[i], "• ${displayedExercises[i]}")
                    } else {
                        views.setViewVisibility(EX_IDS[i], View.GONE)
                    }
                }
                if (displayedExercises.size > maxEx) {
                    views.setViewVisibility(R.id.tv_ex_more, View.VISIBLE)
                    views.setTextViewText(R.id.tv_ex_more, "+${displayedExercises.size - maxEx} more")
                } else {
                    views.setViewVisibility(R.id.tv_ex_more, View.GONE)
                }
            } else {
                views.setViewVisibility(R.id.ll_exercises_panel, View.GONE)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
