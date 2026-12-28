package com.careycarroll.fitnesstrainer.domain

import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

object WorkoutLogic {
    val COND_BLOCK_TYPES = setOf("emom", "amrap", "for_time", "circuit", "tabata")

    fun isGroupedBlockType(type: String): Boolean = type == "superset" || type in COND_BLOCK_TYPES

    fun blockLabel(type: String): String = when (type) {
        "straight" -> "Straight Set"
        "superset" -> "Superset"
        "circuit" -> "Circuit"
        "emom" -> "EMOM"
        "amrap" -> "AMRAP"
        "for_time" -> "For Time"
        "tabata" -> "Tabata"
        else -> type.replaceFirstChar { it.uppercase() }
    }

    fun kgToDisplay(kg: Double?, unit: String): Double {
        if (kg == null || kg <= 0.0) return 0.0
        val raw = if (unit == "kg") kg else kg / 0.45359237
        return (raw * 10.0).roundToInt() / 10.0
    }

    fun displayToKg(display: Double?, unit: String): Double? {
        if (display == null || display < 0.0) return null
        return if (unit == "kg") display else display * 0.45359237
    }

    fun formatNum(value: Double?): String {
        if (value == null) return ""
        val rounded = (value * 10.0).roundToInt() / 10.0
        return if (rounded % 1.0 == 0.0) rounded.toInt().toString() else rounded.toString()
    }

    fun estimate1RmKg(weightKg: Double, reps: Int): Double {
        if (weightKg <= 0.0 || reps <= 0) return 0.0
        return if (reps == 1) weightKg else weightKg * (1.0 + reps / 30.0)
    }

    data class PlateCount(val plate: Double, val count: Int)
    data class PlateLoadResult(
        val achievable: Boolean,
        val perSide: List<PlateCount>,
        val formatted: String,
        val reason: String = ""
    )

    fun computePlateLoad(
        targetWeight: Double,
        barWeight: Double,
        plates: List<Double>
    ): PlateLoadResult {
        if (targetWeight < barWeight) {
            return PlateLoadResult(false, emptyList(), "", "Below bar weight (${formatNum(barWeight)})")
        }
        var perSideRem = (targetWeight - barWeight) / 2.0
        if (perSideRem < 0.01) {
            return PlateLoadResult(true, emptyList(), "Bar only")
        }
        val sorted = plates.filter { it > 0 }.sortedDescending()
        val picked = mutableListOf<PlateCount>()
        for (p in sorted) {
            val cnt = floor((perSideRem + 1e-6) / p).toInt()
            if (cnt > 0) {
                picked.add(PlateCount(p, cnt))
                perSideRem -= cnt * p
            }
        }
        if (perSideRem > 0.25) {
            return PlateLoadResult(false, picked, "", "Cannot make exact load with available plates")
        }
        val fmt = picked.joinToString(" + ") { "${formatNum(it.plate)}×${it.count}" }
        return PlateLoadResult(true, picked, fmt)
    }

    fun barWeightForEquipment(equipment: List<String>, unit: String): Double? {
        val eq = equipment.map { it.lowercase() }.toSet()
        return when {
            "barbell" in eq || "trap_bar" in eq -> if (unit == "kg") 20.0 else 45.0
            "ez_bar" in eq -> if (unit == "kg") 10.0 else 25.0
            "leg_press" in eq || "hack_squat" in eq || "belt_squat" in eq || "t_bar_row" in eq -> 0.0
            else -> null
        }
    }

    fun formatInlinePlates(
        targetWeight: Double,
        unit: String,
        equipment: List<String>? = null
    ): String? {
        val bar = if (equipment != null) {
            barWeightForEquipment(equipment, unit) ?: return null
        } else {
            if (unit == "kg") 20.0 else 45.0
        }
        if (targetWeight < bar) return null
        val plates = if (unit == "kg") {
            listOf(25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25)
        } else {
            listOf(45.0, 35.0, 25.0, 10.0, 5.0, 2.5)
        }
        val res = computePlateLoad(targetWeight, bar, plates)
        if (!res.achievable) return null
        if (bar == 0.0) {
            if (res.perSide.isEmpty()) return null
            val sideText = res.perSide.joinToString(" + ") { p ->
                if (p.count == 1) formatNum(p.plate)
                else List(p.count) { formatNum(p.plate) }.joinToString(" + ")
            }
            return "$sideText per side"
        }
        if (res.perSide.isEmpty()) return "Bar only (${formatNum(bar)} $unit)"
        val sideText = res.perSide.joinToString(" + ") { p ->
            if (p.count == 1) formatNum(p.plate)
            else List(p.count) { formatNum(p.plate) }.joinToString(" + ")
        }
        return "$sideText per side on a ${formatNum(bar)} $unit bar"
    }

