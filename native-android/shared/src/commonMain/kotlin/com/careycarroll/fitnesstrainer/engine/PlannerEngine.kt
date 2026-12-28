package com.careycarroll.fitnesstrainer.engine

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
    val jointLoad: List<String> = emptyList(),
    val position: String? = null,
    val secondaryMuscles: List<String> = emptyList(),
    val exerciseFamily: String? = null
)

@Serializable
data class ExercisesSeedFile(val exercises: List<EngineExerciseDef> = emptyList())

@Serializable
data class VolumeLandmarkDef(
    val mv: Int,
    val mev: Int,
    val mav: Int,
    val mrv: Int
)

@Serializable
data class LandmarksFile(val landmarks: Map<String, VolumeLandmarkDef> = emptyMap())

@Serializable
data class MobilityPoseDef(
    val exerciseId: String,
    val holdSeconds: Int? = null
)

@Serializable
data class MobilityFlowDef(
    val id: String,
    val name: String,
    val styles: List<String> = emptyList(),
    val poses: List<MobilityPoseDef> = emptyList()
)

@Serializable
data class MobilityFlowsFile(val flows: List<MobilityFlowDef> = emptyList())

@Serializable
data class StaticProgramDef(
    val id: String,
    val name: String,
    val category: String = "Classic",
    val summary: String = "",
    val weeks: List<GeneratedWeek> = emptyList()
)

@Serializable
data class StaticProgramsFile(val programs: List<StaticProgramDef> = emptyList())

