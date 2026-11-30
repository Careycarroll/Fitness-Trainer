package com.careycarroll.fitnesstrainer.ui.planner

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import com.careycarroll.fitnesstrainer.data.db.LoggedSetEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutBlockEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutSessionEntity
import com.careycarroll.fitnesstrainer.engine.BenchmarkDef
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.engine.EquipmentProfileDef
import com.careycarroll.fitnesstrainer.engine.GeneratedProgram
import com.careycarroll.fitnesstrainer.engine.GeneratedSession
import com.careycarroll.fitnesstrainer.engine.PlanRequest
import com.careycarroll.fitnesstrainer.engine.PlannerEngine
import com.careycarroll.fitnesstrainer.engine.StyleDef
import com.careycarroll.fitnesstrainer.ui.secondary.PlannerDefaultsState
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.time.LocalDate
import java.util.UUID

data class WodRequest(
    val track: String = "hiit",
    val sessionMinutes: Int = 30,
    val benchmarkId: String = "daily",
    val equipmentProfileId: String = "commercial-gym",
    val skillLevel: Int = 2,
    val seed: Long = 1337L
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
            val savedDefaults = db.settingsDao().get("planner_defaults")?.let { raw ->
                runCatching { Json { ignoreUnknownKeys = true }.decodeFromString<PlannerDefaultsState>(raw) }.getOrNull()
            }
            if (savedDefaults != null) {
                _request.value = _request.value.copy(
                    styleId = savedDefaults.styleId,
                    splitId = savedDefaults.splitId,
                    daysPerWeek = savedDefaults.daysPerWeek,
                    blockWeeks = savedDefaults.blockWeeks,
                    skillLevel = savedDefaults.skillLevel
                )
                _wodRequest.value = _wodRequest.value.copy(skillLevel = savedDefaults.skillLevel)
            }
            _defs.value = loaded
            _program.value = PlannerEngine.generate(_request.value, loaded)
            refreshWod(_wodRequest.value, loaded)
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
            val newBlocks = mutableListOf<WorkoutBlockEntity>()
            val newSets = mutableListOf<LoggedSetEntity>()
            var setOrder = 0
            genSession.blocks.forEachIndexed { bIdx, blk ->
                val blkId = "blk_${UUID.randomUUID()}"
                newBlocks.add(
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
                            newSets.add(
                                LoggedSetEntity(
                                    id = "set_${UUID.randomUUID()}",
                                    sessionId = sessId,
                                    blockId = blkId,
                                    exerciseId = item.exerciseId,
                                    orderIndex = setOrder++,
                                    setType = "working",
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
            if (newBlocks.isNotEmpty()) loggerDao.upsertBlocks(newBlocks)
            if (newSets.isNotEmpty()) loggerDao.upsertSets(newSets)
            onOpened(sessId)
        }
    }

    fun launchBenchmark(benchmark: BenchmarkDef, onOpened: (String) -> Unit) {
        val d = _defs.value ?: return
        val sess = PlannerEngine.expandBenchmark(benchmark, d)
        launchGeneratedSession(sess, benchmark.name, "benchmark", LocalDate.now(), onOpened)
    }
}
