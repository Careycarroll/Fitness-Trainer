package com.careycarroll.fitness_trainer.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.careycarroll.fitness_trainer.R
import java.util.Locale

class VolumeLandmarksWidgetProvider : AppWidgetProvider() {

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
        private val BLUE = Color.parseColor("#FF58A6FF")
        private val AMBER = Color.parseColor("#FFF4A261")
        private val RED = Color.parseColor("#FFF85149")

        private val ROW_IDS = intArrayOf(
            R.id.row_muscle_0,
            R.id.row_muscle_1,
            R.id.row_muscle_2,
            R.id.row_muscle_3,
            R.id.row_muscle_4,
            R.id.row_muscle_5,
        )
        private val NAME_IDS = intArrayOf(
            R.id.tv_muscle_name_0,
            R.id.tv_muscle_name_1,
            R.id.tv_muscle_name_2,
            R.id.tv_muscle_name_3,
            R.id.tv_muscle_name_4,
            R.id.tv_muscle_name_5,
        )
        private val VAL_IDS = intArrayOf(
            R.id.tv_muscle_val_0,
            R.id.tv_muscle_val_1,
            R.id.tv_muscle_val_2,
            R.id.tv_muscle_val_3,
            R.id.tv_muscle_val_4,
            R.id.tv_muscle_val_5,
        )
        private val BAR_IDS = intArrayOf(
            R.id.iv_muscle_bar_0,
            R.id.iv_muscle_bar_1,
            R.id.iv_muscle_bar_2,
            R.id.iv_muscle_bar_3,
            R.id.iv_muscle_bar_4,
            R.id.iv_muscle_bar_5,
        )

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_volume_landmarks)
            val root = WidgetSnapshotStore.loadSnapshot(context)
            val theme = WidgetSnapshotStore.parseTheme(root)
            val vol = root?.optJSONObject("volumeSummary")

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minHeightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 120)
            val maxRows = if (minHeightDp >= 180) 6 else 4

            views.setInt(R.id.widget_bg, "setColorFilter", theme.surface)
            views.setTextColor(R.id.tv_volume_title, theme.onSurface)
            views.setTextColor(R.id.tv_volume_footer, theme.onSurfaceVariant)
            views.setTextColor(R.id.tv_volume_empty, theme.onSurfaceVariant)

            val muscles = WidgetSnapshotStore.resolveRollingMuscleBars(root)
            val overMrvCount = muscles.count { it.sets > it.mrv }
            val productiveCount = muscles.count { it.sets >= it.mev && it.sets <= it.mrv }
            val severity = vol?.optString("deloadSeverity", "none") ?: "none"

            when {
                severity == "recommended" -> {
                    views.setTextViewText(R.id.tv_deload_badge, "DELOAD DUE")
                    views.setTextColor(R.id.tv_deload_badge, RED)
                }
                severity == "advisory" || overMrvCount > 0 -> {
                    views.setTextViewText(R.id.tv_deload_badge, "PUSHING MRV")
                    views.setTextColor(R.id.tv_deload_badge, AMBER)
                }
                else -> {
                    views.setTextViewText(R.id.tv_deload_badge, "ACCUMULATING")
                    views.setTextColor(R.id.tv_deload_badge, GREEN)
                }
            }

            val shown = muscles.take(maxRows)
            views.setViewVisibility(R.id.tv_volume_empty, if (shown.isEmpty()) View.VISIBLE else View.GONE)

            for (i in ROW_IDS.indices) {
                if (i < shown.size) {
                    val m = shown[i]
                    val zoneColor = when {
                        m.sets > m.mrv -> RED
                        m.sets >= m.mav -> AMBER
                        m.sets >= m.mev -> GREEN
                        else -> BLUE
                    }
                    val setsText = if (m.sets % 1.0 == 0.0) {
                        m.sets.toInt().toString()
                    } else {
                        String.format(Locale.US, "%.1f", m.sets)
                    }
                    views.setViewVisibility(ROW_IDS[i], View.VISIBLE)
                    views.setTextViewText(NAME_IDS[i], m.label)
                    views.setTextColor(NAME_IDS[i], theme.onSurface)
                    views.setTextViewText(VAL_IDS[i], "$setsText/${m.mrv}")
                    views.setTextColor(VAL_IDS[i], zoneColor)
                    views.setImageViewBitmap(
                        BAR_IDS[i],
                        WidgetCanvasRenderer.renderMevMrvSingleBar(
                            sets = m.sets,
                            mev = m.mev,
                            mav = m.mav,
                            mrv = m.mrv,
                            zoneColor = zoneColor,
                            theme = theme,
                        ),
                    )
                } else {
                    views.setViewVisibility(ROW_IDS[i], View.GONE)
                }
            }

            val footer = if (muscles.isEmpty()) {
                "Log workouts to track MEV–MRV volume"
            } else {
                val parts = mutableListOf("$productiveCount in MEV–MRV")
                if (overMrvCount > 0) parts.add("$overMrvCount over MRV")
                val reason = vol?.optString("deloadReason", "") ?: ""
                if (reason.isNotBlank() && severity != "none") {
                    reason
                } else {
                    parts.joinToString(" · ")
                }
            }
            views.setTextViewText(R.id.tv_volume_footer, footer)

            views.setOnClickPendingIntent(
                R.id.widget_root,
                WidgetSnapshotStore.launchActionIntent(context, appWidgetId * 31 + 30, "open_trends"),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
