package com.careycarroll.fitnesstrainer.engine

import android.content.Context
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class SeededRng(seed: Long) {
    private var state: Long = seed and 0xFFFFFFFFL

    fun next(): Double {
        state = (state + 0x6D2B79F5L) and 0xFFFFFFFFL
        var t = state
        t = ((t xor (t ushr 15)) * (t or 1L)) and 0xFFFFFFFFL
        t = (t xor ((t + (((t xor (t ushr 7)) * (t or 61L)) and 0xFFFFFFFFL)) and 0xFFFFFFFFL)) and 0xFFFFFFFFL
        val out = (t xor (t ushr 14)) and 0xFFFFFFFFL
        return out.toDouble() / 4294967296.0
    }

    fun <T> pick(items: List<T>): T? {
        if (items.isEmpty()) return null
        val idx = (next() * items.size).toInt().coerceIn(0, items.lastIndex)
        return items[idx]
    }
}

@Serializable
data class RangeInt(val min: Int, val max: Int)

@Serializable
data class RangeDouble(val min: Double, val max: Double)

@Serializable
data class RestSpec(val main: Int = 120, val accessory: Int = 90)

@Serializable
data class WorkRestSpec(
    val workSeconds: Int = 40,
    val restSeconds: Int = 20,
    val rounds: Int = 4
)

@Serializable
data class StyleDef(
    val id: String,
    val name: String,
    val domain: String = "load",
    val tier: Int = 1,
    val repRange: RangeInt? = null,
    val intensityBand: RangeDouble? = null,
    val setsPerMainLift: RangeInt? = null,
    val accessoryRatio: Double = 0.35,
    val restSeconds: RestSpec? = null,
    val workRest: WorkRestSpec? = null,
    val patternEmphasis: Map<String, Double> = emptyMap(),
    val preferredSplits: List<String> = emptyList(),
    val fatigueBudget: Int = 18
)

@Serializable
data class StylesFile(val styles: List<StyleDef> = emptyList())

@Serializable
data class SplitDayDef(
    val label: String,
    val patterns: List<String> = emptyList()
)

@Serializable
data class SplitDef(
    val id: String,
    val name: String,
    val daysPerWeek: Int,
    val sessionsPerWeek: Int? = null,
    val days: List<SplitDayDef> = emptyList()
)

@Serializable
data class SplitsFile(val splits: List<SplitDef> = emptyList())

@Serializable
data class EquipmentProfileDef(
    val id: String,
    val name: String,
    val available: List<String> = emptyList()
)

@Serializable
data class EquipmentFile(val profiles: List<EquipmentProfileDef> = emptyList())

@Serializable
data class BenchmarkMovementDef(
    val exerciseId: String,
    val reps: Int? = null,
    val workSeconds: Int? = null,
    val restSeconds: Int = 0,
    val loadNote: String? = null
)

@Serializable
data class BenchmarkDef(
    val id: String,
    val name: String,
    val category: String = "Benchmark",
    val format: String = "intervals",
    val blockType: String = "circuit",
    val timeCapSeconds: Int? = null,
    val rounds: Int? = null,
    val description: String = "",
    val movements: List<BenchmarkMovementDef> = emptyList()
)

@Serializable
data class BenchmarksFile(val benchmarks: List<BenchmarkDef> = emptyList())

@Serializable
data class EngineExerciseDef(
    val id: String,
    val name: String,
    val pattern: String = "isolation",
    val equipment: List<String> = emptyList(),
    val primaryMuscles: List<String> = emptyList(),
    val fatigueCost: Int = 2,
    val skill: Int = 2,
    val defaultRIR: Int = 2,
    val restSeconds: Int = 90,
    val isCompound: Boolean = false,
    val selectable: Boolean = true,
    val trackingType: String = "weight_reps",
    val scoring: String = "load",
    val jointLoad: List<String> = emptyList()
)

@Serializable
data class ExercisesSeedFile(val exercises: List<EngineExerciseDef> = emptyList())

