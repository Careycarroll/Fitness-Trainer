package com.careycarroll.fitness_trainer.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import com.careycarroll.fitness_trainer.MainActivity
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

data class WidgetTheme(
    val bg: Int = Color.parseColor("#FF12161C"),
    val surface: Int = Color.parseColor("#FF1E2632"),
    val surfaceVariant: Int = Color.parseColor("#FF273140"),
    val outline: Int = Color.parseColor("#FF364354"),
    val onSurface: Int = Color.parseColor("#FFE6EDF3"),
    val onSurfaceVariant: Int = Color.parseColor("#FF9AA7B4"),
    val accent: Int = Color.parseColor("#FF4C9AFF"),
    val onAccent: Int = Color.parseColor("#FF12161C"),
    val isDark: Boolean = true,
)

data class WorkoutEntry(
    val id: String,
    val isoDate: String,
    val title: String,
    val status: String,
    val completedSets: Int,
    val totalSets: Int,
    val exerciseCount: Int = 0,
    val exerciseNames: List<String> = emptyList(),
)

data class MuscleBarEntry(
    val muscle: String,
    val label: String,
    val sets: Double,
    val mev: Int,
    val mav: Int,
    val mrv: Int,
) {
    val mrvRatio: Double get() = if (mrv > 0) sets / mrv.toDouble() else 0.0
}

object WidgetSnapshotStore {
    const val PREFS_NAME = "ft_home_widget_v1"
    const val KEY_SNAPSHOT_JSON = "snapshot_json"

    const val EXTRA_WIDGET_ACTION = "ft_widget_action"
    const val EXTRA_SESSION_ID = "ft_widget_session_id"
    const val EXTRA_ISO_DATE = "ft_widget_iso_date"

