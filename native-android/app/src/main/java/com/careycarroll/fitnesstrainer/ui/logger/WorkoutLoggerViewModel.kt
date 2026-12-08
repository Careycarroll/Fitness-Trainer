package com.careycarroll.fitnesstrainer.ui.logger

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.data.db.LoggedSetEntity
import com.careycarroll.fitnesstrainer.data.db.PriorSetRow
import com.careycarroll.fitnesstrainer.data.db.WorkoutBlockEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutSessionEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutTemplateEntity
import com.careycarroll.fitnesstrainer.domain.TrainingDefaultsState
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.timer.RestTimerService
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.time.Instant
import java.util.UUID
import kotlin.math.max
import kotlin.math.roundToInt

@Serializable
data class TemplateSetSpec(
    val exerciseId: String,
    val setType: String = "working",
    val weightKg: Double? = null,
    val reps: Int? = 8,
    val durationSec: Int? = null,
    val restSec: Int? = 90
)

@Serializable
data class TemplateBlockSpec(
    val blockType: String = "straight",
    val title: String? = null,
    val exercises: List<TemplateSetSpec> = emptyList()
)

@Serializable
data class TemplatePayload(
    val blocks: List<TemplateBlockSpec> = emptyList()
)

data class ActiveExerciseKey(val blockId: String, val exerciseId: String)

enum class ExerciseSubTab { TRACK, HISTORY, INFO }

enum class LoggerLayoutMode(val label: String) {
    FOCUS("Focus"),
    LIST("List"),
    CARD("Card"),
    TIMER("Timer")
}

data class WodTimerState(
    val blockId: String? = null,
    val running: Boolean = false,
    val accumulatedSec: Int = 0,
    val startedMs: Long = 0L,
    val amrapRounds: Int = 0,
    val prepRemainingSec: Int = 0,
    val prepEndMs: Long = 0L
)

@OptIn(ExperimentalCoroutinesApi::class)
class WorkoutLoggerViewModel(application: Application) : AndroidViewModel(application) {
    private val db = AppDatabase.getInstance(application)
    private val loggerDao = db.workoutLoggerDao()
    private val exerciseDao = db.exerciseDao()
    private val templateDao = db.templateDao()
    private val json = Json { ignoreUnknownKeys = true }

    private val _sessionId = MutableStateFlow<String?>(null)
    val sessionId: StateFlow<String?> = _sessionId.asStateFlow()

    private val _activeExercise = MutableStateFlow<ActiveExerciseKey?>(null)
    val activeExercise: StateFlow<ActiveExerciseKey?> = _activeExercise.asStateFlow()

    private val _subTab = MutableStateFlow(ExerciseSubTab.TRACK)
    val subTab: StateFlow<ExerciseSubTab> = _subTab.asStateFlow()

    private val _focusedSetId = MutableStateFlow<String?>(null)
    val focusedSetId: StateFlow<String?> = _focusedSetId.asStateFlow()

    private val _layoutMode = MutableStateFlow(LoggerLayoutMode.FOCUS)
    val layoutMode: StateFlow<LoggerLayoutMode> = _layoutMode.asStateFlow()

    private val _editOrder = MutableStateFlow(false)
    val editOrder: StateFlow<Boolean> = _editOrder.asStateFlow()

    private val _selectedBlockIds = MutableStateFlow<Set<String>>(emptySet())
    val selectedBlockIds: StateFlow<Set<String>> = _selectedBlockIds.asStateFlow()

    private val _statusMsg = MutableStateFlow<String?>(null)
    val statusMsg: StateFlow<String?> = _statusMsg.asStateFlow()

    private val _unit = MutableStateFlow("lb")
    val unit: StateFlow<String> = _unit.asStateFlow()

    private val _wodTimer = MutableStateFlow(WodTimerState())
    val wodTimer: StateFlow<WodTimerState> = _wodTimer.asStateFlow()

    private val _wodElapsedSec = MutableStateFlow(0)
    val wodElapsedSec: StateFlow<Int> = _wodElapsedSec.asStateFlow()

    private val _priorSets = MutableStateFlow<List<PriorSetRow>>(emptyList())
    val priorSets: StateFlow<List<PriorSetRow>> = _priorSets.asStateFlow()

    private val _instructions = MutableStateFlow<List<String>>(emptyList())
    val instructions: StateFlow<List<String>> = _instructions.asStateFlow()

    private val _editingTemplateId = MutableStateFlow<String?>(null)
    val editingTemplateId: StateFlow<String?> = _editingTemplateId.asStateFlow()

    private var instructionsCache: Map<String, List<String>>? = null