data class EngineDefs(
    val exercises: List<EngineExerciseDef>,
    val styles: List<StyleDef>,
    val splits: List<SplitDef>,
    val equipmentProfiles: List<EquipmentProfileDef>,
    val benchmarks: List<BenchmarkDef>
) {
    companion object {
        private val json = Json { ignoreUnknownKeys = true }

        fun loadFromAssets(context: Context): EngineDefs {
            fun readAsset(path: String): String =
                context.assets.open(path).bufferedReader().use { it.readText() }
            return EngineDefs(
                exercises = json.decodeFromString<ExercisesSeedFile>(readAsset("data/exercises.seed.json")).exercises,
                styles = json.decodeFromString<StylesFile>(readAsset("data/styles.json")).styles,
                splits = json.decodeFromString<SplitsFile>(readAsset("data/splits.json")).splits,
                equipmentProfiles = json.decodeFromString<EquipmentFile>(readAsset("data/equipment.json")).profiles,
                benchmarks = json.decodeFromString<BenchmarksFile>(readAsset("data/benchmarks.json")).benchmarks
            )
        }
    }
}

@Serializable
data class PlanRequest(
    val styleId: String = "hypertrophy",
    val equipmentProfileId: String = "commercial-gym",
    val splitId: String? = null,
    val daysPerWeek: Int = 4,
    val blockWeeks: Int = 4,
    val skillLevel: Int = 2,
    val avoidJoints: Set<String> = emptySet(),
    val availableDays: List<String> = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun"),
    val seed: Long = 1337L
)

@Serializable
data class GeneratedSetSpec(
    val exerciseId: String,
    val exerciseName: String,
    val trackingType: String,
    val setCount: Int,
    val reps: Int? = null,
    val durationSec: Int? = null,
    val restSec: Int = 90,
    val rir: Int = 2,
    val intensityPct: Int? = null
)

@Serializable
data class GeneratedBlock(
    val blockType: String = "straight",
    val title: String? = null,
    val timeCapSec: Int? = null,
    val roundsTarget: Int? = null,
    val items: List<GeneratedSetSpec>
)

@Serializable
data class GeneratedSession(
    val dayLabel: String,
    val blocks: List<GeneratedBlock>
)

@Serializable
data class GeneratedWeek(
    val week: Int,
    val isDeload: Boolean,
    val sessions: List<GeneratedSession>
)

@Serializable
data class GeneratedProgram(
    val styleId: String,
    val styleName: String,
    val splitId: String,
    val splitName: String,
    val weeks: List<GeneratedWeek>
)

object PlannerEngine {
    fun chooseSplit(splits: List<SplitDef>, daysPerWeek: Int, style: StyleDef): SplitDef {
        val pool = when (style.domain) {
            "time" -> splits.filter { it.id.startsWith("conditioning") }
            "mobility" -> splits.filter { it.id.startsWith("mobility") }
            else -> splits.filter { !it.id.startsWith("conditioning") && !it.id.startsWith("mobility") }
        }.ifEmpty { splits }

        val preferred = style.preferredSplits.mapNotNull { id -> pool.find { it.id == id } }
        preferred.find { it.daysPerWeek == daysPerWeek }?.let { return it }
        pool.find { it.daysPerWeek == daysPerWeek }?.let { return it }
        val list = preferred.ifEmpty { pool }
        return list.minByOrNull { kotlin.math.abs(it.daysPerWeek - daysPerWeek) } ?: splits.first()
    }

    fun generate(request: PlanRequest, defs: EngineDefs): GeneratedProgram {
        val style = defs.styles.find { it.id == request.styleId } ?: defs.styles.first()
        val profile = defs.equipmentProfiles.find { it.id == request.equipmentProfileId } ?: defs.equipmentProfiles.first()
        val availableEquip = profile.available.toSet()

        val split = request.splitId?.let { id -> defs.splits.find { it.id == id } }
            ?: chooseSplit(defs.splits, request.daysPerWeek, style)

        val domainCatalog = defs.exercises.filter { ex ->
            ex.selectable &&
                ex.skill <= request.skillLevel &&
                ex.jointLoad.none { it in request.avoidJoints } &&
                ex.equipment.all { it in availableEquip } &&
                when (style.domain) {
                    "load" -> ex.scoring == "load" || ex.scoring == "both"
                    "mobility" -> ex.scoring == "mobility"
                    else -> ex.scoring == "time" || ex.scoring == "both"
                }
        }

        val dayNames = request.availableDays.ifEmpty { listOf("mon", "tue", "thu", "fri") }
        val weeks = (0 until request.blockWeeks.coerceIn(1, 12)).map { wIdx ->
            val isDeload = request.blockWeeks >= 4 && wIdx == request.blockWeeks - 1
            val usedInWeek = mutableSetOf<String>()
            val sessions = split.days.mapIndexed { dIdx, day ->
                val rng = SeededRng(request.seed + wIdx * 31L + dIdx * 7L)
                val weekday = dayNames[dIdx % dayNames.size].replaceFirstChar { it.uppercase() }
                val labeledDay = day.copy(label = "$weekday · ${day.label}")
                if (style.domain == "time") {
                    buildTimeSession(labeledDay, style, domainCatalog, usedInWeek, rng)
                } else {
                    buildLoadSession(labeledDay, style, domainCatalog, usedInWeek, wIdx, isDeload, rng)
                }
            }
            GeneratedWeek(week = wIdx + 1, isDeload = isDeload, sessions = sessions)
        }

        return GeneratedProgram(
            styleId = style.id,
            styleName = style.name,
            splitId = split.id,
            splitName = split.name,
            weeks = weeks
        )
    }