    fun rankSubstitutes(
        target: EngineExerciseDef,
        catalog: Collection<EngineExerciseDef>,
        availableEquipment: Set<String> = emptySet(),
        avoidJoints: Set<String> = emptySet(),
        limit: Int = 8
    ): List<EngineExerciseDef> {
        val targetMuscles = target.primaryMuscles.toSet()
        val safe = catalog.filter { cand ->
            cand.id != target.id &&
                cand.selectable &&
                cand.jointLoad.none { it in avoidJoints }
        }
        val equipFiltered = if (availableEquipment.isNotEmpty()) {
            safe.filter { cand -> cand.equipment.all { it == "bodyweight" || it in availableEquipment } }
                .ifEmpty { safe }
        } else safe

        return equipFiltered
            .mapNotNull { cand ->
                val sameFamilyAndPattern = target.exerciseFamily != null &&
                    cand.exerciseFamily == target.exerciseFamily &&
                    cand.pattern == target.pattern
                val samePattern = cand.pattern == target.pattern
                val overlap = cand.primaryMuscles.count { it in targetMuscles }
                val score = when {
                    sameFamilyAndPattern -> 100 + overlap
                    samePattern && overlap > 0 -> 50 + overlap
                    overlap > 0 -> 10 + overlap
                    else -> return@mapNotNull null
                }
                cand to score
            }
            .sortedWith(compareByDescending<Pair<EngineExerciseDef, Int>> { it.second }.thenBy { it.first.name })
            .take(limit)
            .map { it.first }
    }

    fun balanceGroupSetCounts(countsByExercise: Map<String, Int>): Map<String, Int> {
        if (countsByExercise.size < 2) return emptyMap()
        val maxCount = countsByExercise.values.maxOrNull() ?: return emptyMap()
        return countsByExercise.mapValues { (_, cnt) -> max(0, maxCount - cnt) }
            .filterValues { it > 0 }
    }

    data class ConditioningState(
        val mode: String,
        val completed: Boolean,
        val displayClock: String,
        val totalClock: String,
        val currentRound: Int?,
        val totalRounds: Int?,
        val currentMovement: String,
        val nextMovement: String,
        val phase: String = "work",
        val phaseRemaining: Int? = null
    )

    fun formatClock(totalSeconds: Int): String {
        val sec = max(0, totalSeconds)
        val m = sec / 60
        val s = sec % 60
        return "${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}"
    }

