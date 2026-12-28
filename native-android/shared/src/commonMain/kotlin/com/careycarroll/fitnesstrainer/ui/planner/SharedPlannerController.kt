package com.careycarroll.fitnesstrainer.ui.planner

import com.careycarroll.fitnesstrainer.data.DataRepository
import com.careycarroll.fitnesstrainer.data.SharedBlock
import com.careycarroll.fitnesstrainer.data.SharedSession
import com.careycarroll.fitnesstrainer.data.SharedSet
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.KnownMaxEntry
import com.careycarroll.fitnesstrainer.domain.PlannerDefaultsState
import com.careycarroll.fitnesstrainer.domain.ProgramScheduler
import com.careycarroll.fitnesstrainer.domain.TrainingDefaultsState
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.domain.nowEpochMillis
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.engine.EquipmentProfileDef
import com.careycarroll.fitnesstrainer.engine.GeneratedBlock
import com.careycarroll.fitnesstrainer.engine.GeneratedProgram
import com.careycarroll.fitnesstrainer.engine.GeneratedSession
import com.careycarroll.fitnesstrainer.engine.GeneratedSetSpec
import com.careycarroll.fitnesstrainer.engine.GeneratedWeek
import com.careycarroll.fitnesstrainer.engine.PlanRequest
import com.careycarroll.fitnesstrainer.engine.PlannerEngine
import com.careycarroll.fitnesstrainer.engine.SetPrescriptionDef
import com.careycarroll.fitnesstrainer.engine.StaticProgramDef
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import kotlin.math.round
import kotlin.random.Random

data class SharedWodRequest(
    val track: String = "hiit",
    val sessionMinutes: Int = 30,
    val benchmarkId: String = "daily",
    val equipmentProfileId: String = "commercial-gym",
    val skillLevel: Int = 2,
    val seed: Long = 101L,
    val avoidJoints: Set<String> = emptySet()
)

