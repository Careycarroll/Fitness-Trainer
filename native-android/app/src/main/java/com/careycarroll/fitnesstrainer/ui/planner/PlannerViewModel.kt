package com.careycarroll.fitnesstrainer.ui.planner

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import com.careycarroll.fitnesstrainer.data.db.LoggedSetEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutBlockEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutSessionEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.engine.BenchmarkDef
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.engine.EquipmentProfileDef
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.engine.GeneratedBlock
import com.careycarroll.fitnesstrainer.engine.GeneratedProgram
import com.careycarroll.fitnesstrainer.engine.GeneratedSession
import com.careycarroll.fitnesstrainer.engine.GeneratedSetSpec
import com.careycarroll.fitnesstrainer.engine.GeneratedWeek
import com.careycarroll.fitnesstrainer.engine.StaticProgramDef
import com.careycarroll.fitnesstrainer.engine.PlanRequest
import com.careycarroll.fitnesstrainer.engine.PlannerEngine
import com.careycarroll.fitnesstrainer.engine.loadFromAssets
import com.careycarroll.fitnesstrainer.engine.StyleDef
import com.careycarroll.fitnesstrainer.ui.secondary.KnownMaxEntry
import com.careycarroll.fitnesstrainer.ui.secondary.PlannerDefaultsState
import com.careycarroll.fitnesstrainer.ui.secondary.TrainingDefaultsState
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.time.LocalDate
import java.util.UUID
import kotlin.math.round

data class ScheduledSessionPreview(
    val weekNumber: Int,
    val date: LocalDate,
    val session: GeneratedSession,
    val title: String
)

data class WodRequest(
    val track: String = "hiit",
    val sessionMinutes: Int = 30,
    val benchmarkId: String = "daily",
    val equipmentProfileId: String = "commercial-gym",
    val skillLevel: Int = 2,
    val seed: Long = LocalDate.now().toEpochDay()
)

class PlannerViewModel(application: Application) : AndroidViewModel(application) {
    private val db = AppDatabase.getInstance(application)
    private val loggerDao = db.workoutLoggerDao()

    private val _defs = MutableStateFlow<EngineDefs?>(null)
    val defs: StateFlow<EngineDefs?> = _defs.asStateFlow()

    private val _request = MutableStateFlow(PlanRequest())
    val request: StateFlow<PlanRequest> = _request.asStateFlow()

    private val _program = MutableStateFlow<GeneratedProgram?>(null)
    val program: StateFlow<GeneratedProgram?> = _program.asStateFlow()

    private val _selectedWeekIdx = MutableStateFlow(0)
    val selectedWeekIdx: StateFlow<Int> = _selectedWeekIdx.asStateFlow()

    private val _wodRequest = MutableStateFlow(
        WodRequest(
            seed = LocalDate.now().toEpochDay()
        )
    )
    val wodRequest: StateFlow<WodRequest> = _wodRequest.asStateFlow()

    private val _wodSession = MutableStateFlow<GeneratedSession?>(null)
    val wodSession: StateFlow<GeneratedSession?> = _wodSession.asStateFlow()

    private val _wodDescription = MutableStateFlow("")
    val wodDescription: StateFlow<String> = _wodDescription.asStateFlow()