    val session: StateFlow<WorkoutSessionEntity?> = _sessionId.flatMapLatest { sid ->
        if (sid == null) flowOf(null) else loggerDao.observeSession(sid)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), null)

    val blocks: StateFlow<List<WorkoutBlockEntity>> = _sessionId.flatMapLatest { sid ->
        if (sid == null) flowOf(emptyList()) else loggerDao.observeBlocks(sid)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val sets: StateFlow<List<LoggedSetEntity>> = _sessionId.flatMapLatest { sid ->
        if (sid == null) flowOf(emptyList()) else loggerDao.observeSets(sid)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val allExercises: StateFlow<List<ExerciseEntity>> = exerciseDao.observeAll()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val exerciseMap: StateFlow<Map<String, ExerciseEntity>> = combine(allExercises) { arr ->
        arr[0].associateBy { it.id }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyMap())

    init {
        viewModelScope.launch {
            val savedLayout = db.settingsDao().get("logger_layout_mode")
            if (savedLayout != null) {
                runCatching { LoggerLayoutMode.valueOf(savedLayout) }.getOrNull()?.let {
                    _layoutMode.value = it
                }
            }
        }
        viewModelScope.launch {
            var lastWodBlockId: String? = null
            var lastWodPhase: String? = null
            var lastWodRound: Int? = null
            var lastWodMovement: String? = null
            var lastWodCompleted = false
            var lastCueSecond = -1
            var lastPrepSpoken = -1
            var hadPrep = false
            while (true) {
                val wt = _wodTimer.value
                if (wt.running && wt.blockId != null && wt.prepEndMs > 0L) {
                    val prepRem = ((wt.prepEndMs - System.currentTimeMillis() + 999L) / 1000L).toInt().coerceAtLeast(0)
                    if (prepRem > 0) {
                        hadPrep = true
                        if (prepRem != wt.prepRemainingSec) {
                            _wodTimer.value = wt.copy(prepRemainingSec = prepRem)
                        }
                        if (prepRem != lastPrepSpoken) {
                            lastPrepSpoken = prepRem
                            val firstExId = sets.value.firstOrNull {
                                it.blockId == wt.blockId && it.setType != "warmup" && it.parentSetId == null
                            }?.exerciseId
                            val firstMove = firstExId?.let { exerciseMap.value[it]?.name ?: it }
                            if (prepRem == 5 || (prepRem > 5 && prepRem % 5 == 0)) {
                                val phrase = firstMove ?: "Get ready"
                                RestTimerService.speakCue(getApplication(), phrase, buzz = true, flush = true)
                            } else if (prepRem in 1..3) {
                                RestTimerService.speakCue(getApplication(), prepRem.toString(), buzz = true, flush = true)
                            }
                        }
                        delay(100L)
                        continue
                    } else {
                        lastPrepSpoken = -1
                        _wodTimer.value = wt.copy(prepRemainingSec = 0, prepEndMs = 0L, startedMs = System.currentTimeMillis())
                    }
                }
                val curWt = _wodTimer.value
                val elapsed = if (curWt.running) {
                    curWt.accumulatedSec + ((System.currentTimeMillis() - curWt.startedMs) / 1000L).toInt().coerceAtLeast(0)
                } else {
                    curWt.accumulatedSec
                }
                _wodElapsedSec.value = elapsed

                if (curWt.running && curWt.blockId != null) {
                    val blk = blocks.value.find { it.id == curWt.blockId }
                    if (blk != null && blk.blockType in WorkoutLogic.COND_BLOCK_TYPES) {
                        val blkSets = sets.value.filter { it.blockId == blk.id && it.setType != "warmup" && it.parentSetId == null }
                        val byEx = blkSets.groupBy { it.exerciseId }.values.toList()
                        val exMap = exerciseMap.value
                        val maxLen = byEx.maxOfOrNull { it.size } ?: 0
                        val roundLabels = buildList {
                            for (r in 0 until maxLen) {
                                for (list in byEx) {
                                    val st = list.getOrNull(r) ?: continue
                                    add(exMap[st.exerciseId]?.name ?: st.exerciseId)
                                }
                            }
                        }
                        val movements = byEx.mapNotNull { list ->
                            val st = list.firstOrNull() ?: return@mapNotNull null
                            exMap[st.exerciseId]?.name ?: st.exerciseId
                        }
                        val firstTimed = blkSets.firstOrNull { it.durationSec != null && it.durationSec > 0 }
                        val wst = WorkoutLogic.computeConditioningState(
                            mode = blk.blockType,
                            elapsedSec = elapsed,
                            roundsTarget = blk.roundsTarget,
                            timeCapSec = blk.timeCapSec,
                            movements = movements,
                            roundLabels = roundLabels,
                            intervalWorkSec = firstTimed?.durationSec,
                            intervalRestSec = firstTimed?.restSec ?: 0
                        )
                        if (curWt.blockId != lastWodBlockId) {
                            lastWodBlockId = curWt.blockId
                            lastWodPhase = wst.phase
                            lastWodRound = wst.currentRound
                            lastWodMovement = wst.currentMovement
                            lastWodCompleted = wst.completed
                            lastCueSecond = elapsed
                            val startCue = if (hadPrep) "Begin" else "Begin. ${wst.currentMovement}"
                            hadPrep = false
                            RestTimerService.speakCue(
                                getApplication(),
                                startCue,
                                buzz = true,
                                flush = true
                            )
                        } else {
                            if (wst.completed && !lastWodCompleted) {
                                lastWodCompleted = true
                                RestTimerService.speakCue(getApplication(), "Workout complete", buzz = true, flush = true)
                            } else if (!wst.completed && wst.phase != lastWodPhase) {
                                lastWodPhase = wst.phase
                                lastWodRound = wst.currentRound
                                lastWodMovement = wst.currentMovement
                                val cue = if (wst.phase == "rest") {
                                    if (wst.nextMovement == "Finished") "Rest" else "Rest. Next: ${wst.nextMovement}"
                                } else {
                                    wst.currentMovement
                                }
                                RestTimerService.speakCue(getApplication(), cue, buzz = true, flush = true)
                            } else if (!wst.completed && wst.currentRound != null && wst.currentRound != lastWodRound && wst.phase == "work") {
                                lastWodRound = wst.currentRound
                                lastWodMovement = wst.currentMovement
                                RestTimerService.speakCue(
                                    getApplication(),
                                    "Round ${wst.currentRound}. ${wst.currentMovement}",
                                    buzz = true,
                                    flush = true
                                )
                            } else if (!wst.completed && wst.currentMovement != lastWodMovement) {
                                lastWodMovement = wst.currentMovement
                                RestTimerService.speakCue(getApplication(), wst.currentMovement, buzz = true, flush = true)
                            }

                            val pRem = wst.phaseRemaining
                            if (!wst.completed && pRem != null && elapsed != lastCueSecond) {
                                lastCueSecond = elapsed
                                if (wst.phase == "rest") {
                                    if (pRem == 5 && wst.nextMovement != "Finished") {
                                        RestTimerService.speakCue(getApplication(), "${wst.nextMovement} in 5", buzz = true, flush = false)
                                    } else if (pRem in 1..4) {
                                        RestTimerService.speakCue(getApplication(), pRem.toString(), buzz = true, flush = false)
                                    }
                                } else if (wst.phase == "work") {
                                    if (pRem == 10) {
                                        RestTimerService.speakCue(getApplication(), "10 seconds", buzz = false, flush = false)
                                    } else if (pRem in 1..3) {
                                        // Beeps only for 3-2-1 so we never cut off an active phrase
                                        RestTimerService.speakCue(getApplication(), "", buzz = true, flush = false)
                                    }
                                }
                            }
                        }
                    }
                } else {
                    lastWodBlockId = null
                    lastWodPhase = null
                    lastWodRound = null
                    lastWodMovement = null
                    lastWodCompleted = false
                    lastCueSecond = -1
                }
                delay(250L)
            }
        }
    }

    fun openSession(sessionId: String) {
        _sessionId.value = sessionId
        _activeExercise.value = null
        _subTab.value = ExerciseSubTab.TRACK
        _focusedSetId.value = null
        _editOrder.value = false
        _selectedBlockIds.value = emptySet()
        _statusMsg.value = null

        viewModelScope.launch {
            val sess = loggerDao.getSession(sessionId) ?: return@launch
            if (sess.status == "in_progress") {
                val sessionBlocks = loggerDao.getBlocks(sessionId)
                val sessionSets = loggerDao.getSets(sessionId)
                val order = buildFocusOrderFor(sessionBlocks, sessionSets)
                val target = order.firstOrNull { step ->
                    sessionSets.any { it.id == step.setId && it.isComplete == 0 }
                } ?: order.firstOrNull()
                if (target != null && _sessionId.value == sessionId && _activeExercise.value == null) {
                    _activeExercise.value = ActiveExerciseKey(target.blockId, target.exerciseId)
                    _focusedSetId.value = target.setId
                    loadExerciseContext(target.exerciseId)
                }
            }
        }
    }

    fun closeSession() {
        val draftSid = if (_editingTemplateId.value != null) _sessionId.value else null
        _sessionId.value = null
        _activeExercise.value = null
        _editingTemplateId.value = null
        if (draftSid != null) {
            viewModelScope.launch { db.workoutDao().deleteSession(draftSid) }
        }
    }

    fun selectExercise(blockId: String, exerciseId: String) {
        _activeExercise.value = ActiveExerciseKey(blockId, exerciseId)
        _subTab.value = ExerciseSubTab.TRACK
        _focusedSetId.value = null
        _statusMsg.value = null
        loadExerciseContext(exerciseId)
    }

    fun backToOverview() {
        _activeExercise.value = null
        _statusMsg.value = null
    }

    fun setSubTab(tab: ExerciseSubTab) {
        _subTab.value = tab
    }

    fun setFocusedSet(setId: String?) {
        _focusedSetId.value = setId
    }

    fun setLayoutMode(mode: LoggerLayoutMode) {
        _layoutMode.value = mode
        viewModelScope.launch {
            db.settingsDao().set(
                com.careycarroll.fitnesstrainer.data.db.UserSettingEntity("logger_layout_mode", mode.name)
            )
        }
    }

    fun cycleLayoutMode() {
        val next = when (_layoutMode.value) {
            LoggerLayoutMode.FOCUS -> LoggerLayoutMode.LIST
            LoggerLayoutMode.LIST -> LoggerLayoutMode.CARD
            LoggerLayoutMode.CARD -> LoggerLayoutMode.TIMER
            LoggerLayoutMode.TIMER -> LoggerLayoutMode.FOCUS
        }
        setLayoutMode(next)
    }

    fun markSetAsWarmup(setId: String) {
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            val nextType = if (st.setType == "warmup") "working" else "warmup"
            loggerDao.upsertSet(st.copy(setType = nextType))
        }
    }

    fun markSetAsFailure(setId: String) {
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            val nextRir = if (st.rir == 0.0) 2.0 else 0.0
            loggerDao.upsertSet(st.copy(rir = nextRir))
            _statusMsg.value = if (nextRir == 0.0) "Marked set as taken to failure (0 RIR)." else "Cleared failure marker."
        }
    }

    private data class FocusStep(val blockId: String, val exerciseId: String, val setId: String)

    private fun buildFocusOrder(): List<FocusStep> = buildFocusOrderFor(blocks.value, sets.value)

    private fun buildFocusOrderFor(
        allBlocks: List<WorkoutBlockEntity>,
        allSets: List<LoggedSetEntity>
    ): List<FocusStep> {
        return buildList {
            for (blk in allBlocks) {
                val primary = allSets.filter { it.blockId == blk.id && it.parentSetId == null }
                val exIds = primary.map { it.exerciseId }.distinct()
                if (exIds.isEmpty()) continue
                if (WorkoutLogic.isGroupedBlockType(blk.blockType) && exIds.size > 1) {
                    val byEx = exIds.associateWith { eId -> primary.filter { it.exerciseId == eId } }
                    val maxSets = byEx.values.maxOfOrNull { it.size } ?: 0
                    for (r in 0 until maxSets) {
                        for (eId in exIds) {
                            val st = byEx[eId]?.getOrNull(r) ?: continue
                            add(FocusStep(blk.id, eId, st.id))
                        }
                    }
                } else {
                    for (eId in exIds) {
                        primary.filter { it.exerciseId == eId }.forEach { st ->
                            add(FocusStep(blk.id, eId, st.id))
                        }
                    }
                }
            }
        }
    }

    fun navigateFocusSet(delta: Int) {
        val order = buildFocusOrder()
        if (order.isEmpty()) return
        val curKey = _activeExercise.value
        val curSetId = _focusedSetId.value
        val curIdx = order.indexOfFirst { it.setId == curSetId }.takeIf { it >= 0 }
            ?: order.indexOfFirst { it.blockId == curKey?.blockId && it.exerciseId == curKey?.exerciseId }.takeIf { it >= 0 }
            ?: 0
        val nextIdx = (curIdx + delta).coerceIn(0, order.lastIndex)
        val target = order[nextIdx]
        if (curKey?.blockId != target.blockId || curKey.exerciseId != target.exerciseId) {
            _activeExercise.value = ActiveExerciseKey(target.blockId, target.exerciseId)
            loadExerciseContext(target.exerciseId)
        }
        _focusedSetId.value = target.setId
    }

    fun toggleEditOrder() {
        val next = !_editOrder.value
        _editOrder.value = next
        if (!next) _selectedBlockIds.value = emptySet()
    }

    fun toggleBlockSelection(blockId: String) {
        val cur = _selectedBlockIds.value.toMutableSet()
        if (!cur.add(blockId)) cur.remove(blockId)
        _selectedBlockIds.value = cur
    }

    fun clearBlockSelection() {
        _selectedBlockIds.value = emptySet()
    }

    private fun loadExerciseContext(exerciseId: String) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            _priorSets.value = loggerDao.getPriorSets(exerciseId, sid)
            _instructions.value = loadInstructionsFor(exerciseId)
        }
    }

    private suspend fun loadInstructionsFor(exerciseId: String): List<String> = withContext(Dispatchers.IO) {
        if (instructionsCache == null) {
            instructionsCache = runCatching {
                val raw = getApplication<Application>().assets.open("data/instructions.json")
                    .bufferedReader().use { it.readText() }
                val rootObj = json.parseToJsonElement(raw).jsonObject
                val entriesObj = rootObj["instructions"]?.jsonObject ?: rootObj
                entriesObj.mapValues { (_, v) ->
                    v.jsonObject["steps"]?.jsonArray?.map { it.jsonPrimitive.content } ?: emptyList()
                }
            }.getOrDefault(emptyMap())
        }
        instructionsCache?.get(exerciseId) ?: emptyList()
    }

    fun updateSessionTitle(title: String) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val s = loggerDao.getSession(sid) ?: return@launch
            loggerDao.upsertSession(s.copy(title = title.trim().ifEmpty { "Workout" }))
        }
    }

    fun updateSessionLocation(location: String) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val s = loggerDao.getSession(sid) ?: return@launch
            loggerDao.upsertSession(s.copy(location = location.trim().ifEmpty { null }))
        }
    }

    fun updateSessionNotes(notes: String) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val s = loggerDao.getSession(sid) ?: return@launch
            loggerDao.upsertSession(s.copy(notes = notes.trim().ifEmpty { null }))
        }
    }

    fun startOrFinishSession() {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val s = loggerDao.getSession(sid) ?: return@launch
            val now = Instant.now().toString()
            val updated = if (s.status == "planned") {
                s.copy(status = "in_progress", startedAt = s.startedAt ?: now)
            } else {
                s.copy(status = "completed", completedAt = now)
            }
            loggerDao.upsertSession(updated)
            if (updated.status == "completed") {
                val enabled = db.settingsDao().get("auto_backup_enabled")?.trim('"') == "true"
                val folderUri = db.settingsDao().get("auto_backup_folder_uri")?.trim('"')
                if (enabled && !folderUri.isNullOrEmpty()) {
                    val backedUp = runCatching {
                        com.careycarroll.fitnesstrainer.data.db.SqliteBackupHelper.exportDbToTreeUri(
                            getApplication(),
                            android.net.Uri.parse(folderUri),
                            db
                        )
                    }.isSuccess
                    _statusMsg.value = if (backedUp) "Workout finished & backed up!" else "Workout finished!"
                } else {
                    _statusMsg.value = "Workout finished!"
                }
            } else {
                _statusMsg.value = "Workout started!"
            }
        }
    }

    fun addExerciseToSession(exercise: ExerciseEntity, targetBlockId: String? = null) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val existingBlocks = loggerDao.getBlocks(sid)
            val blkId: String
            if (targetBlockId != null) {
                blkId = targetBlockId
                val blk = existingBlocks.find { it.id == targetBlockId }
                if (blk != null && blk.blockType == "straight") {
                    loggerDao.updateBlockType(blkId, "superset")
                }
            } else {
                blkId = "blk_${UUID.randomUUID()}"
                loggerDao.upsertBlock(
                    WorkoutBlockEntity(
                        id = blkId,
                        sessionId = sid,
                        orderIndex = existingBlocks.size,
                        blockType = "straight"
                    )
                )
            }

            val existingSets = sets.value.size
            val rest = exercise.userRestSec ?: exercise.defaultRestSec
            val isTime = exercise.trackingType == "time"
            val newSets = (0 until 3).map { idx ->
                LoggedSetEntity(
                    id = "set_${UUID.randomUUID()}",
                    sessionId = sid,
                    blockId = blkId,
                    exerciseId = exercise.id,
                    orderIndex = existingSets + idx,
                    setType = "working",
                    reps = if (isTime) null else 8,
                    durationSec = if (isTime) 45 else null,
                    restSec = rest
                )
            }
            loggerDao.upsertSets(newSets)
            if (targetBlockId != null) balanceGroupSetsInternal(sid, blkId)
            _statusMsg.value = "Added ${exercise.name}."
        }
    }

    fun groupSelectedBlocks(blockType: String) {
        val sid = _sessionId.value ?: return
        val selected = _selectedBlockIds.value
        if (selected.size < 2) return
        viewModelScope.launch {
            val ordered = loggerDao.getBlocks(sid).filter { it.id in selected }
            if (ordered.size < 2) return@launch
            val target = ordered.first()
            var nextOrd = loggerDao.getSetsForBlock(target.id).size
            for (i in 1 until ordered.size) {
                val src = ordered[i]
                val srcSets = loggerDao.getSetsForBlock(src.id)
                loggerDao.upsertSets(srcSets.map { it.copy(blockId = target.id, orderIndex = nextOrd++) })
                loggerDao.deleteBlock(src.id)
            }
            val defaultRounds = if (blockType in setOf("circuit", "tabata", "emom")) (target.roundsTarget ?: 3) else target.roundsTarget
            val defaultCap = if (blockType in setOf("amrap", "emom", "for_time")) (target.timeCapSec ?: 600) else target.timeCapSec
            loggerDao.upsertBlock(
                target.copy(
                    blockType = blockType,
                    roundsTarget = defaultRounds,
                    timeCapSec = defaultCap
                )
            )
            balanceGroupSetsInternal(sid, target.id)
            reindexBlocks(sid)
            _selectedBlockIds.value = emptySet()
            _statusMsg.value = "Grouped ${ordered.size} blocks as ${WorkoutLogic.blockLabel(blockType)}."
        }
    }

    fun changeBlockType(blockId: String, blockType: String) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            loggerDao.updateBlockType(blockId, blockType)
            balanceGroupSetsInternal(sid, blockId)
        }
    }

    fun updateBlockTitle(blockId: String, title: String) {
        val blk = blocks.value.find { it.id == blockId } ?: return
        viewModelScope.launch {
            loggerDao.upsertBlock(blk.copy(title = title.trim().ifEmpty { null }))
        }
    }

    fun updateGroupSettings(
        blockId: String,
        title: String,
        blockType: String,
        roundsTarget: Int?,
        timeCapSec: Int?
    ) {
        val sid = _sessionId.value ?: return
        val blk = blocks.value.find { it.id == blockId } ?: return
        viewModelScope.launch {
            loggerDao.upsertBlock(
                blk.copy(
                    title = title.trim().ifEmpty { null },
                    blockType = blockType,
                    roundsTarget = roundsTarget,
                    timeCapSec = timeCapSec
                )
            )
            if (blockType in WorkoutLogic.COND_BLOCK_TYPES && roundsTarget != null && roundsTarget > 0) {
                syncBlockSetsToRounds(sid, blockId, roundsTarget)
            }
            balanceGroupSetsInternal(sid, blockId)
        }
    }

    private suspend fun syncBlockSetsToRounds(sessionId: String, blockId: String, targetRounds: Int) {
        val blockSets = loggerDao.getSetsForBlock(blockId)
        val workingByEx = blockSets.filter { it.parentSetId == null && it.setType != "warmup" }.groupBy { it.exerciseId }
        var maxOrd = blockSets.maxOfOrNull { it.orderIndex } ?: 0
        val additions = mutableListOf<LoggedSetEntity>()

        for ((_, exSets) in workingByEx) {
            if (exSets.size < targetRounds) {
                val template = exSets.lastOrNull() ?: continue
                repeat(targetRounds - exSets.size) {
                    maxOrd += 1
                    additions.add(
                        template.copy(
                            id = "set_${UUID.randomUUID()}",
                            sessionId = sessionId,
                            orderIndex = maxOrd,
                            isComplete = 0,
                            completedAt = null,
                            isPr = 0,
                            notes = null
                        )
                    )
                }
            } else if (exSets.size > targetRounds) {
                val excess = exSets.size - targetRounds
                val removable = exSets.asReversed().filter { it.isComplete == 0 }.take(excess)
                for (st in removable) {
                    loggerDao.deleteSet(st.id)
                }
            }
        }
        if (additions.isNotEmpty()) loggerDao.upsertSets(additions)
    }

    fun unlinkExercise(blockId: String, exerciseId: String) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val allBlocks = loggerDao.getBlocks(sid)
            val blk = allBlocks.find { it.id == blockId } ?: return@launch
            val newBlockId = "blk_${UUID.randomUUID()}"
            loggerDao.upsertBlock(
                WorkoutBlockEntity(
                    id = newBlockId,
                    sessionId = sid,
                    orderIndex = blk.orderIndex + 1,
                    blockType = "straight"
                )
            )
            val blockSets = loggerDao.getSetsForBlock(blockId)
            val moved = blockSets.filter { it.exerciseId == exerciseId }.map { it.copy(blockId = newBlockId) }
            loggerDao.upsertSets(moved)
            val remaining = blockSets.filter { it.exerciseId != exerciseId }
            val remDistinct = remaining.map { it.exerciseId }.distinct().size
            if (remDistinct == 0) {
                loggerDao.deleteBlock(blockId)
            } else if (remDistinct == 1) {
                loggerDao.updateBlockType(blockId, "straight")
            }
            reindexBlocks(sid)
        }
    }

    fun moveBlock(blockId: String, dir: Int) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val list = loggerDao.getBlocks(sid).toMutableList()
            val idx = list.indexOfFirst { it.id == blockId }
            val next = idx + dir
            if (idx < 0 || next !in list.indices) return@launch
            val item = list.removeAt(idx)
            list.add(next, item)
            loggerDao.upsertBlocks(list.mapIndexed { i, b -> b.copy(orderIndex = i) })
        }
    }

    fun moveExerciseInBlock(blockId: String, exerciseId: String, dir: Int) {
        val blkSets = sets.value.filter { it.blockId == blockId }
        val grouped = blkSets.groupBy { it.exerciseId }.entries.toMutableList()
        val idx = grouped.indexOfFirst { it.key == exerciseId }
        val target = idx + dir
        if (idx < 0 || target !in grouped.indices) return
        val tmp = grouped[idx]
        grouped[idx] = grouped[target]
        grouped[target] = tmp
        viewModelScope.launch {
            var order = 0
            for ((_, exSets) in grouped) {
                for (st in exSets) {
                    loggerDao.upsertSet(st.copy(orderIndex = order++))
                }
            }
        }
    }

    private suspend fun reindexBlocks(sessionId: String) {
        val list = loggerDao.getBlocks(sessionId)
        loggerDao.upsertBlocks(list.mapIndexed { i, b -> b.copy(orderIndex = i) })
    }

    private suspend fun balanceGroupSetsInternal(sessionId: String, blockId: String) {
        val blockSets = loggerDao.getSetsForBlock(blockId)
        val workingByEx = blockSets.filter { it.parentSetId == null && it.setType != "warmup" }.groupBy { it.exerciseId }
        val counts = workingByEx.mapValues { it.value.size }
        val missing = WorkoutLogic.balanceGroupSetCounts(counts)
        if (missing.isEmpty()) return
        var maxOrd = blockSets.maxOfOrNull { it.orderIndex } ?: 0
        val additions = mutableListOf<LoggedSetEntity>()
        for ((exId, need) in missing) {
            val template = workingByEx[exId]?.lastOrNull() ?: continue
            repeat(need) {
                maxOrd += 1
                additions.add(
                    template.copy(
                        id = "set_${UUID.randomUUID()}",
                        sessionId = sessionId,
                        orderIndex = maxOrd,
                        isComplete = 0,
                        completedAt = null,
                        isPr = 0,
                        notes = null
                    )
                )
            }
        }
        if (additions.isNotEmpty()) loggerDao.upsertSets(additions)
    }

    fun saveAsTemplate(name: String, category: String = "custom") {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val curBlocks = loggerDao.getBlocks(sid)
            val curSets = sets.value
            val payload = TemplatePayload(
                blocks = curBlocks.mapNotNull { blk ->
                    val exList = curSets.filter { it.blockId == blk.id && it.parentSetId == null && it.setType != "warmup" }
                        .map { st ->
                            TemplateSetSpec(
                                exerciseId = st.exerciseId,
                                setType = st.setType,
                                reps = st.reps,
                                durationSec = st.durationSec,
                                restSec = st.restSec
                            )
                        }
                    if (exList.isEmpty()) null else TemplateBlockSpec(blk.blockType, blk.title, exList)
                }
            )
            val now = Instant.now().toString()
            templateDao.upsert(
                WorkoutTemplateEntity(
                    id = "tmpl_${UUID.randomUUID()}",
                    name = name.trim().ifEmpty { "Workout Template" },
                    category = category,
                    templateJson = json.encodeToString(payload),
                    lastUsedAt = now,
                    createdAt = now,
                    updatedAt = now
                )
            )
            _statusMsg.value = "Saved template \"$name\"."
        }
    }

    fun openTemplateForEditing(templateId: String) {
        _editingTemplateId.value = templateId
        createSessionFromTemplate(templateId, "template_draft") { sessId ->
            openSession(sessId)
        }
    }

    fun saveEditedTemplate() {
        val tmplId = _editingTemplateId.value ?: return
        val sid = _sessionId.value ?: return
        val curTitle = session.value?.title
        viewModelScope.launch {
            val existing = withContext(Dispatchers.IO) {
                db.openHelper.readableDatabase.query(
                    "SELECT name, category, created_at FROM workout_templates WHERE id = ? LIMIT 1",
                    arrayOf(tmplId)
                ).use { c ->
                    if (c.moveToFirst()) Triple(c.getString(0), c.getString(1), c.getString(2)) else null
                }
            }
            val curBlocks = loggerDao.getBlocks(sid)
            val curSets = sets.value
            val payload = TemplatePayload(
                blocks = curBlocks.mapNotNull { blk ->
                    val exList = curSets.filter { it.blockId == blk.id && it.parentSetId == null && it.setType != "warmup" }
                        .map { st ->
                            TemplateSetSpec(
                                exerciseId = st.exerciseId,
                                setType = st.setType,
                                weightKg = st.weightKg,
                                reps = st.reps,
                                durationSec = st.durationSec,
                                restSec = st.restSec
                            )
                        }
                    if (exList.isEmpty()) null else TemplateBlockSpec(blk.blockType, blk.title, exList)
                }
            )
            val now = Instant.now().toString()
            templateDao.upsert(
                WorkoutTemplateEntity(
                    id = tmplId,
                    name = (curTitle ?: existing?.first ?: "Workout Template").trim().ifEmpty { "Workout Template" },
                    category = existing?.second ?: "custom",
                    templateJson = json.encodeToString(payload),
                    lastUsedAt = now,
                    createdAt = existing?.third ?: now,
                    updatedAt = now
                )
            )
            _editingTemplateId.value = null
            _sessionId.value = null
            _activeExercise.value = null
            db.workoutDao().deleteSession(sid)
        }
    }

    fun createSessionFromTemplate(templateId: String, date: String, onCreated: (String) -> Unit) {
        viewModelScope.launch {
            val tmpl = templateDao.observeAll().let {
                withContext(Dispatchers.IO) {
                    db.openHelper.readableDatabase.query(
                        "SELECT id, name, template_json FROM workout_templates WHERE id = ? LIMIT 1",
                        arrayOf(templateId)
                    ).use { c ->
                        if (c.moveToFirst()) Triple(c.getString(0), c.getString(1), c.getString(2)) else null
                    }
                }
            } ?: return@launch

            val payload = runCatching { json.decodeFromString<TemplatePayload>(tmpl.third) }.getOrDefault(TemplatePayload())
            val sessId = "sess_${UUID.randomUUID()}"
            loggerDao.upsertSession(
                WorkoutSessionEntity(
                    id = sessId,
                    date = date,
                    title = tmpl.second,
                    source = "template",
                    templateId = templateId,
                    status = "planned"
                )
            )
            var setOrder = 0
            val newBlocks = mutableListOf<WorkoutBlockEntity>()
            val newSets = mutableListOf<LoggedSetEntity>()
            payload.blocks.forEachIndexed { bIdx, bSpec ->
                val blkId = "blk_${UUID.randomUUID()}"
                newBlocks.add(WorkoutBlockEntity(blkId, sessId, bIdx, bSpec.blockType, bSpec.title))
                bSpec.exercises.forEach { sSpec ->
                    newSets.add(
                        LoggedSetEntity(
                            id = "set_${UUID.randomUUID()}",
                            sessionId = sessId,
                            blockId = blkId,
                            exerciseId = sSpec.exerciseId,
                            orderIndex = setOrder++,
                            setType = sSpec.setType,
                            weightKg = sSpec.weightKg,
                            reps = sSpec.reps,
                            durationSec = sSpec.durationSec,
                            restSec = sSpec.restSec ?: 90
                        )
                    )
                }
            }
            if (newBlocks.isNotEmpty()) loggerDao.upsertBlocks(newBlocks)
            if (newSets.isNotEmpty()) loggerDao.upsertSets(newSets)
            onCreated(sessId)
        }
    }

    fun updateSetWeightDisplay(setId: String, displayWeight: Double?) {
        val u = _unit.value
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            loggerDao.upsertSet(st.copy(weightKg = WorkoutLogic.displayToKg(displayWeight, u)))
        }
    }

    fun updateSetReps(setId: String, reps: Int?) {
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            loggerDao.upsertSet(st.copy(reps = reps?.coerceAtLeast(0)))
        }
    }

    fun updateSetDuration(setId: String, durationSec: Int?) {
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            loggerDao.upsertSet(st.copy(durationSec = durationSec?.coerceAtLeast(0)))
        }
    }

    fun updateSetRir(setId: String, rir: Double?) {
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            loggerDao.upsertSet(st.copy(rir = rir))
        }
    }

    fun updateSetNote(setId: String, note: String) {
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            loggerDao.upsertSet(st.copy(notes = note.trim().ifEmpty { null }))
        }
    }

    fun stepSet(setId: String, field: String, delta: Double) {
        val u = _unit.value
        _focusedSetId.value = setId
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            val updated = when (field) {
                "weightKg" -> {
                    val cur = WorkoutLogic.kgToDisplay(st.weightKg, u)
                    val next = max(0.0, ((cur + delta) * 100.0).roundToInt() / 100.0)
                    st.copy(weightKg = WorkoutLogic.displayToKg(next, u))
                }
                "reps" -> st.copy(reps = max(0, (st.reps ?: 0) + delta.toInt()))
                "durationSec" -> st.copy(durationSec = max(0, (st.durationSec ?: 0) + delta.toInt()))
                else -> st
            }
            loggerDao.upsertSet(updated)
        }
    }

    fun toggleSetComplete(setId: String, checked: Boolean, placeholderWeightDisp: Double? = null, placeholderReps: Int? = null, placeholderDur: Int? = null) {
        val sid = _sessionId.value ?: return
        val u = _unit.value
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            var updated = st.copy(
                isComplete = if (checked) 1 else 0,
                completedAt = if (checked) Instant.now().toString() else null
            )
            if (checked) {
                if (updated.weightKg == null && placeholderWeightDisp != null && placeholderWeightDisp > 0) {
                    updated = updated.copy(weightKg = WorkoutLogic.displayToKg(placeholderWeightDisp, u))
                }
                if (updated.reps == null && placeholderReps != null && placeholderReps > 0) {
                    updated = updated.copy(reps = placeholderReps)
                }
                if (updated.durationSec == null && placeholderDur != null && placeholderDur > 0) {
                    updated = updated.copy(durationSec = placeholderDur)
                }
                val s = loggerDao.getSession(sid)
                if (s != null && s.status == "planned") {
                    loggerDao.upsertSession(s.copy(status = "in_progress", startedAt = s.startedAt ?: Instant.now().toString()))
                }
                val prior = _priorSets.value
                val bestPriorWt = prior.maxOfOrNull { it.weightKg ?: 0.0 } ?: 0.0
                val bestPrior1Rm = prior.maxOfOrNull { WorkoutLogic.estimate1RmKg(it.weightKg ?: 0.0, it.reps ?: 0) } ?: 0.0
                val wKg = updated.weightKg ?: 0.0
                val reps = updated.reps ?: 0
                val cur1Rm = WorkoutLogic.estimate1RmKg(wKg, reps)
                if (wKg > 0 && (wKg > bestPriorWt || (bestPrior1Rm > 0 && cur1Rm > bestPrior1Rm))) {
                    updated = updated.copy(isPr = 1)
                    val exName = exerciseMap.value[updated.exerciseId]?.name ?: updated.exerciseId
                    _statusMsg.value = "🏆 New PR on $exName! (Est. 1RM ~${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(cur1Rm, u))} $u)"
                }
                val blk = blocks.value.find { it.id == updated.blockId }
                if (blk == null || blk.blockType !in WorkoutLogic.COND_BLOCK_TYPES || (updated.restSec ?: 0) > 0) {
                    val exName = exerciseMap.value[updated.exerciseId]?.name ?: "Rest"
                    RestTimerService.start(getApplication(), updated.restSec ?: 90, "Rest ($exName)")
                }
            }
            loggerDao.upsertSet(updated)
            if (checked) {
                val order = buildFocusOrder()
                val curIdx = order.indexOfFirst { it.setId == updated.id }
                if (curIdx >= 0) {
                    val completedIds = sets.value.filter { it.isComplete == 1 }.map { it.id }.toSet() + updated.id
                    val nextStep = (1..order.size).firstNotNullOfOrNull { offset ->
                        val cand = order[(curIdx + offset) % order.size]
                        if (cand.setId !in completedIds) cand else null
                    }
                    if (nextStep != null) {
                        val curKey = _activeExercise.value
                        if (curKey?.blockId != nextStep.blockId || curKey.exerciseId != nextStep.exerciseId) {
                            _activeExercise.value = ActiveExerciseKey(nextStep.blockId, nextStep.exerciseId)
                            loadExerciseContext(nextStep.exerciseId)
                        }
                        _focusedSetId.value = nextStep.setId
                    }
                }
            }
        }
    }

    fun addSet(blockId: String, exerciseId: String) {
        val sid = _sessionId.value ?: return
        viewModelScope.launch {
            val blkSets = loggerDao.getSetsForBlock(blockId).filter { it.exerciseId == exerciseId }
            val prev = blkSets.lastOrNull()
            val maxOrd = sets.value.maxOfOrNull { it.orderIndex } ?: 0
            val ex = exerciseMap.value[exerciseId]
            loggerDao.upsertSet(
                LoggedSetEntity(
                    id = "set_${UUID.randomUUID()}",
                    sessionId = sid,
                    blockId = blockId,
                    exerciseId = exerciseId,
                    orderIndex = maxOrd + 1,
                    setType = "working",
                    weightKg = prev?.weightKg,
                    reps = prev?.reps ?: if (ex?.trackingType == "time") null else 8,
                    durationSec = prev?.durationSec ?: if (ex?.trackingType == "time") 45 else null,
                    restSec = prev?.restSec ?: ex?.userRestSec ?: ex?.defaultRestSec ?: 90
                )
            )
        }
    }

    private suspend fun insertChildSet(
        parentSetId: String,
        setType: String,
        weightKg: Double?,
        reps: Int?,
        restSec: Int
    ) {
        val sid = _sessionId.value ?: return
        val parent = loggerDao.getSet(parentSetId) ?: return
        val existingChildren = sets.value.count { it.parentSetId == parentSetId }
        loggerDao.upsertSet(
            LoggedSetEntity(
                id = "set_${UUID.randomUUID()}",
                sessionId = sid,
                blockId = parent.blockId,
                exerciseId = parent.exerciseId,
                orderIndex = parent.orderIndex + existingChildren + 1,
                setType = setType,
                parentSetId = parentSetId,
                dropIndex = existingChildren + 1,
                weightKg = weightKg,
                reps = reps,
                restSec = restSec
            )
        )
    }

    fun addDropSet(parentSetId: String) {
        val u = _unit.value
        viewModelScope.launch {
            val parent = loggerDao.getSet(parentSetId) ?: return@launch
            val td = db.settingsDao().get("training_defaults")?.let { raw ->
                runCatching { json.decodeFromString<TrainingDefaultsState>(raw) }.getOrNull()
            }
            val dropFrac = (100 - (td?.dropSetPct ?: 20).coerceIn(5, 50)) / 100.0
            val inc = (td?.plateIncrement ?: 5.0).let { if (it > 0.0) it else 5.0 }
            val dropWt = parent.weightKg?.let {
                val disp = WorkoutLogic.kgToDisplay(it, u) * dropFrac
                val rounded = (disp / inc).roundToInt() * inc
                WorkoutLogic.displayToKg(max(inc, rounded), u)
            }
            insertChildSet(
                parentSetId = parentSetId,
                setType = "drop",
                weightKg = dropWt,
                reps = parent.reps ?: 8,
                restSec = 0
            )
        }
    }

    fun addMyoRepSet(parentSetId: String, restSec: Int = 15) {
        viewModelScope.launch {
            val parent = loggerDao.getSet(parentSetId) ?: return@launch
            val miniReps = parent.reps?.let { ((it / 3.0).roundToInt()).coerceIn(3, 5) } ?: 4
            insertChildSet(
                parentSetId = parentSetId,
                setType = "myorep",
                weightKg = parent.weightKg,
                reps = miniReps,
                restSec = restSec
            )
        }
    }

    fun addRestPauseSet(parentSetId: String, restSec: Int = 20) {
        viewModelScope.launch {
            val parent = loggerDao.getSet(parentSetId) ?: return@launch
            insertChildSet(
                parentSetId = parentSetId,
                setType = "rest_pause",
                weightKg = parent.weightKg,
                reps = (parent.reps ?: 6).coerceAtMost(5),
                restSec = restSec
            )
        }
    }

    fun addClusterSet(parentSetId: String, restSec: Int = 15) {
        viewModelScope.launch {
            val parent = loggerDao.getSet(parentSetId) ?: return@launch
            insertChildSet(
                parentSetId = parentSetId,
                setType = "cluster",
                weightKg = parent.weightKg,
                reps = 2,
                restSec = restSec
            )
        }
    }

    fun toggleSetBackoff(setId: String) {
        viewModelScope.launch {
            val st = loggerDao.getSet(setId) ?: return@launch
            val isBack = st.setType == "backoff"
            loggerDao.upsertSet(st.copy(setType = if (isBack) "working" else "backoff", rir = if (isBack) 2.0 else 3.0))
        }
    }

    fun deleteSet(setId: String) {
        viewModelScope.launch {
            loggerDao.deleteSet(setId)
            if (_focusedSetId.value == setId) _focusedSetId.value = null
        }
    }

    fun updateExerciseRest(blockId: String, exerciseId: String, restSec: Int) {
        viewModelScope.launch {
            val blkSets = loggerDao.getSetsForBlock(blockId)
                .filter { it.exerciseId == exerciseId && it.setType != "drop" && it.setType != "myorep" }
                .map { it.copy(restSec = restSec) }
            if (blkSets.isNotEmpty()) loggerDao.upsertSets(blkSets)
            loggerDao.updateExerciseUserRest(exerciseId, restSec)
        }
    }

    fun fillWeightOnNextSet(blockId: String, exerciseId: String, weightDisp: Double) {
        val u = _unit.value
        viewModelScope.launch {
            val workSets = loggerDao.getSetsForBlock(blockId)
                .filter { it.exerciseId == exerciseId && it.setType != "warmup" && it.parentSetId == null }
            val target = workSets.firstOrNull { it.isComplete == 0 } ?: workSets.lastOrNull() ?: return@launch
            loggerDao.upsertSet(target.copy(weightKg = WorkoutLogic.displayToKg(weightDisp, u)))
            _focusedSetId.value = target.id
            _statusMsg.value = "Filled ${WorkoutLogic.formatNum(weightDisp)} $u on set."
        }
    }

    fun copyLastSession(blockId: String, exerciseId: String) {
        viewModelScope.launch {
            val priorWork = _priorSets.value.filter { it.setType != "warmup" }
            if (priorWork.isEmpty()) return@launch
            val firstDate = priorWork.first().date
            val lastDay = priorWork.takeWhile { it.date == firstDate }
            val workSets = loggerDao.getSetsForBlock(blockId)
                .filter { it.exerciseId == exerciseId && it.setType != "warmup" && it.parentSetId == null }
            val updates = workSets.mapIndexedNotNull { idx, ws ->
                val src = lastDay.getOrNull(idx) ?: lastDay.lastOrNull() ?: return@mapIndexedNotNull null
                ws.copy(
                    weightKg = src.weightKg ?: ws.weightKg,
                    reps = src.reps ?: ws.reps,
                    durationSec = src.durationSec ?: ws.durationSec,
                    rir = src.rir ?: ws.rir
                )
            }
            if (updates.isNotEmpty()) loggerDao.upsertSets(updates)
            _statusMsg.value = "Copied sets from $firstDate."
        }
    }

    fun addWarmupSets(blockId: String, exerciseId: String) {
        val sid = _sessionId.value ?: return
        val u = _unit.value
        viewModelScope.launch {
            val workSets = loggerDao.getSetsForBlock(blockId)
                .filter { it.exerciseId == exerciseId && it.setType != "warmup" && it.parentSetId == null }
            val topKg = workSets.firstOrNull { (it.weightKg ?: 0.0) > 0 }?.weightKg
                ?: WorkoutLogic.displayToKg(if (u == "kg") 60.0 else 135.0, u) ?: 60.0
            val barKg = WorkoutLogic.displayToKg(if (u == "kg") 20.0 else 45.0, u) ?: 20.0
            val warmups = listOf(barKg to 10, (topKg * 0.6) to 5, (topKg * 0.8) to 3).mapIndexed { idx, (w, r) ->
                LoggedSetEntity(
                    id = "set_${UUID.randomUUID()}",
                    sessionId = sid,
                    blockId = blockId,
                    exerciseId = exerciseId,
                    orderIndex = idx,
                    setType = "warmup",
                    weightKg = w,
                    reps = r,
                    restSec = 60
                )
            }
            loggerDao.upsertSets(warmups)
            _statusMsg.value = "Added 3 warm-up sets."
        }
    }

    fun swapExercise(blockId: String, oldExerciseId: String, newExercise: ExerciseEntity) {
        viewModelScope.launch {
            val updated = loggerDao.getSetsForBlock(blockId)
                .filter { it.exerciseId == oldExerciseId }
                .map { it.copy(exerciseId = newExercise.id) }
            if (updated.isNotEmpty()) loggerDao.upsertSets(updated)
            _activeExercise.value = ActiveExerciseKey(blockId, newExercise.id)
            loadExerciseContext(newExercise.id)
            _statusMsg.value = "Swapped to ${newExercise.name}."
        }
    }

    fun activateWodBlock(blockId: String) {
        _wodTimer.value = WodTimerState(blockId = blockId)
    }

    fun toggleWodTimer(blockId: String) {
        val cur = _wodTimer.value
        if (cur.blockId != blockId || (!cur.running && cur.accumulatedSec == 0 && cur.prepRemainingSec == 0)) {
            viewModelScope.launch {
                val td = withContext(Dispatchers.IO) {
                    db.settingsDao().get("training_defaults")?.let { raw ->
                        runCatching { json.decodeFromString<TrainingDefaultsState>(raw) }.getOrNull()
                    }
                }
                val prepSec = (td?.wodPrepSec ?: 5).coerceAtLeast(0)
                val now = System.currentTimeMillis()
                _wodTimer.value = if (prepSec > 0) {
                    WodTimerState(
                        blockId = blockId,
                        running = true,
                        prepRemainingSec = prepSec,
                        prepEndMs = now + prepSec * 1000L
                    )
                } else {
                    WodTimerState(blockId = blockId, running = true, startedMs = now)
                }
            }
        } else if (cur.running) {
            if (cur.prepEndMs > 0L) {
                val rem = ((cur.prepEndMs - System.currentTimeMillis() + 999L) / 1000L).toInt().coerceAtLeast(0)
                _wodTimer.value = cur.copy(running = false, prepRemainingSec = rem, prepEndMs = 0L)
            } else {
                val elapsed = cur.accumulatedSec + ((System.currentTimeMillis() - cur.startedMs) / 1000L).toInt().coerceAtLeast(0)
                _wodTimer.value = cur.copy(running = false, accumulatedSec = elapsed)
            }
        } else {
            val now = System.currentTimeMillis()
            if (cur.prepRemainingSec > 0) {
                _wodTimer.value = cur.copy(running = true, prepEndMs = now + cur.prepRemainingSec * 1000L)
            } else {
                _wodTimer.value = cur.copy(running = true, startedMs = now)
            }
        }
    }

    fun resetWodTimer() {
        val cur = _wodTimer.value
        _wodTimer.value = cur.copy(running = false, accumulatedSec = 0, startedMs = 0L, prepRemainingSec = 0, prepEndMs = 0L)
    }

    fun incrementAmrapRound() {
        _wodTimer.value = _wodTimer.value.copy(amrapRounds = _wodTimer.value.amrapRounds + 1)
    }

    fun saveWodScore(blockId: String) {
        val elapsed = _wodElapsedSec.value
        val rds = _wodTimer.value.amrapRounds.takeIf { it > 0 }
        viewModelScope.launch {
            loggerDao.updateBlockScore(blockId, elapsed, rds)
            _statusMsg.value = "Saved WOD score (${WorkoutLogic.formatClock(elapsed)})."
        }
    }

    fun updateWodTimeCap(blockId: String, minutes: Int) {
        viewModelScope.launch {
            loggerDao.updateBlockTimeCap(blockId, minutes.coerceIn(1, 120) * 60)
        }
    }

    fun updateWodRoundsTarget(blockId: String, rounds: Int) {
        viewModelScope.launch {
            loggerDao.updateBlockRoundsTarget(blockId, rounds.coerceIn(1, 99))
        }
    }
}
