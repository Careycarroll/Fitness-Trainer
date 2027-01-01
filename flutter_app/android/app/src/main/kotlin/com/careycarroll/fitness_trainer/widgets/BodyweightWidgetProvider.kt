package com.careycarroll.fitness_trainer.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Color
import android.os.Bundle
import android.widget.RemoteViews
import com.careycarroll.fitness_trainer.R
import java.util.Locale

class BodyweightWidgetProvider : AppWidgetProvider() {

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

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val root = WidgetSnapshotStore.loadSnapshot(context)
            val theme = WidgetSnapshotStore.parseTheme(root)
            val today = WidgetSnapshotStore.todayIso()
            val bw = root?.optJSONObject("bodyweight")

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110)
            val minH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 56)

            val unit = bw?.optString("unit", "lb") ?: "lb"
            val hasWeight = bw != null && !bw.isNull("latestWeight")
            val latest = if (hasWeight) bw!!.optDouble("latestWeight", 0.0) else null
            val latestDate = bw?.optString("latestDateIso", "") ?: ""
            val loggedToday = hasWeight && latestDate == today
            val avg = if (bw != null && !bw.isNull("sevenDayAvg")) bw.optDouble("sevenDayAvg") else null
            val delta = if (bw != null && !bw.isNull("sevenDayDelta")) bw.optDouble("sevenDayDelta") else null

            val points = mutableListOf<Double>()
            val rawPts = bw?.optJSONArray("recentPoints")
            if (rawPts != null) {
                for (i in 0 until rawPts.length()) {
                    points.add(rawPts.optDouble(i))
                }
            }

            val logPending = WidgetSnapshotStore.launchActionIntent(
                context,
                appWidgetId * 31 + 40,
                "log_weight",
                isoDate = today,
            )

            val layoutId = when {
                minW < 105 && minH < 105 -> R.layout.widget_bodyweight_1x1
                minH >= 105 -> R.layout.widget_bodyweight_2x2
                else -> R.layout.widget_bodyweight_2x1
            }
            val views = RemoteViews(context.packageName, layoutId)
            views.setInt(R.id.widget_bg, "setColorFilter", theme.surface)
            views.setOnClickPendingIntent(R.id.widget_root, logPending)

            val valStr = if (latest != null) String.format(Locale.US, "%.1f", latest) else "--.-"
            val deltaStr = if (delta != null) {
                val sign = if (delta >= 0) "+" else ""
                String.format(Locale.US, "%s%.1f %s", sign, delta, unit)
            } else {
                if (loggedToday) "Logged today" else "Tap to weigh in"
            }

            when (layoutId) {
                R.layout.widget_bodyweight_1x1 -> {
                    views.setTextViewText(R.id.tv_bw_status, if (loggedToday) "TODAY ✓" else "WEIGHT")
                    views.setTextColor(R.id.tv_bw_status, if (loggedToday) GREEN else theme.accent)
                    views.setTextViewText(R.id.tv_bw_value, valStr)
                    views.setTextColor(R.id.tv_bw_value, theme.onSurface)
                    views.setTextViewText(R.id.tv_bw_unit, "$unit · +")
                    views.setTextColor(R.id.tv_bw_unit, theme.onSurfaceVariant)
                }

                R.layout.widget_bodyweight_2x1 -> {
                    views.setTextViewText(R.id.tv_bw_value, "$valStr $unit")
                    views.setTextColor(R.id.tv_bw_value, theme.onSurface)
                    views.setTextViewText(R.id.tv_bw_delta, deltaStr)
                    views.setTextColor(R.id.tv_bw_delta, if (loggedToday) GREEN else theme.onSurfaceVariant)
                    views.setInt(R.id.btn_bw_log_bg, "setColorFilter", if (loggedToday) theme.surfaceVariant else theme.accent)
                    views.setTextViewText(R.id.tv_bw_log_icon, if (loggedToday) "✓" else "+")
                    views.setTextColor(R.id.tv_bw_log_icon, if (loggedToday) GREEN else theme.onAccent)
                    views.setOnClickPendingIntent(R.id.btn_bw_log, logPending)
                }

                else -> {
                    views.setTextViewText(R.id.tv_bw_value, "$valStr $unit")
                    views.setTextColor(R.id.tv_bw_value, theme.onSurface)
                    views.setTextViewText(R.id.tv_bw_delta, if (delta != null) deltaStr else "")
                    views.setTextColor(R.id.tv_bw_delta, GREEN)
                    val avgStr = if (avg != null) {
                        String.format(Locale.US, "7d avg: %.1f %s", avg, unit)
                    } else {
                        "7d avg: --"
                    }
                    views.setTextViewText(R.id.tv_bw_avg, avgStr)
                    views.setTextColor(R.id.tv_bw_avg, theme.onSurfaceVariant)
                    views.setImageViewBitmap(
                        R.id.iv_bw_sparkline,
                        WidgetCanvasRenderer.renderSparkline(points, theme),
                    )
                    views.setInt(R.id.btn_bw_log_bg, "setColorFilter", if (loggedToday) theme.surfaceVariant else theme.accent)
                    views.setTextViewText(R.id.tv_bw_log_label, if (loggedToday) "Logged ✓" else "Log Today")
                    views.setTextColor(R.id.tv_bw_log_label, if (loggedToday) GREEN else theme.onAccent)
                    views.setOnClickPendingIntent(R.id.btn_bw_log, logPending)
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