class SharedPlannerController(
    private val repo: DataRepository,
    private val scope: CoroutineScope
) {
    private val json = Json { ignoreUnknownKeys = true }

    private val _defs = MutableStateFlow<EngineDefs?>(null)
    val defs: StateFlow<EngineDefs?> = _defs.asStateFlow()

    private val _request = MutableStateFlow(PlanRequest())
    val request: StateFlow<PlanRequest> = _request.asStateFlow()

    private val _program = MutableStateFlow<GeneratedProgram?>(null)
    val program: StateFlow<GeneratedProgram?> = _program.asStateFlow()

    private val _selectedWeekIdx = MutableStateFlow(0)
    val selectedWeekIdx: StateFlow<Int> = _selectedWeekIdx.asStateFlow()

    private val _wodRequest = MutableStateFlow(
        SharedWodRequest(seed = DateHelper.parseEpochDays(todayIsoDate()))
    )
    val wodRequest: StateFlow<SharedWodRequest> = _wodRequest.asStateFlow()

    private val _wodSession = MutableStateFlow<GeneratedSession?>(null)
    val wodSession: StateFlow<GeneratedSession?> = _wodSession.asStateFlow()

    private val _wodDescription = MutableStateFlow("")
    val wodDescription: StateFlow<String> = _wodDescription.asStateFlow()

    private val _substitutionNotices = MutableStateFlow<List<String>>(emptyList())
    val substitutionNotices: StateFlow<List<String>> = _substitutionNotices.asStateFlow()

    private fun newId(prefix: String): String =
        "${prefix}_${nowEpochMillis()}_${Random.nextInt(100000, 999999)}"

    fun initWithDefs(loaded: EngineDefs) {
        scope.launch {
            val savedDefaults = repo.getSetting("planner_defaults")?.let { raw ->
                runCatching { json.decodeFromString<PlannerDefaultsState>(raw) }.getOrNull()
            }
            val trainingDefaults = repo.getSetting("training_defaults")?.let { raw ->
                runCatching { json.decodeFromString<TrainingDefaultsState>(raw) }.getOrNull()
            }
            _request.value = _request.value.copy(
                styleId = savedDefaults?.styleId ?: _request.value.styleId,
                splitId = if (savedDefaults != null) savedDefaults.splitId else _request.value.splitId,
                daysPerWeek = savedDefaults?.daysPerWeek ?: _request.value.daysPerWeek,
                availableDays = savedDefaults?.availableDays?.takeIf { it.isNotEmpty() } ?: _request.value.availableDays,
                blockWeeks = savedDefaults?.blockWeeks ?: _request.value.blockWeeks,
                skillLevel = savedDefaults?.skillLevel ?: _request.value.skillLevel,
                avoidJoints = trainingDefaults?.avoidJoints ?: _request.value.avoidJoints
            )
            val avoidJointsSet = trainingDefaults?.avoidJoints?.toSet() ?: emptySet()
            _wodRequest.value = _wodRequest.value.copy(
                skillLevel = savedDefaults?.skillLevel ?: _wodRequest.value.skillLevel,
                avoidJoints = avoidJointsSet
            )
            _defs.value = loaded
            _program.value = PlannerEngine.generate(_request.value, loaded)
            refreshWod(_wodRequest.value, loaded)

            launch {
                repo.observeSetting("training_defaults").collect { raw ->
                    val td = raw?.let { runCatching { json.decodeFromString<TrainingDefaultsState>(it) }.getOrNull() }
                    val joints = td?.avoidJoints?.toSet() ?: emptySet()
                    if (joints != _wodRequest.value.avoidJoints) {
                        _wodRequest.value = _wodRequest.value.copy(avoidJoints = joints)
                        _defs.value?.let { refreshWod(_wodRequest.value, it) }
                    }
                }
            }

            launch {
                repo.observeSetting("planner_defaults").collect { raw ->
                    val pd = raw?.let { runCatching { json.decodeFromString<PlannerDefaultsState>(it) }.getOrNull() }
                        ?: return@collect
                    val days = pd.availableDays.takeIf { it.isNotEmpty() } ?: _request.value.availableDays
                    if (days != _request.value.availableDays || pd.liftVariance != _request.value.liftVariance) {
                        _request.value = _request.value.copy(availableDays = days, liftVariance = pd.liftVariance)
                        _defs.value?.let { _program.value = PlannerEngine.generate(_request.value, it) }
                    }
                }
            }

            var firstDbEmission = true
            repo.observeProfiles().collect { dbProfiles ->
                if (dbProfiles.isEmpty()) return@collect
                val mapped = dbProfiles.map { p ->
                    EquipmentProfileDef(id = p.id, name = p.name, available = p.available)
                }
                val activeId = dbProfiles.firstOrNull { it.isActive }?.id ?: mapped.first().id
                val updatedDefs = loaded.copy(equipmentProfiles = mapped)
                _defs.value = updatedDefs

                if (firstDbEmission || mapped.none { it.id == _request.value.equipmentProfileId }) {
                    _request.value = _request.value.copy(equipmentProfileId = activeId)
                }
                if (firstDbEmission || mapped.none { it.id == _wodRequest.value.equipmentProfileId }) {
                    _wodRequest.value = _wodRequest.value.copy(equipmentProfileId = activeId)
                }
                firstDbEmission = false

                _program.value = PlannerEngine.generate(_request.value, updatedDefs)
                refreshWod(_wodRequest.value, updatedDefs)
            }
        }
    }

    fun updateRequest(transform: (PlanRequest) -> PlanRequest) {
        val next = transform(_request.value)
        _request.value = next
        _defs.value?.let { d ->
            _program.value = PlannerEngine.generate(next, d)
            _selectedWeekIdx.value = 0
        }
    }

    fun selectWeek(index: Int) {
        _selectedWeekIdx.value = index
    }

    fun loadAssetStaticProgram(prog: StaticProgramDef) {
        if (prog.weeks.isEmpty()) return
        _program.value = GeneratedProgram(
            styleId = prog.id,
            styleName = prog.name,
            splitId = prog.id,
            splitName = prog.summary.ifBlank { "${prog.weeks.size} weeks" },
            weeks = prog.weeks
        )
        _selectedWeekIdx.value = 0
    }

    fun loadStaticProgram(programId: String) {
        val defsMap = _defs.value?.exercises?.associateBy { it.id } ?: emptyMap()
        fun spec(exId: String, fallbackName: String, sets: Int, reps: Int?, durSec: Int? = null, restSec: Int = 120, rir: Int = 2): GeneratedSetSpec {
            val ex = defsMap[exId]
            return GeneratedSetSpec(
                exerciseId = exId,
                exerciseName = ex?.name ?: fallbackName,
                trackingType = ex?.trackingType ?: if (durSec != null) "time" else "weight_reps",
                setCount = sets,
                reps = reps,
                durationSec = durSec,
                restSec = restSec,
                rir = rir
            )
        }
        fun block(title: String, item: GeneratedSetSpec) = GeneratedBlock(blockType = "straight", title = title, items = listOf(item))

        val (styleId, styleName, splitId, splitName, baseSessions) = when (programId) {
            "5x5_linear" -> listOf(
                "static_5x5", "5×5 Linear Strength", "static_3d", "Full Body A/B (3d/wk)",
                listOf(
                    GeneratedSession("Day 1 · Workout A", listOf(
                        block("Squat", spec("back-squat", "Back Squat", 5, 5, restSec = 180, rir = 2)),
                        block("Bench", spec("barbell-bench-press", "Barbell Bench Press", 5, 5, restSec = 150, rir = 2)),
                        block("Row", spec("barbell-row", "Barbell Row", 5, 5, restSec = 120, rir = 2))
                    )),
                    GeneratedSession("Day 2 · Workout B", listOf(
                        block("Squat", spec("back-squat", "Back Squat", 5, 5, restSec = 180, rir = 2)),
                        block("Press", spec("overhead-press", "Overhead Press", 5, 5, restSec = 150, rir = 2)),
                        block("Deadlift", spec("conventional-deadlift", "Conventional Deadlift", 1, 5, restSec = 180, rir = 1))
                    )),
                    GeneratedSession("Day 3 · Workout A", listOf(
                        block("Squat", spec("back-squat", "Back Squat", 5, 5, restSec = 180, rir = 2)),
                        block("Bench", spec("barbell-bench-press", "Barbell Bench Press", 5, 5, restSec = 150, rir = 2)),
                        block("Row", spec("barbell-row", "Barbell Row", 5, 5, restSec = 120, rir = 2))
                    ))
                )
            )
            "ppl_6d" -> listOf(
                "static_ppl", "Push / Pull / Legs", "static_6d", "PPL 6-Day Rotation",
                listOf(
                    GeneratedSession("Day 1 · Push A", listOf(
                        block("Bench", spec("barbell-bench-press", "Barbell Bench Press", 4, 6, restSec = 150)),
                        block("Incline", spec("incline-dumbbell-press", "Incline Dumbbell Press", 3, 10, restSec = 90)),
                        block("OHP", spec("overhead-press", "Overhead Press", 3, 8, restSec = 120)),
                        block("Side Delt", spec("dumbbell-lateral-raise", "Dumbbell Lateral Raise", 3, 15, restSec = 60)),
                        block("Triceps", spec("cable-triceps-pushdown", "Cable Triceps Pushdown", 3, 12, restSec = 60))
                    )),
                    GeneratedSession("Day 2 · Pull A", listOf(
                        block("Vertical Pull", spec("pull-up", "Pull-Up", 3, 8, restSec = 120)),
                        block("Row", spec("barbell-row", "Barbell Row", 4, 8, restSec = 120)),
                        block("Cable Row", spec("seated-cable-row", "Seated Cable Row", 3, 12, restSec = 90)),
                        block("Rear Delt", spec("face-pull", "Face Pull", 3, 15, restSec = 60)),
                        block("Biceps", spec("barbell-curl", "Barbell Curl", 3, 10, restSec = 60))
                    )),
                    GeneratedSession("Day 3 · Legs A", listOf(
                        block("Squat", spec("back-squat", "Back Squat", 4, 6, restSec = 180)),
                        block("Hinge", spec("romanian-deadlift", "Romanian Deadlift", 3, 8, restSec = 120)),
                        block("Quad", spec("leg-press", "Leg Press", 3, 12, restSec = 90)),
                        block("Calves", spec("standing-calf-raise", "Standing Calf Raise", 4, 15, restSec = 60))
                    )),
                    GeneratedSession("Day 4 · Push B", listOf(
                        block("OHP", spec("overhead-press", "Overhead Press", 4, 6, restSec = 150)),
                        block("Incline", spec("incline-dumbbell-press", "Incline Dumbbell Press", 4, 10, restSec = 90)),
                        block("Side Delt", spec("dumbbell-lateral-raise", "Dumbbell Lateral Raise", 4, 15, restSec = 60)),
                        block("Triceps", spec("cable-triceps-pushdown", "Cable Triceps Pushdown", 3, 12, restSec = 60))
                    )),
                    GeneratedSession("Day 5 · Pull B", listOf(
                        block("Pulldown", spec("lat-pulldown", "Lat Pulldown", 4, 10, restSec = 90)),
                        block("Cable Row", spec("seated-cable-row", "Seated Cable Row", 4, 10, restSec = 90)),
                        block("Rear Delt", spec("face-pull", "Face Pull", 3, 15, restSec = 60)),
                        block("Biceps", spec("dumbbell-curl", "Dumbbell Curl", 3, 12, restSec = 60))
                    )),
                    GeneratedSession("Day 6 · Legs B", listOf(
                        block("Deadlift", spec("conventional-deadlift", "Conventional Deadlift", 3, 5, restSec = 180)),
                        block("Front Squat", spec("front-squat", "Front Squat", 3, 8, restSec = 120)),
                        block("Leg Press", spec("leg-press", "Leg Press", 3, 12, restSec = 90)),
                        block("Abs", spec("hanging-leg-raise", "Hanging Leg Raise", 3, 12, restSec = 60))
                    ))
                )
            )
            "531_bbb" -> listOf(
                "static_531", "5/3/1 + BBB", "static_4d", "4-Day Main + Supplemental",
                listOf(
                    GeneratedSession("Day 1 · Squat 5/3/1", listOf(
                        block("Main Lift", spec("back-squat", "Back Squat", 3, 5, restSec = 180, rir = 1)),
                        block("BBB 5×10", spec("front-squat", "Front Squat", 5, 10, restSec = 90, rir = 3)),
                        block("Core", spec("hanging-leg-raise", "Hanging Leg Raise", 4, 12, restSec = 60))
                    )),
                    GeneratedSession("Day 2 · Bench 5/3/1", listOf(
                        block("Main Lift", spec("barbell-bench-press", "Barbell Bench Press", 3, 5, restSec = 180, rir = 1)),
                        block("BBB 5×10", spec("incline-dumbbell-press", "Incline Dumbbell Press", 5, 10, restSec = 90, rir = 3)),
                        block("Pull", spec("barbell-row", "Barbell Row", 4, 10, restSec = 90))
                    )),
                    GeneratedSession("Day 3 · Deadlift 5/3/1", listOf(
                        block("Main Lift", spec("conventional-deadlift", "Conventional Deadlift", 3, 5, restSec = 180, rir = 1)),
                        block("BBB 5×10", spec("romanian-deadlift", "Romanian Deadlift", 5, 10, restSec = 90, rir = 3)),
                        block("Core", spec("plank", "Plank", 3, null, durSec = 45, restSec = 60))
                    )),
                    GeneratedSession("Day 4 · OHP 5/3/1", listOf(
                        block("Main Lift", spec("overhead-press", "Overhead Press", 3, 5, restSec = 180, rir = 1)),
                        block("BBB 5×10", spec("dumbbell-lateral-raise", "Dumbbell Lateral Raise", 5, 12, restSec = 60, rir = 2)),
                        block("Pull", spec("pull-up", "Pull-Up", 4, 8, restSec = 90))
                    ))
                )
            )
            else -> listOf(
                "static_ul", "Upper / Lower Classic", "static_4d", "Upper/Lower 4-Day",
                listOf(
                    GeneratedSession("Day 1 · Upper Strength", listOf(
                        block("Bench", spec("barbell-bench-press", "Barbell Bench Press", 4, 5, restSec = 150)),
                        block("Row", spec("barbell-row", "Barbell Row", 4, 5, restSec = 150)),
                        block("OHP", spec("overhead-press", "Overhead Press", 3, 6, restSec = 120)),
                        block("Pull-Up", spec("pull-up", "Pull-Up", 3, 8, restSec = 90))
                    )),
                    GeneratedSession("Day 2 · Lower Squat", listOf(
                        block("Squat", spec("back-squat", "Back Squat", 4, 5, restSec = 180)),
                        block("RDL", spec("romanian-deadlift", "Romanian Deadlift", 3, 8, restSec = 120)),
                        block("Leg Press", spec("leg-press", "Leg Press", 3, 10, restSec = 90)),
                        block("Calves", spec("standing-calf-raise", "Standing Calf Raise", 4, 12, restSec = 60))
                    )),
                    GeneratedSession("Day 3 · Upper Hypertrophy", listOf(
                        block("Incline", spec("incline-dumbbell-press", "Incline Dumbbell Press", 4, 10, restSec = 90)),
                        block("Cable Row", spec("seated-cable-row", "Seated Cable Row", 4, 10, restSec = 90)),
                        block("Lat Pulldown", spec("lat-pulldown", "Lat Pulldown", 3, 12, restSec = 90)),
                        block("Lateral", spec("dumbbell-lateral-raise", "Dumbbell Lateral Raise", 3, 15, restSec = 60)),
                        block("Arms", spec("barbell-curl", "Barbell Curl", 3, 10, restSec = 60))
                    )),
                    GeneratedSession("Day 4 · Lower Hinge", listOf(
                        block("Deadlift", spec("conventional-deadlift", "Conventional Deadlift", 3, 5, restSec = 180)),
                        block("Front Squat", spec("front-squat", "Front Squat", 3, 8, restSec = 120)),
                        block("Calves", spec("standing-calf-raise", "Standing Calf Raise", 4, 15, restSec = 60)),
                        block("Core", spec("hanging-leg-raise", "Hanging Leg Raise", 3, 12, restSec = 60))
                    ))
                )
            )
        }
        @Suppress("UNCHECKED_CAST")
        val rawSessions = baseSessions as List<GeneratedSession>
        val curDefs = _defs.value
        val activeEquip = curDefs?.equipmentProfiles
            ?.find { it.id == _request.value.equipmentProfileId }
            ?.available?.toSet()
        val notices = mutableListOf<String>()
        val sessions = if (curDefs != null && activeEquip != null) {
            rawSessions.map { s ->
                s.copy(blocks = s.blocks.map { b ->
                    b.copy(items = b.items.map { item ->
                        val ex = defsMap[item.exerciseId]
                        val missing = ex != null && ex.equipment.any { it != "bodyweight" && it !in activeEquip }
                        if (!missing) {
                            item
                        } else {
                            val sub = curDefs.exercises.firstOrNull { cand ->
                                cand.id != ex!!.id &&
                                    cand.pattern == ex.pattern &&
                                    cand.equipment.all { it == "bodyweight" || it in activeEquip }
                            }
                            if (sub != null) {
                                notices += "Swapped ${ex!!.name} -> ${sub.name} (missing equipment)"
                                item.copy(exerciseId = sub.id, exerciseName = sub.name, trackingType = sub.trackingType)
                            } else {
                                item
                            }
                        }
                    })
                })
            }
        } else rawSessions
        _substitutionNotices.value = notices.distinct()

        val weeks = (1..4).map { wk ->
            val isDeload = wk == 4
            val adjusted = if (styleId == "static_531") {
                val wave = when (wk) {
                    1 -> listOf(SetPrescriptionDef(5, 65, false, 2), SetPrescriptionDef(5, 75, false, 2), SetPrescriptionDef(5, 85, true, 1))
                    2 -> listOf(SetPrescriptionDef(3, 70, false, 2), SetPrescriptionDef(3, 80, false, 2), SetPrescriptionDef(3, 90, true, 1))
                    3 -> listOf(SetPrescriptionDef(5, 75, false, 2), SetPrescriptionDef(3, 85, false, 1), SetPrescriptionDef(1, 95, true, 1))
                    else -> listOf(SetPrescriptionDef(5, 40, false, 4), SetPrescriptionDef(5, 50, false, 4), SetPrescriptionDef(5, 60, false, 4))
                }
                sessions.map { s ->
                    s.copy(blocks = s.blocks.mapIndexed { bIdx, b ->
                        b.copy(items = b.items.map { it ->
                            if (bIdx == 0) it.copy(setCount = wave.size, setRamps = wave, isAmrap = !isDeload)
                            else if (isDeload) it.copy(setCount = (it.setCount / 2).coerceAtLeast(1), rir = 4)
                            else it
                        })
                    })
                }
            } else if (!isDeload) {
                sessions
            } else {
                sessions.map { s ->
                    s.copy(blocks = s.blocks.map { b ->
                        b.copy(items = b.items.map { it.copy(setCount = (it.setCount / 2).coerceAtLeast(1), rir = 4) })
                    })
                }
            }
            GeneratedWeek(week = wk, isDeload = isDeload, sessions = adjusted)
        }
        _program.value = GeneratedProgram(
            styleId = styleId as String,
            styleName = styleName as String,
            splitId = splitId as String,
            splitName = splitName as String,
            weeks = weeks
        )
        _selectedWeekIdx.value = 0
    }

    fun updateWodRequest(transform: (SharedWodRequest) -> SharedWodRequest) {
        val next = transform(_wodRequest.value)
        _wodRequest.value = next
        _defs.value?.let { refreshWod(next, it) }
    }

    fun regenerateWod() = updateWodRequest { it.copy(seed = it.seed + 1L) }

    fun updateWodBlock(
        blockIdx: Int,
        blockType: String,
        roundsTarget: Int?,
        timeCapSec: Int?
    ) {
        val sess = _wodSession.value ?: return
        val updatedBlocks = sess.blocks.mapIndexed { idx, blk ->
            if (idx != blockIdx) blk
            else blk.copy(blockType = blockType, roundsTarget = roundsTarget, timeCapSec = timeCapSec)
        }
        _wodSession.value = sess.copy(blocks = updatedBlocks)
    }

    fun updateWodItem(
        blockIdx: Int,
        itemIdx: Int,
        setCount: Int,
        reps: Int?,
        durationSec: Int?,
        restSec: Int
    ) {
        val sess = _wodSession.value ?: return
        val updatedBlocks = sess.blocks.mapIndexed { bIdx, blk ->
            if (bIdx != blockIdx) blk
            else blk.copy(
                items = blk.items.mapIndexed { iIdx, item ->
                    if (iIdx != itemIdx) item
                    else item.copy(
                        setCount = setCount.coerceAtLeast(1),
                        reps = reps,
                        durationSec = durationSec,
                        restSec = restSec.coerceAtLeast(0)
                    )
                }
            )
        }
        _wodSession.value = sess.copy(blocks = updatedBlocks)
    }

    fun swapWodItem(blockIdx: Int, itemIdx: Int, exercise: EngineExerciseDef) {
        val sess = _wodSession.value ?: return
        val updatedBlocks = sess.blocks.mapIndexed { bIdx, blk ->
            if (bIdx != blockIdx) blk
            else blk.copy(
                items = blk.items.mapIndexed { iIdx, item ->
                    if (iIdx != itemIdx) item
                    else item.copy(
                        exerciseId = exercise.id,
                        exerciseName = exercise.name,
                        trackingType = exercise.trackingType
                    )
                }
            )
        }
        _wodSession.value = sess.copy(blocks = updatedBlocks)
    }

    fun addWodExercise(blockIdx: Int, exercise: EngineExerciseDef) {
        val sess = _wodSession.value ?: return
        val updatedBlocks = sess.blocks.mapIndexed { bIdx, blk ->
            if (bIdx != blockIdx) blk
            else {
                val ref = blk.items.firstOrNull()
                val newSpec = GeneratedSetSpec(
                    exerciseId = exercise.id,
                    exerciseName = exercise.name,
                    trackingType = exercise.trackingType,
                    setCount = ref?.setCount ?: (blk.roundsTarget ?: 3),
                    reps = if (ref?.durationSec != null) null else (ref?.reps ?: 12),
                    durationSec = ref?.durationSec,
                    restSec = ref?.restSec ?: 30,
                    rir = ref?.rir ?: 2
                )
                blk.copy(items = blk.items + newSpec)
            }
        }
        _wodSession.value = sess.copy(blocks = updatedBlocks)
    }

    private fun refreshWod(req: SharedWodRequest, defs: EngineDefs) {
        val (sess, desc) = PlannerEngine.generateDailyWod(
            track = req.track,
            sessionMinutes = req.sessionMinutes,
            benchmarkId = req.benchmarkId,
            equipmentProfileId = req.equipmentProfileId,
            skillLevel = req.skillLevel,
            seed = req.seed,
            defs = defs,
            avoidJoints = req.avoidJoints
        )
        _wodSession.value = sess
        _wodDescription.value = desc
    }

    fun scheduleProgram(
        startIsoDate: String,
        replaceFuturePlanned: Boolean,
        onScheduled: (Int) -> Unit
    ) {
        val currentProgram = _program.value ?: return
        val entries = ProgramScheduler.computeSchedule(currentProgram, startIsoDate, _request.value.availableDays)
        if (entries.isEmpty()) return

        scope.launch {
            val (plateIncrement, maxesByExId) = loadPrescriptionConfig()
            val newSessions = mutableListOf<SharedSession>()
            val newBlocks = mutableListOf<SharedBlock>()
            val newSets = mutableListOf<SharedSet>()
            val runPlanId = "${currentProgram.styleId}|${currentProgram.styleName}|$startIsoDate"

            entries.forEach { entry ->
                val sessId = newId("sess")
                newSessions.add(
                    SharedSession(
                        id = sessId,
                        date = entry.isoDate,
                        title = entry.title,
                        source = "planner",
                        status = "planned",
                        planId = runPlanId
                    )
                )
                appendSessionBlocksAndSets(sessId, entry.session, plateIncrement, maxesByExId, newBlocks, newSets)
            }

            if (replaceFuturePlanned) {
                repo.deletePlannedSessionsFrom(startIsoDate)
            }
            repo.upsertSessions(newSessions)
            if (newBlocks.isNotEmpty()) repo.upsertBlocks(newBlocks)
            if (newSets.isNotEmpty()) repo.upsertSets(newSets)
            onScheduled(newSessions.size)
        }
    }

    fun launchGeneratedSession(
        genSession: GeneratedSession,
        title: String,
        source: String,
        isoDate: String = todayIsoDate(),
        onOpened: (String) -> Unit
    ) {
        scope.launch {
            val sessId = newId("sess")
            repo.upsertSession(
                SharedSession(
                    id = sessId,
                    date = isoDate,
                    title = title,
                    source = source,
                    status = "planned"
                )
            )
            val (plateIncrement, maxesByExId) = loadPrescriptionConfig()
            val newBlocks = mutableListOf<SharedBlock>()
            val newSets = mutableListOf<SharedSet>()
            appendSessionBlocksAndSets(sessId, genSession, plateIncrement, maxesByExId, newBlocks, newSets)
            if (newBlocks.isNotEmpty()) repo.upsertBlocks(newBlocks)
            if (newSets.isNotEmpty()) repo.upsertSets(newSets)
            onOpened(sessId)
        }
    }

    private suspend fun loadPrescriptionConfig(): Pair<Double, Map<String, Double>> {
        val trainingDefaults = repo.getSetting("training_defaults")?.let { raw ->
            runCatching { json.decodeFromString<TrainingDefaultsState>(raw) }.getOrNull()
        }
        val plateIncrement = (trainingDefaults?.plateIncrement ?: 5.0).let { if (it > 0.0) it else 5.0 }
        val maxesByExId = repo.getSetting("exercise_maxes")?.let { raw ->
            runCatching { json.decodeFromString<List<KnownMaxEntry>>(raw) }.getOrNull()
        }?.associate { it.exerciseId to it.e1rmLb } ?: emptyMap()
        return plateIncrement to maxesByExId
    }

    private fun appendSessionBlocksAndSets(
        sessId: String,
        genSession: GeneratedSession,
        plateIncrement: Double,
        maxesByExId: Map<String, Double>,
        outBlocks: MutableList<SharedBlock>,
        outSets: MutableList<SharedSet>
    ) {
        var setOrder = 0
        genSession.blocks.forEachIndexed { bIdx, blk ->
            val blkId = newId("blk")
            outBlocks.add(
                SharedBlock(
                    id = blkId,
                    sessionId = sessId,
                    orderIndex = bIdx,
                    blockType = blk.blockType,
                    title = blk.title,
                    timeCapSec = blk.timeCapSec,
                    roundsTarget = blk.roundsTarget
                )
            )
            val maxSets = blk.items.maxOfOrNull { it.setCount } ?: 1
            for (r in 0 until maxSets) {
                for (item in blk.items) {
                    if (r < item.setCount) {
                        val ramp = item.setRamps.getOrNull(r)
                        val effPct = ramp?.intensityPct ?: item.intensityPct
                        val effReps = ramp?.reps ?: item.reps
                        val effRir = ramp?.rir ?: item.rir
                        val isAmrap = ramp?.isAmrap ?: (item.isAmrap && r == item.setCount - 1)
                        val prescribedWeightKg = effPct?.let { pct ->
                            maxesByExId[item.exerciseId]?.takeIf { it > 0.0 }?.let { e1rmLb ->
                                val targetLb = round((e1rmLb * (pct / 100.0)) / plateIncrement) * plateIncrement
                                WorkoutLogic.displayToKg(targetLb, "lb")
                            }
                        }
                        outSets.add(
                            SharedSet(
                                id = newId("set"),
                                sessionId = sessId,
                                blockId = blkId,
                                exerciseId = item.exerciseId,
                                orderIndex = setOrder++,
                                setType = if (isAmrap) "amrap" else "working",
                                weightKg = prescribedWeightKg,
                                reps = effReps,
                                durationSec = item.durationSec,
                                rir = effRir.toDouble(),
                                restSec = item.restSec
                            )
                        )
                    }
                }
            }
        }
    }
}