    private fun buildLoadSession(
        day: SplitDayDef,
        style: StyleDef,
        catalog: List<EngineExerciseDef>,
        usedInWeek: MutableSet<String>,
        weekIdx: Int,
        isDeload: Boolean,
        rng: SeededRng
    ): GeneratedSession {
        var fatigueUsed = 0
        val blocks = mutableListOf<GeneratedBlock>()
        val repMin = style.repRange?.min ?: 6
        val repMax = style.repRange?.max ?: 12
        val baseSets = style.setsPerMainLift?.let { (it.min + it.max) / 2 } ?: 3
        val intensity = style.intensityBand?.let { (((it.min + it.max) / 2.0) * 100).roundToInt() } ?: 75

        for ((pIdx, pattern) in day.patterns.withIndex()) {
            if (fatigueUsed >= style.fatigueBudget) break
            val emphasis = style.patternEmphasis[pattern] ?: 0.5
            if (emphasis <= 0.0) continue

            val candidates = catalog.filter { it.pattern == pattern }
                .sortedByDescending { (if (it.isCompound && pIdx < 2) 2 else 0) - (if (it.id in usedInWeek) 3 else 0) }
            val topPool = candidates.take(4)
            val chosen = rng.pick(topPool) ?: continue
            usedInWeek.add(chosen.id)
            fatigueUsed += chosen.fatigueCost

            val isMain = pIdx < 2 && chosen.isCompound
            val rawSets = if (isMain) baseSets else max(2, (baseSets * (1.0 - style.accessoryRatio * 0.4)).roundToInt())
            val setCount = if (isDeload) max(2, (rawSets * 0.65).roundToInt()) else rawSets
            val reps = if (isMain) repMin + ((repMax - repMin) / 3) else (repMin + repMax) / 2
            val rir = if (isDeload) min(4, chosen.defaultRIR + 2) else max(1, chosen.defaultRIR - (weekIdx / 2))
            val rest = if (isMain) (style.restSeconds?.main ?: chosen.restSeconds) else (style.restSeconds?.accessory ?: chosen.restSeconds)

            blocks.add(
                GeneratedBlock(
                    blockType = "straight",
                    items = listOf(
                        GeneratedSetSpec(
                            exerciseId = chosen.id,
                            exerciseName = chosen.name,
                            trackingType = chosen.trackingType,
                            setCount = setCount,
                            reps = if (chosen.trackingType == "time") null else reps,
                            durationSec = if (chosen.trackingType == "time") 45 else null,
                            restSec = rest,
                            rir = rir,
                            intensityPct = if (isMain) intensity else null
                        )
                    )
                )
            )
        }
        return GeneratedSession(dayLabel = day.label, blocks = blocks)
    }

    private fun buildTimeSession(
        day: SplitDayDef,
        style: StyleDef,
        catalog: List<EngineExerciseDef>,
        usedInWeek: MutableSet<String>,
        rng: SeededRng
    ): GeneratedSession {
        val items = mutableListOf<GeneratedSetSpec>()
        val wr = style.workRest ?: WorkRestSpec()
        for (pattern in day.patterns.take(4)) {
            val pool = catalog.filter { it.pattern == pattern && it.id !in usedInWeek }.ifEmpty {
                catalog.filter { it.pattern == pattern }
            }
            val chosen = rng.pick(pool.take(5)) ?: continue
            usedInWeek.add(chosen.id)
            items.add(
                GeneratedSetSpec(
                    exerciseId = chosen.id,
                    exerciseName = chosen.name,
                    trackingType = "time",
                    setCount = wr.rounds,
                    durationSec = wr.workSeconds,
                    restSec = wr.restSeconds,
                    rir = 2
                )
            )
        }
        return GeneratedSession(
            dayLabel = day.label,
            blocks = listOf(
                GeneratedBlock(
                    blockType = "circuit",
                    title = style.name,
                    roundsTarget = wr.rounds,
                    items = items
                )
            )
        )
    }