    fun saveSnapshot(context: Context, json: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT_JSON, json)
            .apply()
    }

    fun loadSnapshot(context: Context): JSONObject? {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT_JSON, null)
            ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    fun todayIso(): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        return fmt.format(Calendar.getInstance().time)
    }

    fun currentMondayIso(): String {
        val cal = Calendar.getInstance()
        cal.firstDayOfWeek = Calendar.MONDAY
        val dayOfWeek = cal.get(Calendar.DAY_OF_WEEK)
        val daysFromMonday = if (dayOfWeek == Calendar.SUNDAY) 6 else dayOfWeek - Calendar.MONDAY
        cal.add(Calendar.DAY_OF_MONTH, -daysFromMonday)
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        return fmt.format(cal.time)
    }

    fun cutoffIsoDaysAgo(daysAgo: Int): String {
        val cal = Calendar.getInstance()
        cal.add(Calendar.DAY_OF_MONTH, -daysAgo)
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        return fmt.format(cal.time)
    }

    fun parseColorSafe(hex: String?, fallback: Int): Int {
        if (hex.isNullOrBlank()) return fallback
        return try {
            Color.parseColor(hex)
        } catch (_: Exception) {
            fallback
        }
    }

    fun parseTheme(root: JSONObject?): WidgetTheme {
        val t = root?.optJSONObject("theme") ?: return WidgetTheme()
        val def = WidgetTheme()
        return WidgetTheme(
            bg = parseColorSafe(t.optString("bg"), def.bg),
            surface = parseColorSafe(t.optString("surface"), def.surface),
            surfaceVariant = parseColorSafe(t.optString("surfaceVariant"), def.surfaceVariant),
            outline = parseColorSafe(t.optString("outline"), def.outline),
            onSurface = parseColorSafe(t.optString("onSurface"), def.onSurface),
            onSurfaceVariant = parseColorSafe(t.optString("onSurfaceVariant"), def.onSurfaceVariant),
            accent = parseColorSafe(t.optString("accent"), def.accent),
            onAccent = parseColorSafe(t.optString("onAccent"), def.onAccent),
            isDark = t.optBoolean("isDark", true),
        )
    }

    fun parseWorkoutEntry(obj: JSONObject?): WorkoutEntry? {
        if (obj == null) return null
        val id = obj.optString("id", "")
        if (id.isEmpty()) return null
        val exArr = obj.optJSONArray("exerciseNames")
        val exNames = mutableListOf<String>()
        if (exArr != null) {
            for (i in 0 until exArr.length()) {
                val n = exArr.optString(i, "")
                if (n.isNotBlank()) exNames.add(n)
            }
        }
        return WorkoutEntry(
            id = id,
            isoDate = obj.optString("isoDate", ""),
            title = obj.optString("title", "Workout"),
            status = obj.optString("status", "planned"),
            completedSets = obj.optInt("completedSets", 0),
            totalSets = obj.optInt("totalSets", 0),
            exerciseCount = obj.optInt("exerciseCount", exNames.size),
            exerciseNames = exNames,
        )
    }

    fun parseWeekSessions(root: JSONObject?): List<WorkoutEntry> {
        val arr = root?.optJSONArray("weekSessions") ?: return emptyList()
        val out = mutableListOf<WorkoutEntry>()
        for (i in 0 until arr.length()) {
            parseWorkoutEntry(arr.optJSONObject(i))?.let { out.add(it) }
        }
        return out
    }

    /**
     * Resolves rolling 7-day muscle sets natively using dailyMuscleSets so aged-out
     * sessions drop off at midnight without waking Flutter.
     */
    fun resolveRollingMuscleBars(root: JSONObject?): List<MuscleBarEntry> {
        val vol = root?.optJSONObject("volumeSummary") ?: return emptyList()
        val today = todayIso()
        val generated = root.optString("generatedForIsoDate", "")
        val daily = vol.optJSONObject("dailyMuscleSets")
        val landmarks = vol.optJSONObject("landmarks")

        if (daily != null && landmarks != null && generated.isNotEmpty() && generated != today) {
            val cutoff = cutoffIsoDaysAgo(6)
            val totals = mutableMapOf<String, Double>()
            val dateKeys = daily.keys()
            while (dateKeys.hasNext()) {
                val d = dateKeys.next()
                if (d < cutoff || d > today) continue
                val bucket = daily.optJSONObject(d) ?: continue
                val mKeys = bucket.keys()
                while (mKeys.hasNext()) {
                    val m = mKeys.next()
                    totals[m] = (totals[m] ?: 0.0) + bucket.optDouble(m, 0.0)
                }
            }
            return totals.entries
                .filter { it.value > 0.0 }
                .map { (m, sets) ->
                    val lm = landmarks.optJSONObject(m)
                    MuscleBarEntry(
                        muscle = m,
                        label = lm?.optString("label", m) ?: m,
                        sets = sets,
                        mev = lm?.optInt("mev", 6) ?: 6,
                        mav = lm?.optInt("mav", 12) ?: 12,
                        mrv = lm?.optInt("mrv", 20) ?: 20,
                    )
                }
                .sortedWith(compareByDescending<MuscleBarEntry> { it.mrvRatio }.thenByDescending { it.sets })
        }

        val arr: JSONArray = vol.optJSONArray("muscles") ?: return emptyList()
        val out = mutableListOf<MuscleBarEntry>()
        for (i in 0 until arr.length()) {
            val item = arr.optJSONObject(i) ?: continue
            out.add(
                MuscleBarEntry(
                    muscle = item.optString("muscle", ""),
                    label = item.optString("label", ""),
                    sets = item.optDouble("sets", 0.0),
                    mev = item.optInt("mev", 6),
                    mav = item.optInt("mav", 12),
                    mrv = item.optInt("mrv", 20),
                )
            )
        }
        return out
    }

    fun launchActionIntent(
        context: Context,
        requestCode: Int,
        action: String,
        sessionId: String? = null,
        isoDate: String? = null,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_WIDGET_ACTION, action)
            if (!sessionId.isNullOrBlank()) {
                putExtra(EXTRA_SESSION_ID, sessionId)
            }
            if (!isoDate.isNullOrBlank()) {
                putExtra(EXTRA_ISO_DATE, isoDate)
            }
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(context, requestCode, intent, piFlags)
    }

    fun updateAllWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val providers = listOf(
            TodayWorkoutWidgetProvider::class.java,
            WeeklyProgressWidgetProvider::class.java,
            TodayMacrosWidgetProvider::class.java,
            VolumeLandmarksWidgetProvider::class.java,
            BodyweightWidgetProvider::class.java,
        )
        for (cls in providers) {
            val ids = mgr.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isEmpty()) continue
            val intent = Intent(context, cls).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            context.sendBroadcast(intent)
        }
    }
}