data class EngineDefs(
    val exercises: List<EngineExerciseDef>,
    val styles: List<StyleDef>,
    val splits: List<SplitDef>,
    val equipmentProfiles: List<EquipmentProfileDef>,
    val benchmarks: List<BenchmarkDef>,
    val landmarks: Map<String, VolumeLandmarkDef> = emptyMap(),
    val mobilityFlows: List<MobilityFlowDef> = emptyList(),
    val staticPrograms: List<StaticProgramDef> = emptyList()
) {
    companion object {
        private val json = Json { ignoreUnknownKeys = true }

        fun loadFromJson(
            exercisesJson: String,
            stylesJson: String,
            splitsJson: String,
            equipmentJson: String,
            benchmarksJson: String,
            landmarksJson: String,
            mobilityFlowsJson: String,
            staticProgramsJson: String? = null
        ): EngineDefs {
            val staticProgs = staticProgramsJson?.let { raw ->
                runCatching {
                    json.decodeFromString<StaticProgramsFile>(raw).programs
                }.getOrDefault(emptyList())
            } ?: emptyList()
            return EngineDefs(
                exercises = json.decodeFromString<ExercisesSeedFile>(exercisesJson).exercises,
                styles = json.decodeFromString<StylesFile>(stylesJson).styles,
                splits = json.decodeFromString<SplitsFile>(splitsJson).splits,
                equipmentProfiles = json.decodeFromString<EquipmentFile>(equipmentJson).profiles,
                benchmarks = json.decodeFromString<BenchmarksFile>(benchmarksJson).benchmarks,
                landmarks = json.decodeFromString<LandmarksFile>(landmarksJson).landmarks,
                mobilityFlows = json.decodeFromString<MobilityFlowsFile>(mobilityFlowsJson).flows,
                staticPrograms = staticProgs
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
    val liftVariance: Int = 50,
    val seed: Long = 1337L
)

@Serializable
data class SetPrescriptionDef(
    val reps: Int? = null,
    val intensityPct: Int? = null,
    val isAmrap: Boolean = false,
    val rir: Int? = null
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
    val intensityPct: Int? = null,
    val isAmrap: Boolean = false,
    val setRamps: List<SetPrescriptionDef> = emptyList()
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
data class MuscleVolumeReport(
    val muscle: String,
    val direct: Int,
    val indirect: Int,
    val total: Double,
    val landmark: VolumeLandmarkDef? = null,
    val verdict: String
)

@Serializable
data class GeneratedWeek(
    val week: Int,
    val isDeload: Boolean,
    val sessions: List<GeneratedSession>,
    val volume: Map<String, MuscleVolumeReport> = emptyMap(),
    val volumeConcerns: List<MuscleVolumeReport> = emptyList()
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

        val exMap = defs.exercises.associateBy { it.id }
        val dayNames = request.availableDays.ifEmpty { listOf("mon", "tue", "thu", "fri") }
        val weeks = (0 until request.blockWeeks.coerceIn(1, 12)).map { wIdx ->
            val isDeload = request.blockWeeks >= 4 && wIdx == request.blockWeeks - 1
            val usedInWeek = mutableSetOf<String>()
            val weeklyMuscleSets = mutableMapOf<String, Double>()
            val sessions = split.days.mapIndexed { dIdx, day ->
                val rng = SeededRng(request.seed + wIdx * 31L + dIdx * 7L)
                val weekday = dayNames[dIdx % dayNames.size].replaceFirstChar { it.uppercase() }
                val labeledDay = day.copy(label = "$weekday · ${day.label}")
                when (style.domain) {
                    "time" -> buildTimeSession(labeledDay, style, domainCatalog, usedInWeek, rng)
                    "mobility" -> buildMobilitySession(labeledDay, style, domainCatalog, defs.mobilityFlows, request.seed, dIdx)
                    else -> buildLoadSession(labeledDay, style, domainCatalog, usedInWeek, weeklyMuscleSets, defs.landmarks, wIdx, isDeload, request.liftVariance, rng)
                }
            }
            val volume = if (style.domain == "load") computeWeeklyVolume(sessions, exMap, defs.landmarks) else emptyMap()
            val concerns = volumeConcerns(volume)
            GeneratedWeek(week = wIdx + 1, isDeload = isDeload, sessions = sessions, volume = volume, volumeConcerns = concerns)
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
        weeklyMuscleSets: MutableMap<String, Double>,
        landmarks: Map<String, VolumeLandmarkDef>,
        weekIdx: Int,
        isDeload: Boolean,
        liftVariance: Int,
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
                .sortedByDescending { ex ->
                    val compoundBonus = if (ex.isCompound && pIdx < 2) 2 else 0
                    val repeatPenalty = if (ex.id in usedInWeek) 3 else 0
                    val mrvPenalty = if (ex.primaryMuscles.any { m ->
                            val lm = landmarks[m]
                            lm != null && (weeklyMuscleSets[m] ?: 0.0) >= lm.mrv
                        }) 5 else 0
                    compoundBonus - repeatPenalty - mrvPenalty
                }
            val poolSize = when {
                liftVariance <= 15 -> 1
                liftVariance >= 85 -> 12
                else -> ((liftVariance / 100.0) * 8.0).roundToInt().coerceIn(2, 10)
            }
            val topPool = candidates.take(poolSize)
            val chosen = rng.pick(topPool) ?: continue
            val isMain = pIdx < 2 && chosen.isCompound
            val rawSets = if (isMain) baseSets else max(2, (baseSets * (1.0 - style.accessoryRatio * 0.4)).roundToInt())
            var setCount = if (isDeload) max(2, (rawSets * 0.65).roundToInt()) else rawSets

            // Prevent burning out a muscle group past MRV on accessories / extra sets
            val minHeadroom = chosen.primaryMuscles.mapNotNull { m ->
                val lm = landmarks[m] ?: return@mapNotNull null
                lm.mrv - (weeklyMuscleSets[m] ?: 0.0)
            }.minOrNull()
            if (minHeadroom != null && minHeadroom <= 0.0 && !isMain && blocks.isNotEmpty()) {
                continue
            }
            if (minHeadroom != null && setCount > minHeadroom.toInt()) {
                setCount = max(if (isMain) 2 else 1, minHeadroom.toInt())
            }

            usedInWeek.add(chosen.id)
            fatigueUsed += chosen.fatigueCost
            chosen.primaryMuscles.forEach { m ->
                if (m != "systemic") weeklyMuscleSets[m] = (weeklyMuscleSets[m] ?: 0.0) + setCount
            }
            chosen.secondaryMuscles.forEach { m ->
                if (m != "systemic") weeklyMuscleSets[m] = (weeklyMuscleSets[m] ?: 0.0) + setCount * 0.5
            }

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

    private val positionTransitions: Map<String, Set<String>> = mapOf(
        "standing" to setOf("standing", "hinge", "kneeling", "plank"),
        "hinge" to setOf("standing", "hinge", "plank", "all_fours", "kneeling"),
        "plank" to setOf("plank", "prone", "all_fours", "hinge", "side_lying"),
        "prone" to setOf("prone", "all_fours", "plank", "side_lying", "hinge", "kneeling"),
        "all_fours" to setOf("all_fours", "kneeling", "plank", "prone", "seated", "supine"),
        "kneeling" to setOf("kneeling", "all_fours", "standing", "seated", "side_lying"),
        "seated" to setOf("seated", "supine", "all_fours", "kneeling", "side_lying"),
        "side_lying" to setOf("side_lying", "supine", "prone", "all_fours"),
        "supine" to setOf("supine", "seated", "side_lying", "all_fours")
    )

    private fun canTransition(fromPosition: String?, toPosition: String?): Boolean {
        if (fromPosition == null || toPosition == null) return true
        return positionTransitions[fromPosition]?.contains(toPosition) ?: false
    }

    private fun buildMobilitySession(
        day: SplitDayDef,
        style: StyleDef,
        catalog: List<EngineExerciseDef>,
        mobilityFlows: List<MobilityFlowDef>,
        seed: Long,
        dayIndex: Int
    ): GeneratedSession {
        val byId = catalog.associateBy { it.id }
        val matchingFlows = mobilityFlows.filter { flow ->
            style.id in flow.styles &&
                flow.poses.isNotEmpty() &&
                flow.poses.all { it.exerciseId in byId }
        }
        val defaultHold = style.workRest?.workSeconds ?: 40
        val defaultRest = style.workRest?.restSeconds ?: 5

        var flowLabel = day.label
        val items = if (matchingFlows.isNotEmpty()) {
            val idx = ((kotlin.math.abs(seed) + dayIndex) % matchingFlows.size).toInt()
            val chosenFlow = matchingFlows[idx]
            flowLabel = "${day.label}: ${chosenFlow.name}"
            chosenFlow.poses.map { p ->
                val ex = byId.getValue(p.exerciseId)
                GeneratedSetSpec(
                    exerciseId = ex.id,
                    exerciseName = ex.name,
                    trackingType = "time",
                    setCount = 1,
                    durationSec = p.holdSeconds ?: defaultHold,
                    restSec = defaultRest,
                    rir = 0
                )
            }
        } else if (catalog.isNotEmpty()) {
            val rng = SeededRng(seed + dayIndex * 104729L)
            val targetCount = min(catalog.size, 5)
            val start = rng.pick(catalog)!!
            val seq = mutableListOf(start)
            val used = mutableSetOf(start.id)
            while (seq.size < targetCount) {
                val prev = seq.last()
                val candidates = catalog.filter { it.id !in used && canTransition(prev.position, it.position) }
                val pool = candidates.ifEmpty { catalog.filter { it.id !in used } }
                val pick = rng.pick(pool) ?: break
                seq.add(pick)
                used.add(pick.id)
            }
            seq.map { ex ->
                GeneratedSetSpec(
                    exerciseId = ex.id,
                    exerciseName = ex.name,
                    trackingType = "time",
                    setCount = 1,
                    durationSec = defaultHold,
                    restSec = defaultRest,
                    rir = 0
                )
            }
        } else {
            emptyList()
        }

        val blocks = if (items.isNotEmpty()) {
            listOf(GeneratedBlock(blockType = "flow", title = flowLabel, items = items))
        } else {
            emptyList()
        }
        return GeneratedSession(dayLabel = flowLabel, blocks = blocks)
    }

    fun classifyVolume(total: Double, landmark: VolumeLandmarkDef?): String {
        if (landmark == null) return "no-landmark"
        if (total == 0.0) return "untrained"
        if (total > landmark.mrv) return "over-mrv"
        if (total > landmark.mav) return "above-mav"
        if (total >= landmark.mev) return "productive"
        if (total >= landmark.mv) return "maintenance"
        return "below-mv"
    }

    fun computeWeeklyVolume(
        sessions: List<GeneratedSession>,
        exMap: Map<String, EngineExerciseDef>,
        landmarks: Map<String, VolumeLandmarkDef>
    ): Map<String, MuscleVolumeReport> {
        val directAcc = mutableMapOf<String, Int>()
        val indirectAcc = mutableMapOf<String, Int>()
        for (sess in sessions) {
            for (blk in sess.blocks) {
                for (item in blk.items) {
                    val ex = exMap[item.exerciseId] ?: continue
                    val sets = item.setCount
                    if (sets <= 0) continue
                    for (m in ex.primaryMuscles) {
                        if (m == "systemic") continue
                        directAcc[m] = (directAcc[m] ?: 0) + sets
                    }
                    for (m in ex.secondaryMuscles) {
                        if (m == "systemic") continue
                        indirectAcc[m] = (indirectAcc[m] ?: 0) + sets
                    }
                }
            }
        }
        val out = linkedMapOf<String, MuscleVolumeReport>()
        for ((muscle, lm) in landmarks) {
            if (muscle == "systemic") continue
            val d = directAcc[muscle] ?: 0
            val ind = indirectAcc[muscle] ?: 0
            val total = ((d + ind * 0.5) * 10.0).roundToInt() / 10.0
            out[muscle] = MuscleVolumeReport(
                muscle = muscle,
                direct = d,
                indirect = ind,
                total = total,
                landmark = lm,
                verdict = classifyVolume(total, lm)
            )
        }
        for (muscle in (directAcc.keys + indirectAcc.keys)) {
            if (muscle in out || muscle == "systemic") continue
            val d = directAcc[muscle] ?: 0
            val ind = indirectAcc[muscle] ?: 0
            val total = ((d + ind * 0.5) * 10.0).roundToInt() / 10.0
            out[muscle] = MuscleVolumeReport(
                muscle = muscle,
                direct = d,
                indirect = ind,
                total = total,
                landmark = null,
                verdict = "no-landmark"
            )
        }
        return out
    }

    fun volumeConcerns(volume: Map<String, MuscleVolumeReport>): List<MuscleVolumeReport> {
        val rank = mapOf(
            "over-mrv" to 0,
            "untrained" to 1,
            "below-mv" to 2,
            "above-mav" to 3,
            "maintenance" to 4,
            "no-landmark" to 5
        )
        return volume.values
            .filter { it.verdict != "productive" }
            .sortedWith(compareBy<MuscleVolumeReport> { rank[it.verdict] ?: 9 }.thenByDescending { it.total })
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
        defs: EngineDefs,
        avoidJoints: Set<String> = emptySet()
    ): Pair<GeneratedSession, String> {
        if (track == "crossfit" && defs.benchmarks.isNotEmpty()) {
            val exById = defs.exercises.associateBy { it.id }
            fun hasAvoidedJoint(bm: BenchmarkDef): Boolean =
                avoidJoints.isNotEmpty() && bm.movements.any { mv ->
                    exById[mv.exerciseId]?.jointLoad?.any { it in avoidJoints } == true
                }
            val bm = if (benchmarkId == "daily") {
                val safe = if (avoidJoints.isNotEmpty()) {
                    defs.benchmarks.filter { !hasAvoidedJoint(it) }.ifEmpty { defs.benchmarks }
                } else defs.benchmarks
                val rng = SeededRng(seed)
                rng.pick(safe) ?: safe.first()
            } else {
                defs.benchmarks.find { it.id == benchmarkId } ?: defs.benchmarks.first()
            }
            val warning = if (hasAvoidedJoint(bm)) {
                " · Note: includes movement(s) loading avoided joint(s): ${avoidJoints.joinToString(", ") { it.replace('_', ' ') }}"
            } else ""
            return expandBenchmark(bm, defs) to (bm.description + warning)
        }

        val profile = defs.equipmentProfiles.find { it.id == equipmentProfileId } ?: defs.equipmentProfiles.first()
        val availableEquip = profile.available.toSet()
        val slowSetupEquip = setOf("barbell", "smith_machine", "rack", "leg_press", "hack_squat", "belt_squat")
        val eligibleAll = defs.exercises.filter { ex ->
            ex.selectable &&
                ex.skill <= skillLevel &&
                ex.equipment.all { it in availableEquip } &&
                ex.jointLoad.none { it in avoidJoints }
        }
        val hiitFast = eligibleAll.filter { ex -> ex.equipment.none { it in slowSetupEquip } }
        val rng = SeededRng(seed)
        val (workSec, restSec) = when {
            skillLevel <= 2 -> 30 to 30
            skillLevel == 3 -> 40 to 20
            else -> 45 to 15
        }
        val usedIds = mutableSetOf<String>()

        fun pickStations(patterns: List<String>, count: Int): List<EngineExerciseDef> {
            val picked = mutableListOf<EngineExerciseDef>()
            for (pat in patterns) {
                if (picked.size >= count) break
                val fastPool = hiitFast.filter { it.pattern == pat && it.id !in usedIds }
                val pool = fastPool.ifEmpty {
                    eligibleAll.filter { it.pattern == pat && it.id !in usedIds }
                }
                val ex = rng.pick(pool)
                if (ex != null) {
                    picked.add(ex)
                    usedIds.add(ex.id)
                }
            }
            if (picked.size < count) {
                val fallback = (hiitFast.ifEmpty { eligibleAll }).filter { it.id !in usedIds }
                while (picked.size < count) {
                    val rem = fallback.filter { it.id !in usedIds }
                    val ex = rng.pick(rem) ?: break
                    picked.add(ex)
                    usedIds.add(ex.id)
                }
            }
            return picked
        }

        fun toBlock(blockTitle: String, stations: List<EngineExerciseDef>, rounds: Int): GeneratedBlock {
            val items = stations.map { ex ->
                GeneratedSetSpec(
                    exerciseId = ex.id,
                    exerciseName = ex.name,
                    trackingType = "time",
                    setCount = rounds,
                    durationSec = workSec,
                    restSec = restSec,
                    rir = 2
                )
            }
            return GeneratedBlock(
                blockType = "circuit",
                title = blockTitle,
                timeCapSec = stations.size * rounds * (workSec + restSec),
                roundsTarget = rounds,
                items = items
            )
        }

        val blockAPatterns = listOf("squat", "push_h", "hinge", "pull_h", "core", "monostructural")
        val blockBPatterns = listOf("lunge", "push_v", "hinge", "pull_v", "core", "carry", "monostructural")

        val blocks = when {
            sessionMinutes <= 15 -> listOf(toBlock("Circuit (3 rounds)", pickStations(blockAPatterns, 4), 3))
            sessionMinutes <= 20 -> listOf(toBlock("Circuit (4 rounds)", pickStations(blockAPatterns, 5), 4))
            sessionMinutes <= 30 -> listOf(toBlock("Circuit (4 rounds)", pickStations(blockAPatterns, 6), 4))
            sessionMinutes <= 45 -> listOf(
                toBlock("Block A · Strength & Power (4 rounds)", pickStations(blockAPatterns, 4), 4),
                toBlock("Block B · Metabolic Finisher (4 rounds)", pickStations(blockBPatterns, 4), 4)
            )
            else -> listOf(
                toBlock("Block A · Strength & Power (4 rounds)", pickStations(blockAPatterns, 5), 4),
                toBlock("Block B · Metabolic Finisher (4 rounds)", pickStations(blockBPatterns, 5), 4)
            )
        }

        val totalExercises = blocks.sumOf { it.items.size }
        val title = "Daily Full-Body HIIT (${sessionMinutes}m)"
        val desc = if (blocks.size > 1) {
            "2 blocks · $totalExercises stations · ${workSec}s work / ${restSec}s rest"
        } else {
            val r = blocks.firstOrNull()?.roundsTarget ?: 4
            "$r rounds · ${workSec}s work / ${restSec}s rest · $totalExercises stations"
        }
        return GeneratedSession(
            dayLabel = title,
            blocks = blocks
        ) to desc
    }
}