    init {
        viewModelScope.launch {
            val loaded = withContext(Dispatchers.IO) {
                EngineDefs.loadFromAssets(getApplication())
            }
            val json = Json { ignoreUnknownKeys = true }
            val savedDefaults = db.settingsDao().get("planner_defaults")?.let { raw ->
                runCatching { json.decodeFromString<PlannerDefaultsState>(raw) }.getOrNull()
            }
            val trainingDefaults = db.settingsDao().get("training_defaults")?.let { raw ->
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
            if (savedDefaults != null) {
                _wodRequest.value = _wodRequest.value.copy(skillLevel = savedDefaults.skillLevel)
            }
            _defs.value = loaded
            _program.value = PlannerEngine.generate(_request.value, loaded)
            refreshWod(_wodRequest.value, loaded)

            viewModelScope.launch {
                db.settingsDao().observe("planner_defaults").collect { raw ->
                    val pd = raw?.let { runCatching { json.decodeFromString<PlannerDefaultsState>(it) }.getOrNull() }
                        ?: return@collect
                    val days = pd.availableDays.takeIf { it.isNotEmpty() } ?: _request.value.availableDays
                    if (days != _request.value.availableDays) {
                        _request.value = _request.value.copy(availableDays = days)
                    }
                }
            }

            var firstDbEmission = true
            db.profileDao().observeAll().collect { dbProfiles ->
                if (dbProfiles.isEmpty()) return@collect
                val mapped = dbProfiles.map { p ->
                    val tokens = runCatching { json.decodeFromString<List<String>>(p.tokensJson) }
                        .getOrDefault(emptyList())
                    EquipmentProfileDef(id = p.id, name = p.name, available = tokens)
                }
                val activeId = dbProfiles.firstOrNull { it.isActive == 1 }?.id ?: mapped.first().id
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

    fun updateWodRequest(transform: (WodRequest) -> WodRequest) {
        val next = transform(_wodRequest.value)
        _wodRequest.value = next
        _defs.value?.let { refreshWod(next, it) }
    }

    fun regenerateWod() {
        updateWodRequest { it.copy(seed = it.seed + 1L) }
    }

    fun updateWodBlock(
        blockIdx: Int,
        blockType: String,
        roundsTarget: Int?,
        timeCapSec: Int?
    ) {
        val sess = _wodSession.value ?: return
        val updatedBlocks = sess.blocks.mapIndexed { idx, blk ->
            if (idx != blockIdx) blk
            else blk.copy(
                blockType = blockType,
                roundsTarget = roundsTarget,
                timeCapSec = timeCapSec
            )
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

    private fun refreshWod(req: WodRequest, defs: EngineDefs) {
        val (sess, desc) = PlannerEngine.generateDailyWod(
            track = req.track,
            sessionMinutes = req.sessionMinutes,
            benchmarkId = req.benchmarkId,
            equipmentProfileId = req.equipmentProfileId,
            skillLevel = req.skillLevel,
            seed = req.seed,
            defs = defs
        )
        _wodSession.value = sess
        _wodDescription.value = desc
    }

    val styles: List<StyleDef> get() = _defs.value?.styles ?: emptyList()
    val profiles: List<EquipmentProfileDef> get() = _defs.value?.equipmentProfiles ?: emptyList()
    val benchmarks: List<BenchmarkDef> get() = _defs.value?.benchmarks ?: emptyList()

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
        val sessions = baseSessions as List<GeneratedSession>
        val weeks = (1..4).map { wk ->
            val isDeload = wk == 4
            val adjusted = if (!isDeload) sessions else sessions.map { s ->
                s.copy(blocks = s.blocks.map { b ->
                    b.copy(items = b.items.map { it.copy(setCount = (it.setCount / 2).coerceAtLeast(1), rir = 4) })
                })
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

    fun launchGeneratedSession(
        genSession: GeneratedSession,
        title: String,
        source: String,
        date: LocalDate = LocalDate.now(),
        onOpened: (String) -> Unit
    ) {
        viewModelScope.launch {
            val sessId = "sess_${UUID.randomUUID()}"
            loggerDao.upsertSession(
                WorkoutSessionEntity(
                    id = sessId,
                    date = date.toString(),
                    title = title,
                    source = source,
                    status = "planned"
                )
            )
            val (plateIncrement, maxesByExId) = loadPrescriptionConfig()
            val newBlocks = mutableListOf<WorkoutBlockEntity>()
            val newSets = mutableListOf<LoggedSetEntity>()
            appendSessionBlocksAndSets(sessId, genSession, plateIncrement, maxesByExId, newBlocks, newSets)
            if (newBlocks.isNotEmpty()) loggerDao.upsertBlocks(newBlocks)
            if (newSets.isNotEmpty()) loggerDao.upsertSets(newSets)
            onOpened(sessId)
        }
    }

    fun scheduleProgram(
        startDate: LocalDate,
        replaceFuturePlanned: Boolean,
        onScheduled: (Int) -> Unit
    ) {
        val currentProgram = _program.value ?: return
        val entries = computeProgramSchedule(currentProgram, startDate, _request.value.availableDays)
        if (entries.isEmpty()) return

        viewModelScope.launch {
            val (plateIncrement, maxesByExId) = loadPrescriptionConfig()
            val newSessions = mutableListOf<WorkoutSessionEntity>()
            val newBlocks = mutableListOf<WorkoutBlockEntity>()
            val newSets = mutableListOf<LoggedSetEntity>()

            val runPlanId = "${currentProgram.styleId}|${currentProgram.styleName}|$startDate"
            entries.forEach { entry ->
                val sessId = "sess_${UUID.randomUUID()}"
                newSessions.add(
                    WorkoutSessionEntity(
                        id = sessId,
                        date = entry.date.toString(),
                        title = entry.title,
                        source = "planner",
                        status = "planned",
                        planId = runPlanId
                    )
                )
                appendSessionBlocksAndSets(sessId, entry.session, plateIncrement, maxesByExId, newBlocks, newSets)
            }

            withContext(Dispatchers.IO) {
                if (replaceFuturePlanned) {
                    loggerDao.deletePlannedSessionsFrom(startDate.toString())
                }
                loggerDao.upsertSessions(newSessions)
                if (newBlocks.isNotEmpty()) loggerDao.upsertBlocks(newBlocks)
                if (newSets.isNotEmpty()) loggerDao.upsertSets(newSets)
            }
            onScheduled(newSessions.size)
        }
    }

    private suspend fun loadPrescriptionConfig(): Pair<Double, Map<String, Double>> {
        val json = Json { ignoreUnknownKeys = true }
        val trainingDefaults = db.settingsDao().get("training_defaults")?.let { raw ->
            runCatching { json.decodeFromString<TrainingDefaultsState>(raw) }.getOrNull()
        }
        val plateIncrement = (trainingDefaults?.plateIncrement ?: 5.0).let { if (it > 0.0) it else 5.0 }
        val maxesByExId = db.settingsDao().get("exercise_maxes")?.let { raw ->
            runCatching { json.decodeFromString<List<KnownMaxEntry>>(raw) }.getOrNull()
        }?.associate { it.exerciseId to it.e1rmLb } ?: emptyMap()
        return plateIncrement to maxesByExId
    }

    private fun appendSessionBlocksAndSets(
        sessId: String,
        genSession: GeneratedSession,
        plateIncrement: Double,
        maxesByExId: Map<String, Double>,
        outBlocks: MutableList<WorkoutBlockEntity>,
        outSets: MutableList<LoggedSetEntity>
    ) {
        var setOrder = 0
        genSession.blocks.forEachIndexed { bIdx, blk ->
            val blkId = "blk_${UUID.randomUUID()}"
            outBlocks.add(
                WorkoutBlockEntity(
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
                        val prescribedWeightKg = item.intensityPct?.let { pct ->
                            maxesByExId[item.exerciseId]?.takeIf { it > 0.0 }?.let { e1rmLb ->
                                val targetLb = round((e1rmLb * (pct / 100.0)) / plateIncrement) * plateIncrement
                                WorkoutLogic.displayToKg(targetLb, "lb")
                            }
                        }
                        outSets.add(
                            LoggedSetEntity(
                                id = "set_${UUID.randomUUID()}",
                                sessionId = sessId,
                                blockId = blkId,
                                exerciseId = item.exerciseId,
                                orderIndex = setOrder++,
                                setType = "working",
                                weightKg = prescribedWeightKg,
                                reps = item.reps,
                                durationSec = item.durationSec,
                                rir = item.rir.toDouble(),
                                restSec = item.restSec
                            )
                        )
                    }
                }
            }
        }
    }

    companion object {
        fun dayOffsetsForSessionsPerWeek(count: Int): List<Int> = when (count) {
            1 -> listOf(0)
            2 -> listOf(0, 3)
            3 -> listOf(0, 2, 4)
            4 -> listOf(0, 1, 3, 4)
            5 -> listOf(0, 1, 2, 4, 5)
            6 -> listOf(0, 1, 2, 3, 4, 5)
            else -> (0 until count).toList()
        }

        fun computeProgramSchedule(
            program: GeneratedProgram,
            startDate: LocalDate,
            availableDays: List<String> = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun")
        ): List<ScheduledSessionPreview> {
            val allowedTokens = availableDays.map { it.lowercase() }.toSet()
                .ifEmpty { setOf("mon", "tue", "wed", "thu", "fri", "sat", "sun") }

            var overflowCursor = startDate
            return program.weeks.flatMapIndexed { weekIdx, week ->
                val n = week.sessions.size
                if (n == 0) return@flatMapIndexed emptyList()

                if (allowedTokens.size >= 7) {
                    val weekStart = startDate.plusWeeks(weekIdx.toLong())
                    val offsets = dayOffsetsForSessionsPerWeek(n)
                    return@flatMapIndexed week.sessions.mapIndexed { idx, sess ->
                        val offset = offsets.getOrElse(idx) { idx }
                        ScheduledSessionPreview(
                            weekNumber = week.week,
                            date = weekStart.plusDays(offset.toLong()),
                            session = sess,
                            title = "W${week.week} · ${sess.dayLabel}"
                        )
                    }
                }

                val weekStart = startDate.plusWeeks(weekIdx.toLong())
                val candidates = (0L..6L)
                    .map { weekStart.plusDays(it) }
                    .filter { it.dayOfWeek.name.take(3).lowercase() in allowedTokens }

                if (candidates.size >= n && !overflowCursor.isAfter(weekStart)) {
                    val pickedDates = if (n == 1) {
                        listOf(candidates.first())
                    } else {
                        (0 until n).map { i ->
                            candidates[(i * (candidates.size - 1)) / (n - 1)]
                        }
                    }
                    overflowCursor = pickedDates.last().plusDays(1)
                    week.sessions.mapIndexed { idx, sess ->
                        ScheduledSessionPreview(
                            weekNumber = week.week,
                            date = pickedDates[idx],
                            session = sess,
                            title = "W${week.week} · ${sess.dayLabel}"
                        )
                    }
                } else {
                    if (overflowCursor.isBefore(weekStart)) overflowCursor = weekStart
                    week.sessions.map { sess ->
                        while (overflowCursor.dayOfWeek.name.take(3).lowercase() !in allowedTokens) {
                            overflowCursor = overflowCursor.plusDays(1)
                        }
                        val assigned = overflowCursor
                        overflowCursor = overflowCursor.plusDays(1)
                        ScheduledSessionPreview(
                            weekNumber = week.week,
                            date = assigned,
                            session = sess,
                            title = "W${week.week} · ${sess.dayLabel}"
                        )
                    }
                }
            }
        }
    }

    fun launchBenchmark(benchmark: BenchmarkDef, onOpened: (String) -> Unit) {
        val d = _defs.value ?: return
        val sess = PlannerEngine.expandBenchmark(benchmark, d)
        launchGeneratedSession(sess, benchmark.name, "benchmark", LocalDate.now(), onOpened)
    }
}