    fun computeConditioningState(
        mode: String,
        elapsedSec: Int,
        roundsTarget: Int?,
        timeCapSec: Int?,
        movements: List<String>,
        roundLabels: List<String>,
        intervalWorkSec: Int? = null,
        intervalRestSec: Int = 0
    ): ConditioningState {
        val mvs = movements.ifEmpty { listOf("Work") }
        val elapsed = max(0, elapsedSec)

        if (mode == "emom") {
            val intervalSec = 60
            val totalRounds = max(1, roundsTarget ?: roundLabels.size.takeIf { it > 0 } ?: 10)
            val totalSec = totalRounds * intervalSec
            val clamped = min(elapsed, totalSec)
            val completed = elapsed >= totalSec
            val roundIdx = min(totalRounds - 1, clamped / intervalSec)
            val roundRem = if (completed) 0 else intervalSec - (clamped % intervalSec)
            val totalRem = max(0, totalSec - clamped)
            val curMv = if (roundLabels.isNotEmpty()) {
                roundLabels[roundIdx % roundLabels.size]
            } else {
                mvs[roundIdx % mvs.size]
            }
            val nextMv = when {
                completed -> "Finished"
                roundLabels.isNotEmpty() -> if (roundIdx + 1 < totalRounds) roundLabels[(roundIdx + 1) % roundLabels.size] else "Final Round"
                else -> if (roundIdx + 1 < totalRounds) mvs[(roundIdx + 1) % mvs.size] else "Final Round"
            }
            return ConditioningState(
                mode = mode,
                completed = completed,
                displayClock = formatClock(roundRem),
                totalClock = formatClock(totalRem),
                currentRound = roundIdx + 1,
                totalRounds = totalRounds,
                currentMovement = curMv,
                nextMovement = nextMv,
                phase = if (completed) "done" else "work",
                phaseRemaining = roundRem
            )
        }

        if (mode == "amrap") {
            val cap = max(60, timeCapSec ?: 600)
            val remaining = max(0, cap - elapsed)
            val completed = elapsed >= cap
            return ConditioningState(
                mode = mode,
                completed = completed,
                displayClock = formatClock(remaining),
                totalClock = formatClock(cap),
                currentRound = null,
                totalRounds = null,
                currentMovement = mvs.joinToString(" → "),
                nextMovement = if (completed) "Time Cap Reached" else "Repeat until cap",
                phase = if (completed) "done" else "work",
                phaseRemaining = remaining
            )
        }

        if (mode == "tabata") {
            val cycleSec = 30
            val totalRounds = max(1, roundsTarget ?: 8)
            val totalSec = totalRounds * cycleSec
            val clamped = min(elapsed, totalSec)
            val completed = elapsed >= totalSec
            val roundIdx = min(totalRounds - 1, clamped / cycleSec)
            val inCycle = clamped % cycleSec
            val isWork = !completed && inCycle < 20
            val rem = if (completed) 0 else if (isWork) 20 - inCycle else 30 - inCycle
            return ConditioningState(
                mode = mode,
                completed = completed,
                displayClock = formatClock(rem),
                totalClock = formatClock(max(0, totalSec - clamped)),
                currentRound = roundIdx + 1,
                totalRounds = totalRounds,
                currentMovement = mvs[roundIdx % mvs.size],
                nextMovement = if (completed) "Finished" else if (isWork) "Rest (10s)" else mvs[(roundIdx + 1) % mvs.size],
                phase = if (completed) "done" else if (isWork) "work" else "rest",
                phaseRemaining = rem
            )
        }

        if (mode == "circuit" && intervalWorkSec != null && intervalWorkSec > 0) {
            val workSec = intervalWorkSec
            val restSec = max(0, intervalRestSec)
            val stepSec = workSec + restSec
            val stations = mvs.size
            val totalRounds = max(1, roundsTarget ?: 3)
            val totalSteps = stations * totalRounds
            val totalSec = totalSteps * stepSec
            val clamped = min(elapsed, totalSec)
            val completed = elapsed >= totalSec
            val stepIdx = min(totalSteps - 1, clamped / stepSec)
            val inStep = clamped % stepSec
            val isWork = !completed && inStep < workSec
            val rem = if (completed) 0 else if (isWork) workSec - inStep else stepSec - inStep
            val curRound = (stepIdx / stations) + 1
            val curStation = stepIdx % stations
            val nextStation = (stepIdx + 1) % stations
            return ConditioningState(
                mode = mode,
                completed = completed,
                displayClock = formatClock(rem),
                totalClock = formatClock(max(0, totalSec - clamped)),
                currentRound = curRound,
                totalRounds = totalRounds,
                currentMovement = if (isWork) mvs[curStation] else "Rest · Next: ${mvs[nextStation]}",
                nextMovement = when {
                    completed -> "Finished"
                    isWork && restSec > 0 -> "Rest (${restSec}s) → ${mvs[nextStation]}"
                    stepIdx + 1 < totalSteps -> mvs[nextStation]
                    else -> "Final Station"
                },
                phase = if (completed) "done" else if (isWork) "work" else "rest",
                phaseRemaining = rem
            )
        }

        val cap = timeCapSec ?: 0
        return ConditioningState(
            mode = mode,
            completed = cap > 0 && elapsed >= cap,
            displayClock = formatClock(elapsed),
            totalClock = if (cap > 0) formatClock(cap) else "Stopwatch",
            currentRound = null,
            totalRounds = null,
            currentMovement = mvs.joinToString(" · "),
            nextMovement = if (cap > 0) "Cap ${formatClock(cap)}" else "Log time when done",
            phase = if (cap > 0 && elapsed >= cap) "done" else "work",
            phaseRemaining = if (cap > 0) max(0, cap - elapsed) else null
        )
    }

    fun youtubeFormSearchUrl(exerciseName: String): String {
        val raw = "$exerciseName exercise form".trim()
        val encoded = buildString {
            for (ch in raw) {
                when {
                    ch in 'A'..'Z' || ch in 'a'..'z' || ch in '0'..'9' || ch == '-' || ch == '_' || ch == '.' -> append(ch)
                    ch == ' ' -> append('+')
                    else -> {
                        val code = ch.code
                        if (code in 0..255) {
                            append('%')
                            append(code.toString(16).uppercase().padStart(2, '0'))
                        }
                    }
                }
            }
        }
        return "https://www.youtube.com/results?search_query=$encoded"
    }

    fun setTypeBadge(setType: String, dropIndex: Int?, workingIndex: Int): String = when (setType) {
        "myorep" -> "M${dropIndex ?: ""}"
        "drop" -> "D${dropIndex ?: ""}"
        "rest_pause" -> "RP${dropIndex ?: ""}"
        "cluster" -> "C${dropIndex ?: ""}"
        "warmup" -> "W"
        "backoff" -> "B"
        "failure" -> "F"
        "amrap" -> "${workingIndex}+"
        else -> "S$workingIndex"
    }

    fun effectiveSetWeight(setType: String, rir: Double?, hasParent: Boolean = false): Double = when {
        setType == "warmup" -> 0.0
        hasParent && setType in setOf("drop", "myorep", "rest_pause", "cluster") -> 0.5
        setType == "backoff" -> 0.5
        rir != null && rir >= 4.0 -> 0.5
        else -> 1.0
    }
}
