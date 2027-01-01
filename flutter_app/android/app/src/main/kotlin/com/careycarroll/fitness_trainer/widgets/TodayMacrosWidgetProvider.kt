package com.careycarroll.fitness_trainer.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Color
import android.os.Bundle
import android.widget.RemoteViews
import com.careycarroll.fitness_trainer.R
import java.text.NumberFormat
import java.util.Locale

class TodayMacrosWidgetProvider : AppWidgetProvider() {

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

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_today_macros)
            val root = WidgetSnapshotStore.loadSnapshot(context)
            val theme = WidgetSnapshotStore.parseTheme(root)
            val today = WidgetSnapshotStore.todayIso()
            val nf = NumberFormat.getIntegerInstance(Locale.US)

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 180)
            val isNarrow = minWidthDp < 185

            views.setInt(R.id.widget_bg, "setColorFilter", theme.surface)
            views.setTextColor(R.id.tv_cal_header, theme.onSurface)
            views.setTextColor(R.id.tv_lbl_protein, theme.onSurface)
            views.setTextColor(R.id.tv_lbl_carbs, theme.onSurface)
            views.setTextColor(R.id.tv_lbl_fat, theme.onSurface)
            views.setInt(R.id.btn_weigh_in_bg, "setColorFilter", theme.surfaceVariant)
            views.setTextColor(R.id.tv_weigh_in_chip, theme.onSurface)
            views.setInt(R.id.btn_log_meal_bg, "setColorFilter", theme.accent)
            views.setTextColor(R.id.tv_log_meal, theme.onAccent)

            val macros = root?.optJSONObject("todayMacros")
            val isSameDay = macros?.optString("isoDate", "") == today
            val targetCal = macros?.optInt("targetCalories", 2400) ?: 2400
            val targetP = macros?.optInt("targetProteinG", 180) ?: 180
            val targetC = macros?.optInt("targetCarbsG", 250) ?: 250
            val targetF = macros?.optInt("targetFatG", 70) ?: 70

            val cal = if (isSameDay) (macros?.optInt("calories", 0) ?: 0) else 0
            val p = if (isSameDay) (macros?.optInt("proteinG", 0) ?: 0) else 0
            val c = if (isSameDay) (macros?.optInt("carbsG", 0) ?: 0) else 0
            val f = if (isSameDay) (macros?.optInt("fatG", 0) ?: 0) else 0

            views.setTextViewText(
                R.id.tv_cal_header,
                if (isNarrow) "${nf.format(cal)}/${nf.format(targetCal)}"
                else "${nf.format(cal)} / ${nf.format(targetCal)} kcal",
            )
            val diff = targetCal - cal
            if (diff >= 0) {
                views.setTextViewText(R.id.tv_cal_remaining, "${nf.format(diff)} left")
                views.setTextColor(R.id.tv_cal_remaining, theme.onSurfaceVariant)
            } else {
                views.setTextViewText(R.id.tv_cal_remaining, "+${nf.format(-diff)}")
                views.setTextColor(R.id.tv_cal_remaining, RED)
            }

            // Native macro labels + thin pure-bar bitmaps (zero text scaling)
            bindMacroRow(views, R.id.tv_val_protein, R.id.iv_bar_protein, p, targetP, GREEN, theme)
            bindMacroRow(views, R.id.tv_val_carbs, R.id.iv_bar_carbs, c, targetC, BLUE, theme)
            bindMacroRow(views, R.id.tv_val_fat, R.id.iv_bar_fat, f, targetF, AMBER, theme)

            // Action chips
            views.setTextViewText(R.id.tv_log_meal, if (isNarrow) "+ Meal" else "+ Log Meal")

            val bw = root?.optJSONObject("bodyweight")
            val bwUnit = bw?.optString("unit", "lb") ?: "lb"
            val bwDate = bw?.optString("latestDateIso", "") ?: ""
            val hasWeight = bw != null && !bw.isNull("latestWeight")
            if (hasWeight && bwDate == today) {
                val w = bw!!.optDouble("latestWeight", 0.0)
                views.setTextViewText(R.id.tv_weigh_in_chip, String.format(Locale.US, "%.1f %s ✓", w, bwUnit))
                views.setTextColor(R.id.tv_weigh_in_chip, GREEN)
            } else {
                views.setTextViewText(R.id.tv_weigh_in_chip, if (isNarrow) "Weight" else "Log Weight")
                views.setTextColor(R.id.tv_weigh_in_chip, theme.onSurface)
            }

            views.setOnClickPendingIntent(
                R.id.widget_root,
                WidgetSnapshotStore.launchActionIntent(
                    context,
                    appWidgetId * 31 + 20,
                    "open_meals",
                    isoDate = today,
                ),
            )
            views.setOnClickPendingIntent(
                R.id.btn_log_meal,
                WidgetSnapshotStore.launchActionIntent(
                    context,
                    appWidgetId * 31 + 21,
                    "log_meal",
                    isoDate = today,
                ),
            )
            views.setOnClickPendingIntent(
                R.id.btn_weigh_in,
                WidgetSnapshotStore.launchActionIntent(
                    context,
                    appWidgetId * 31 + 22,
                    "log_weight",
                    isoDate = today,
                ),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun bindMacroRow(
            views: RemoteViews,
            valViewId: Int,
            barViewId: Int,
            value: Int,
            target: Int,
            color: Int,
            theme: WidgetTheme,
        ) {
            val over = target > 0 && value > target
            views.setTextViewText(valViewId, "${value}/${target}g")
            views.setTextColor(valViewId, if (over) RED else theme.onSurfaceVariant)
            val ratio = if (target > 0) value.toFloat() / target.toFloat() else 0f
            views.setImageViewBitmap(
                barViewId,
                WidgetCanvasRenderer.renderSingleBar(
                    ratio = ratio,
                    fillColor = if (over) RED else color,
                    theme = theme,
                ),
            )
        }
    }
}