    fun expandBenchmark(benchmark: BenchmarkDef, defs: EngineDefs): GeneratedSession {
        val exMap = defs.exercises.associateBy { it.id }
        val rds = benchmark.rounds ?: 1
        val items = benchmark.movements.map { mv ->
            val ex = exMap[mv.exerciseId]
            GeneratedSetSpec(
                exerciseId = mv.exerciseId,
                exerciseName = ex?.name ?: mv.exerciseId,
                trackingType = if (mv.workSeconds != null) "time" else (ex?.trackingType ?: "weight_reps"),
                setCount = rds,
                reps = mv.reps,
                durationSec = mv.workSeconds,
                restSec = mv.restSeconds,
                rir = 1
            )
        }
        return GeneratedSession(
            dayLabel = benchmark.name,
            blocks = listOf(
                GeneratedBlock(
                    blockType = benchmark.blockType,
                    title = benchmark.name,
                    timeCapSec = benchmark.timeCapSeconds,
                    roundsTarget = benchmark.rounds,
                    items = items
                )
            )
        )
    }

    fun generateDailyWod(
        track: String,
        sessionMinutes: Int,
        benchmarkId: String,
        equipmentProfileId: String,
        skillLevel: Int,
        seed: Long,
        defs: EngineDefs
    ): Pair<GeneratedSession, String> {
        if (track == "crossfit" && defs.benchmarks.isNotEmpty()) {
            val bm = if (benchmarkId == "daily") {
                val rng = SeededRng(seed)
                rng.pick(defs.benchmarks) ?: defs.benchmarks.first()
            } else {
                defs.benchmarks.find { it.id == benchmarkId } ?: defs.benchmarks.first()
            }
            return expandBenchmark(bm, defs) to bm.description
        }

        val profile = defs.equipmentProfiles.find { it.id == equipmentProfileId } ?: defs.equipmentProfiles.first()
        val availableEquip = profile.available.toSet()
        val eligible = defs.exercises.filter { ex ->
            ex.selectable &&
                ex.skill <= skillLevel &&
                ex.equipment.all { it in availableEquip } &&
                (ex.scoring == "time" || ex.scoring == "both")
        }
        val rng = SeededRng(seed)
        val targetPatterns = listOf("squat", "push_h", "pull_h", "hinge", "core", "monostructural")
        val chosen = mutableListOf<EngineExerciseDef>()
        for (pat in targetPatterns) {
            val pool = eligible.filter { it.pattern == pat && it.id !in chosen.map { c -> c.id } }
            val pick = rng.pick(pool.take(6))
            if (pick != null) chosen.add(pick)
        }
        if (chosen.size < 4) {
            val fallback = eligible.filter { ex -> chosen.none { it.id == ex.id } }
            while (chosen.size < 4 && fallback.isNotEmpty()) {
                val pick = rng.pick(fallback) ?: break
                if (chosen.none { it.id == pick.id }) chosen.add(pick) else break
            }
        }
        val rounds = when {
            sessionMinutes <= 15 -> 3
            sessionMinutes <= 20 -> 4
            sessionMinutes <= 30 -> 5
            sessionMinutes <= 45 -> 6
            else -> 8
        }
        val items = chosen.map { ex ->
            GeneratedSetSpec(
                exerciseId = ex.id,
                exerciseName = ex.name,
                trackingType = "time",
                setCount = rounds,
                durationSec = 40,
                restSec = 20,
                rir = 2
            )
        }
        val title = "Daily Full-Body HIIT (${sessionMinutes}m)"
        val desc = "$rounds rounds · 40s work / 20s rest · ${chosen.size} stations"
        return GeneratedSession(
            dayLabel = title,
            blocks = listOf(
                GeneratedBlock(
                    blockType = "circuit",
                    title = title,
                    timeCapSec = sessionMinutes * 60,
                    roundsTarget = rounds,
                    items = items
                )
            )
        ) to desc
    }
}
