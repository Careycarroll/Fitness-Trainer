package com.careycarroll.fitnesstrainer.domain

import com.careycarroll.fitnesstrainer.engine.GeneratedProgram
import com.careycarroll.fitnesstrainer.engine.GeneratedSession
import kotlinx.serialization.Serializable

@Serializable
data class KnownMaxEntry(
    val exerciseId: String,
    val exerciseName: String,
    val e1rmLb: Double,
    val effectiveDate: String,
    val atReps: Int = 1
)

@Serializable
data class TrainingDefaultsState(
    val plateIncrement: Double = 5.0,
    val standardBarWeight: Double = 45.0,
    val ezBarWeight: Double = 25.0,
    val safetyBarWeight: Double = 65.0,
    val wodPrepSec: Int = 5,
    val dropSetPct: Int = 20,
    val avoidJoints: Set<String> = emptySet(),
    val voiceCuesEnabled: Boolean = true,
    val buzzerEnabled: Boolean = true,
    val overrideDndAudio: Boolean = false
)

@Serializable
data class PlannerDefaultsState(
    val styleId: String = "hypertrophy",
    val splitId: String? = null,
    val daysPerWeek: Int = 4,
    val availableDays: List<String> = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun"),
    val blockWeeks: Int = 4,
    val skillLevel: Int = 2,
    val liftVariance: Int = 50
)

data class ScheduledSessionSpec(
    val weekNumber: Int,
    val isoDate: String,
    val session: GeneratedSession,
    val title: String
)

object ProgramScheduler {
    fun dayOffsetsForSessionsPerWeek(count: Int): List<Int> = when (count) {
        1 -> listOf(0)
        2 -> listOf(0, 3)
        3 -> listOf(0, 2, 4)
        4 -> listOf(0, 1, 3, 4)
        5 -> listOf(0, 1, 2, 4, 5)
        6 -> listOf(0, 1, 2, 3, 4, 5)
        else -> (0 until count).toList()
    }

    fun computeSchedule(
        program: GeneratedProgram,
        startIsoDate: String,
        availableDays: List<String> = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun")
    ): List<ScheduledSessionSpec> {
        val allowedTokens = availableDays.map { it.lowercase() }.toSet()
            .ifEmpty { setOf("mon", "tue", "wed", "thu", "fri", "sat", "sun") }

        var overflowCursor = startIsoDate
        return program.weeks.flatMapIndexed { weekIdx, week ->
            val n = week.sessions.size
            if (n == 0) return@flatMapIndexed emptyList()

            val weekStart = DateHelper.addDays(startIsoDate, weekIdx * 7)
            if (allowedTokens.size >= 7) {
                val offsets = dayOffsetsForSessionsPerWeek(n)
                return@flatMapIndexed week.sessions.mapIndexed { idx, sess ->
                    val offset = offsets.getOrElse(idx) { idx }
                    ScheduledSessionSpec(
                        weekNumber = week.week,
                        isoDate = DateHelper.addDays(weekStart, offset),
                        session = sess,
                        title = "W${week.week} · ${sess.dayLabel}"
                    )
                }
            }

            val candidates = (0..6)
                .map { DateHelper.addDays(weekStart, it) }
                .filter { DateHelper.dayOfWeekShort(it) in allowedTokens }

            if (candidates.size >= n && overflowCursor <= weekStart) {
                val pickedDates = if (n == 1) {
                    listOf(candidates.first())
                } else {
                    (0 until n).map { i ->
                        candidates[(i * (candidates.size - 1)) / (n - 1)]
                    }
                }
                overflowCursor = DateHelper.addDays(pickedDates.last(), 1)
                week.sessions.mapIndexed { idx, sess ->
                    ScheduledSessionSpec(
                        weekNumber = week.week,
                        isoDate = pickedDates[idx],
                        session = sess,
                        title = "W${week.week} · ${sess.dayLabel}"
                    )
                }
            } else {
                if (overflowCursor < weekStart) overflowCursor = weekStart
                week.sessions.map { sess ->
                    while (DateHelper.dayOfWeekShort(overflowCursor) !in allowedTokens) {
                        overflowCursor = DateHelper.addDays(overflowCursor, 1)
                    }
                    val assigned = overflowCursor
                    overflowCursor = DateHelper.addDays(overflowCursor, 1)
                    ScheduledSessionSpec(
                        weekNumber = week.week,
                        isoDate = assigned,
                        session = sess,
                        title = "W${week.week} · ${sess.dayLabel}"
                    )
                }
            }
        }
    }
}
