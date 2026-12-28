package com.careycarroll.fitnesstrainer.ui.logger

import com.careycarroll.fitnesstrainer.audio.AudioCuePlayer
import com.careycarroll.fitnesstrainer.data.DataRepository
import com.careycarroll.fitnesstrainer.data.SharedBlock
import com.careycarroll.fitnesstrainer.data.SharedCompletedSetSummary
import com.careycarroll.fitnesstrainer.data.SharedSession
import com.careycarroll.fitnesstrainer.data.SharedSet
import com.careycarroll.fitnesstrainer.data.SharedTemplate
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.KnownMaxEntry
import com.careycarroll.fitnesstrainer.domain.TrainingDefaultsState
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.domain.nowEpochMillis
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import kotlinx.serialization.encodeToString
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import kotlin.math.max
import kotlin.random.Random

data class SharedActiveKey(val blockId: String, val exerciseId: String)

enum class SharedLayoutMode(val label: String) {
    FOCUS("Focus"),
    LIST("List"),
    CARD("Card"),
    TIMER("Timer")
}

data class SharedWodTimerState(
    val blockId: String? = null,
    val running: Boolean = false,
    val accumulatedSec: Int = 0,
    val startedMs: Long = 0L,
    val prepRemainingSec: Int = 0,
    val prepEndMs: Long = 0L
)

@OptIn(ExperimentalCoroutinesApi::class)
class SharedLoggerController(
    private val repo: DataRepository,
    private val audio: AudioCuePlayer,
    private val scope: CoroutineScope
) {
    private val json = Json { ignoreUnknownKeys = true }

    private val _sessionId = MutableStateFlow<String?>(null)
    val sessionId: StateFlow<String?> = _sessionId.asStateFlow()

    private val _activeExercise = MutableStateFlow<SharedActiveKey?>(null)
    val activeExercise: StateFlow<SharedActiveKey?> = _activeExercise.asStateFlow()

    private val _focusedSetId = MutableStateFlow<String?>(null)
    val focusedSetId: StateFlow<String?> = _focusedSetId.asStateFlow()

    private val _layoutMode = MutableStateFlow(SharedLayoutMode.FOCUS)
    val layoutMode: StateFlow<SharedLayoutMode> = _layoutMode.asStateFlow()

    private val _unit = MutableStateFlow("lb")
    val unit: StateFlow<String> = _unit.asStateFlow()

    private val _wodTimer = MutableStateFlow(SharedWodTimerState())
    val wodTimer: StateFlow<SharedWodTimerState> = _wodTimer.asStateFlow()

    private val _wodElapsedSec = MutableStateFlow(0)
    val wodElapsedSec: StateFlow<Int> = _wodElapsedSec.asStateFlow()

    private val _exercises = MutableStateFlow<Map<String, EngineExerciseDef>>(emptyMap())
    val exercises: StateFlow<Map<String, EngineExerciseDef>> = _exercises.asStateFlow()

    private val _progressionBanner = MutableStateFlow<String?>(null)
    val progressionBanner: StateFlow<String?> = _progressionBanner.asStateFlow()

    private val _editOrder = MutableStateFlow(false)
    val editOrder: StateFlow<Boolean> = _editOrder.asStateFlow()

    private val _selectedBlockIds = MutableStateFlow<Set<String>>(emptySet())
    val selectedBlockIds: StateFlow<Set<String>> = _selectedBlockIds.asStateFlow()

    private val _activeEquipment = MutableStateFlow<Set<String>>(emptySet())
    val activeEquipment: StateFlow<Set<String>> = _activeEquipment.asStateFlow()

    private val _avoidJoints = MutableStateFlow<Set<String>>(emptySet())
    val avoidJoints: StateFlow<Set<String>> = _avoidJoints.asStateFlow()

    val session: StateFlow<SharedSession?> = _sessionId.flatMapLatest { sid ->
        if (sid == null) flowOf(null)
        else repo.observeRecentSessions().map { list -> list.find { it.id == sid } }
    }.stateIn(scope, SharingStarted.WhileSubscribed(5000), null)

    val blocks: StateFlow<List<SharedBlock>> = _sessionId.flatMapLatest { sid ->
        if (sid == null) flowOf(emptyList()) else repo.observeBlocks(sid)
    }.stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    val sets: StateFlow<List<SharedSet>> = _sessionId.flatMapLatest { sid ->
        if (sid == null) flowOf(emptyList()) else repo.observeSets(sid)
    }.stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    val completedHistory: StateFlow<List<SharedCompletedSetSummary>> =
        repo.observeCompletedSets().stateIn(scope, SharingStarted.WhileSubscribed(5000), emptyList())

    init {
        scope.launch {
            repo.getSetting("logger_layout_mode")?.let { raw ->
                runCatching { SharedLayoutMode.valueOf(raw) }.getOrNull()?.let { _layoutMode.value = it }
            }
        }
        scope.launch {
            repo.observeProfiles().collect { profiles ->
                val active = profiles.firstOrNull { it.isActive } ?: profiles.firstOrNull()
                _activeEquipment.value = active?.available?.toSet() ?: emptySet()
            }
        }
        scope.launch {
            repo.observeSetting("training_defaults").collect { raw ->
                val td = raw?.let { runCatching { json.decodeFromString<TrainingDefaultsState>(it) }.getOrNull() }
                _avoidJoints.value = td?.avoidJoints?.toSet() ?: emptySet()
            }
        }
        scope.launch {
            var lastPrepSpoken = -1
            var lastBlockId: String? = null
            var lastPhase: String? = null
            var lastCompleted = false
            var lastCueSec = -1
            var hadPrep = false
            while (true) {
                val wt = _wodTimer.value
                if (wt.running && wt.blockId != null && wt.prepEndMs > 0L) {
                    val prepRem = ((wt.prepEndMs - nowEpochMillis() + 999L) / 1000L).toInt().coerceAtLeast(0)
                    if (prepRem > 0) {
                        hadPrep = true
                        if (prepRem != wt.prepRemainingSec) _wodTimer.value = wt.copy(prepRemainingSec = prepRem)
                        if (prepRem != lastPrepSpoken) {
                            lastPrepSpoken = prepRem
                            if (prepRem == 5 || (prepRem > 5 && prepRem % 5 == 0)) {
                                val firstExId = sets.value.firstOrNull { it.blockId == wt.blockId && it.setType != "warmup" }?.exerciseId
                                val phrase = firstExId?.let { _exercises.value[it]?.name ?: it } ?: "Get ready"
                                audio.speakCue(phrase, buzz = true, flush = true)
                            } else if (prepRem in 1..3) {
                                audio.speakCue(prepRem.toString(), buzz = true, flush = true)
                            }
                        }
                        delay(100L)
                        continue
                    } else {
                        lastPrepSpoken = -1
                        _wodTimer.value = wt.copy(prepRemainingSec = 0, prepEndMs = 0L, startedMs = nowEpochMillis())
                    }
                }
                val curWt = _wodTimer.value
                val elapsed = if (curWt.running) {
                    curWt.accumulatedSec + ((nowEpochMillis() - curWt.startedMs) / 1000L).toInt().coerceAtLeast(0)
                } else curWt.accumulatedSec
                _wodElapsedSec.value = elapsed

                if (curWt.running && curWt.blockId != null) {
                    val blk = blocks.value.find { it.id == curWt.blockId }
                    if (blk != null && blk.blockType in WorkoutLogic.COND_BLOCK_TYPES) {
                        val blkSets = sets.value.filter { it.blockId == blk.id && it.setType != "warmup" && it.parentSetId == null }
                        val byEx = blkSets.groupBy { it.exerciseId }.values.toList()
                        val exMap = _exercises.value
                        val movements = byEx.mapNotNull { list ->
                            list.firstOrNull()?.let { exMap[it.exerciseId]?.name ?: it.exerciseId }
                        }
                        val firstTimed = blkSets.firstOrNull { it.durationSec != null && it.durationSec > 0 }
                        val wst = WorkoutLogic.computeConditioningState(
                            mode = blk.blockType,
                            elapsedSec = elapsed,
                            roundsTarget = blk.roundsTarget,
                            timeCapSec = blk.timeCapSec,
                            movements = movements,
                            roundLabels = movements,
                            intervalWorkSec = firstTimed?.durationSec,
                            intervalRestSec = firstTimed?.restSec ?: 0
                        )
                        if (curWt.blockId != lastBlockId) {
                            lastBlockId = curWt.blockId
                            lastPhase = wst.phase
                            lastCompleted = wst.completed
                            lastCueSec = elapsed
                            audio.speakCue(if (hadPrep) "Begin" else "Begin. ${wst.currentMovement}", buzz = true, flush = true)
                            hadPrep = false
                        } else if (wst.completed && !lastCompleted) {
                            lastCompleted = true
                            audio.speakCue("Workout complete", buzz = true, flush = true)
                        } else if (!wst.completed && wst.phase != lastPhase) {
                            lastPhase = wst.phase
                            val cue = if (wst.phase == "rest") {
                                if (wst.nextMovement == "Finished") "Rest" else "Rest. Next: ${wst.nextMovement}"
                            } else wst.currentMovement
                            audio.speakCue(cue, buzz = true, flush = true)
                        } else if (!wst.completed && wst.phaseRemaining != null && elapsed != lastCueSec) {
                            lastCueSec = elapsed
                            val pRem = wst.phaseRemaining!!
                            if (wst.phase == "rest" && pRem == 5 && wst.nextMovement != "Finished") {
                                audio.speakCue("${wst.nextMovement} in 5", buzz = true, flush = false)
                            } else if (wst.phase == "work" && pRem == 10) {
                                audio.speakCue("10 seconds", buzz = false, flush = false)
                            } else if (wst.phase == "work" && pRem in 1..3) {
                                audio.speakCue("", buzz = true, flush = false)
                            }
                        }
                    }
                } else {
                    lastBlockId = null
                    lastPhase = null
                    lastCompleted = false
                    lastCueSec = -1
                }
                delay(250L)
            }
        }
    }

    fun setExercisesCatalog(list: List<EngineExerciseDef>) {
        _exercises.value = list.associateBy { it.id }
    }

    fun openSession(sessionId: String) {
        _sessionId.value = sessionId
        _activeExercise.value = null
        _focusedSetId.value = null
        scope.launch {
            val sess = repo.observeRecentSessions().first().find { it.id == sessionId }
            if (sess?.status == "in_progress") {
                val b = repo.observeBlocks(sessionId).first()
                val s = repo.observeSets(sessionId).first()
                val order = buildFocusOrder(b, s)
                val target = order.firstOrNull { step -> s.any { it.id == step.third && it.isComplete == 0 } } ?: order.firstOrNull()
                if (target != null && _sessionId.value == sessionId) {
                    _activeExercise.value = SharedActiveKey(target.first, target.second)
                    _focusedSetId.value = target.third
                }
            }
        }
    }

    fun closeSession() {
        _sessionId.value = null
        _activeExercise.value = null
    }

    fun selectExercise(blockId: String, exerciseId: String) {
        _activeExercise.value = SharedActiveKey(blockId, exerciseId)
        _focusedSetId.value = null
    }

    fun backToOverview() {
        _activeExercise.value = null
    }

    fun setLayoutMode(mode: SharedLayoutMode) {
        _layoutMode.value = mode
        scope.launch { repo.setSetting("logger_layout_mode", mode.name) }
    }

    fun cycleLayoutMode() {
        val next = when (_layoutMode.value) {
            SharedLayoutMode.FOCUS -> SharedLayoutMode.LIST
            SharedLayoutMode.LIST -> SharedLayoutMode.CARD
            SharedLayoutMode.CARD -> SharedLayoutMode.TIMER
            SharedLayoutMode.TIMER -> SharedLayoutMode.FOCUS
        }
        setLayoutMode(next)
    }

    private fun buildFocusOrder(allBlocks: List<SharedBlock>, allSets: List<SharedSet>): List<Triple<String, String, String>> =
        buildList {
            for (blk in allBlocks) {
                val primary = allSets.filter { it.blockId == blk.id && it.parentSetId == null }
                val exIds = primary.map { it.exerciseId }.distinct()
                if (WorkoutLogic.isGroupedBlockType(blk.blockType) && exIds.size > 1) {
                    val byEx = exIds.associateWith { eId -> primary.filter { it.exerciseId == eId } }
                    val maxSets = byEx.values.maxOfOrNull { it.size } ?: 0
                    for (r in 0 until maxSets) {
                        for (eId in exIds) {
                            byEx[eId]?.getOrNull(r)?.let { add(Triple(blk.id, eId, it.id)) }
                        }
                    }
                } else {
                    for (eId in exIds) {
                        primary.filter { it.exerciseId == eId }.forEach { add(Triple(blk.id, eId, it.id)) }
                    }
                }
            }
        }

    fun navigateFocusSet(delta: Int) {
        val order = buildFocusOrder(blocks.value, sets.value)
        if (order.isEmpty()) return
        val curKey = _activeExercise.value
        val curIdx = order.indexOfFirst { it.third == _focusedSetId.value }.takeIf { it >= 0 }
            ?: order.indexOfFirst { it.first == curKey?.blockId && it.second == curKey?.exerciseId }.takeIf { it >= 0 }
            ?: 0
        val target = order[(curIdx + delta).coerceIn(0, order.lastIndex)]
        _activeExercise.value = SharedActiveKey(target.first, target.second)
        _focusedSetId.value = target.third
    }

    fun stepSet(setId: String, field: String, delta: Double) {
        val st = sets.value.find { it.id == setId } ?: return
        val u = _unit.value
        val updated = when (field) {
            "weightKg" -> {
                val curDisp = WorkoutLogic.kgToDisplay(st.weightKg, u)
                val nextDisp = max(0.0, curDisp + delta)
                st.copy(weightKg = WorkoutLogic.displayToKg(nextDisp, u))
            }
            "reps" -> st.copy(reps = max(0, (st.reps ?: 0) + delta.toInt()))
            "durationSec" -> st.copy(durationSec = max(0, (st.durationSec ?: 0) + delta.toInt()))
            else -> st
        }
        scope.launch { repo.upsertSets(listOf(updated)) }
    }

    fun setExactValue(setId: String, field: String, rawValue: Double) {
        val st = sets.value.find { it.id == setId } ?: return
        val u = _unit.value
        val clamped = max(0.0, rawValue)
        val updated = when (field) {
            "weightKg" -> st.copy(weightKg = WorkoutLogic.displayToKg(clamped, u))
            "reps" -> st.copy(reps = clamped.toInt())
            "durationSec" -> st.copy(durationSec = clamped.toInt())
            else -> st
        }
        scope.launch { repo.upsertSets(listOf(updated)) }
    }

    fun updateSetRir(setId: String, rir: Double) {
        val st = sets.value.find { it.id == setId } ?: return
        scope.launch { repo.upsertSets(listOf(st.copy(rir = rir))) }
    }

    fun markSetAsWarmup(setId: String) {
        val st = sets.value.find { it.id == setId } ?: return
        scope.launch { repo.upsertSets(listOf(st.copy(setType = if (st.setType == "warmup") "working" else "warmup"))) }
    }

    fun markSetAsFailure(setId: String) {
        val st = sets.value.find { it.id == setId } ?: return
        val isFail = st.setType == "failure" || st.rir == 0.0
        scope.launch {
            repo.upsertSets(
                listOf(
                    st.copy(
                        setType = if (isFail) "working" else "failure",
                        rir = if (isFail) 2.0 else 0.0
                    )
                )
            )
        }
    }

    fun toggleSetBackoff(setId: String) {
        val st = sets.value.find { it.id == setId } ?: return
        val isBack = st.setType == "backoff"
        scope.launch {
            repo.upsertSets(
                listOf(
                    st.copy(
                        setType = if (isBack) "working" else "backoff",
                        rir = if (isBack) 2.0 else 3.0
                    )
                )
            )
        }
    }

    fun updateSetNotes(setId: String, notes: String) {
        val st = sets.value.find { it.id == setId } ?: return
        scope.launch { repo.upsertSets(listOf(st.copy(notes = notes.trim().ifEmpty { null }))) }
    }

    private fun insertChildSet(
        parentSetId: String,
        childType: String,
        weightKg: Double?,
        reps: Int,
        rir: Double,
        restSec: Int
    ) {
        val sid = _sessionId.value ?: return
        val parent = sets.value.find { it.id == parentSetId } ?: return
        val existing = sets.value.filter { it.parentSetId == parentSetId && it.setType == childType }
        val nextIdx = (existing.maxOfOrNull { it.dropIndex ?: 0 } ?: 0) + 1
        val maxOrd = sets.value.maxOfOrNull { it.orderIndex } ?: 0
        val child = SharedSet(
            id = "set_${nowEpochMillis()}_${Random.nextInt(100000, 999999)}",
            sessionId = sid,
            blockId = parent.blockId,
            exerciseId = parent.exerciseId,
            orderIndex = maxOrd + 1,
            setType = childType,
            weightKg = weightKg,
            reps = reps,
            rir = rir,
            restSec = restSec,
            parentSetId = parentSetId,
            dropIndex = nextIdx
        )
        scope.launch { repo.upsertSets(listOf(child)) }
    }

    fun addDropSet(parentSetId: String) {
        val parent = sets.value.find { it.id == parentSetId } ?: return
        insertChildSet(parentSetId, "drop", parent.weightKg?.let { it * 0.8 }, parent.reps ?: 8, 0.0, parent.restSec ?: 90)
    }

    fun addMyoRepSet(parentSetId: String) {
        val parent = sets.value.find { it.id == parentSetId } ?: return
        insertChildSet(parentSetId, "myorep", parent.weightKg, 4, 1.0, 15)
    }

    fun addRestPauseSet(parentSetId: String) {
        val parent = sets.value.find { it.id == parentSetId } ?: return
        insertChildSet(parentSetId, "rest_pause", parent.weightKg, (parent.reps ?: 6).coerceAtMost(5), 0.0, 20)
    }

    fun addClusterSet(parentSetId: String) {
        val parent = sets.value.find { it.id == parentSetId } ?: return
        insertChildSet(parentSetId, "cluster", parent.weightKg, 2, 2.0, 15)
    }

    fun deleteSet(setId: String) {
        scope.launch { repo.deleteSet(setId) }
    }

    fun swapExercise(blockId: String, oldExerciseId: String, newExercise: EngineExerciseDef) {
        val targetSets = sets.value.filter { it.blockId == blockId && it.exerciseId == oldExerciseId }
        if (targetSets.isEmpty()) return
        val updatedSets = targetSets.map { st ->
            st.copy(exerciseId = newExercise.id)
        }
        scope.launch {
            repo.upsertSets(updatedSets)
            val cur = _activeExercise.value
            if (cur != null && cur.blockId == blockId && cur.exerciseId == oldExerciseId) {
                _activeExercise.value = SharedActiveKey(blockId, newExercise.id)
            }
        }
    }

    fun removeExercise(blockId: String, exerciseId: String) {
        val blockSets = sets.value.filter { it.blockId == blockId }
        val remainingEx = blockSets.map { it.exerciseId }.distinct().filter { it != exerciseId }
        scope.launch {
            if (remainingEx.isEmpty()) {
                repo.deleteBlock(blockId)
            } else {
                blockSets.filter { it.exerciseId == exerciseId }.forEach { st ->
                    repo.deleteSet(st.id)
                }
            }
            val cur = _activeExercise.value
            if (cur != null && cur.blockId == blockId && cur.exerciseId == exerciseId) {
                _activeExercise.value = null
            }
        }
    }

    fun updateExerciseRestSec(blockId: String, exerciseId: String, restSec: Int) {
        val clamped = restSec.coerceIn(0, 600)
        val targetSets = sets.value.filter { it.blockId == blockId && it.exerciseId == exerciseId }
        if (targetSets.isEmpty()) return
        scope.launch {
            repo.upsertSets(targetSets.map { it.copy(restSec = clamped) })
        }
    }

    fun toggleEditOrder() {
        val next = !_editOrder.value
        _editOrder.value = next
        if (!next) _selectedBlockIds.value = emptySet()
    }

    fun toggleBlockSelection(blockId: String) {
        val cur = _selectedBlockIds.value
        _selectedBlockIds.value = if (blockId in cur) cur - blockId else cur + blockId
    }

    fun clearBlockSelection() {
        _selectedBlockIds.value = emptySet()
    }

    fun groupSelectedBlocks(blockType: String) {
        val sid = _sessionId.value ?: return
        val selected = _selectedBlockIds.value
        if (selected.size < 2) return
        val ordered = blocks.value.filter { it.id in selected }
        if (ordered.size < 2) return
        val target = ordered.first()
        val allSets = sets.value
        var nextOrd = allSets.count { it.blockId == target.id }
        val movedSets = mutableListOf<SharedSet>()
        val deletedIds = mutableListOf<String>()
        for (i in 1 until ordered.size) {
            val src = ordered[i]
            val srcSets = allSets.filter { it.blockId == src.id }.sortedBy { it.orderIndex }
            movedSets += srcSets.map { it.copy(blockId = target.id, orderIndex = nextOrd++) }
            deletedIds += src.id
        }
        val defaultRounds = if (blockType in setOf("circuit", "tabata", "emom")) (target.roundsTarget ?: 3) else target.roundsTarget
        val defaultCap = if (blockType in setOf("amrap", "emom", "for_time")) (target.timeCapSec ?: 600) else target.timeCapSec
        val updatedTarget = target.copy(
            blockType = blockType,
            roundsTarget = defaultRounds,
            timeCapSec = defaultCap
        )
        val remaining = blocks.value.filterNot { it.id in deletedIds }.map {
            if (it.id == updatedTarget.id) updatedTarget else it
        }.mapIndexed { idx, b -> b.copy(orderIndex = idx) }
        scope.launch {
            if (movedSets.isNotEmpty()) repo.upsertSets(movedSets)
            deletedIds.forEach { repo.deleteBlock(it) }
            repo.upsertBlocks(remaining)
            _selectedBlockIds.value = emptySet()
        }
    }

    fun unlinkExercise(blockId: String, exerciseId: String) {
        val sid = _sessionId.value ?: return
        val blk = blocks.value.find { it.id == blockId } ?: return
        val blockSets = sets.value.filter { it.blockId == blockId }
        val moved = blockSets.filter { it.exerciseId == exerciseId }
        if (moved.isEmpty()) return
        val remainingEx = blockSets.map { it.exerciseId }.distinct().filter { it != exerciseId }
        if (remainingEx.isEmpty()) return
        val newBlockId = "blk_${nowEpochMillis()}_${Random.nextInt(100000, 999999)}"
        val newBlock = SharedBlock(
            id = newBlockId,
            sessionId = sid,
            orderIndex = blk.orderIndex + 1,
            blockType = "straight"
        )
        val allReindexed = blocks.value.toMutableList().apply {
            val idx = indexOfFirst { it.id == blockId }
            add(if (idx >= 0) idx + 1 else size, newBlock)
        }.mapIndexed { i, b -> b.copy(orderIndex = i) }
        scope.launch {
            repo.upsertBlocks(allReindexed)
            repo.upsertSets(moved.map { it.copy(blockId = newBlockId) })
            if (remainingEx.size == 1 && blk.blockType != "straight") {
                repo.upsertBlocks(listOf(blk.copy(blockType = "straight", title = null)))
            }
        }
    }

    fun moveBlock(blockId: String, dir: Int) {
        val list = blocks.value.toMutableList()
        val idx = list.indexOfFirst { it.id == blockId }
        val next = idx + dir
        if (idx < 0 || next !in list.indices) return
        val item = list.removeAt(idx)
        list.add(next, item)
        scope.launch {
            repo.upsertBlocks(list.mapIndexed { i, b -> b.copy(orderIndex = i) })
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
        var order = 0
        val reordered = mutableListOf<SharedSet>()
        for ((_, exSets) in grouped) {
            for (st in exSets) {
                reordered += st.copy(orderIndex = order++)
            }
        }
        scope.launch { repo.upsertSets(reordered) }
    }

    fun updateGroupSettings(
        blockId: String,
        title: String,
        blockType: String,
        roundsTarget: Int?,
        timeCapSec: Int?
    ) {
        val blk = blocks.value.find { it.id == blockId } ?: return
        scope.launch {
            repo.upsertBlocks(
                listOf(
                    blk.copy(
                        title = title.trim().ifEmpty { null },
                        blockType = blockType,
                        roundsTarget = roundsTarget,
                        timeCapSec = timeCapSec
                    )
                )
            )
        }
    }

    fun toggleSetComplete(setId: String, checked: Boolean) {
        val sid = _sessionId.value ?: return
        val st = sets.value.find { it.id == setId } ?: return
        val isPrFlag = if (checked && st.setType != "warmup") {
            val prior = completedHistory.value.filter { it.exerciseId == st.exerciseId }
            val bestPriorWt = prior.maxOfOrNull { it.weightKg ?: 0.0 } ?: 0.0
            val bestPrior1Rm = prior.maxOfOrNull { WorkoutLogic.estimate1RmKg(it.weightKg ?: 0.0, it.reps ?: 0) } ?: 0.0
            val curWt = st.weightKg ?: 0.0
            val cur1Rm = WorkoutLogic.estimate1RmKg(curWt, st.reps ?: 0)
            if (curWt > 0 && (curWt > bestPriorWt || (bestPrior1Rm > 0 && cur1Rm > bestPrior1Rm))) 1 else 0
        } else {
            0
        }
        val updated = st.copy(
            isComplete = if (checked) 1 else 0,
            isPr = isPrFlag,
            completedAt = if (checked) todayIsoDate() else null
        )
        scope.launch {
            if (checked) {
                session.value?.let { s ->
                    if (s.status == "planned") repo.upsertSession(s.copy(status = "in_progress"))
                }
                val exName = _exercises.value[updated.exerciseId]?.name ?: "Rest"
                audio.startRestTimer(updated.restSec ?: 90, "Rest ($exName)")
            }
            repo.upsertSets(listOf(updated))
            if (checked) {
                val order = buildFocusOrder(blocks.value, sets.value)
                val curIdx = order.indexOfFirst { it.third == updated.id }
                if (curIdx >= 0) {
                    val doneIds = sets.value.filter { it.isComplete == 1 }.map { it.id }.toSet() + updated.id
                    val next = (1..order.size).firstNotNullOfOrNull { off ->
                        val cand = order[(curIdx + off) % order.size]
                        if (cand.third !in doneIds) cand else null
                    }
                    if (next != null) {
                        _activeExercise.value = SharedActiveKey(next.first, next.second)
                        _focusedSetId.value = next.third
                    }
                }
            }
        }
    }

    fun addWarmupSets(blockId: String, exerciseId: String) {
        val sid = _sessionId.value ?: return
        val exSets = sets.value.filter { it.blockId == blockId && it.exerciseId == exerciseId }.sortedBy { it.orderIndex }
        val targetWt = exSets.firstOrNull { it.setType != "warmup" }?.weightKg ?: 60.0
        val baseOrd = (exSets.minOfOrNull { it.orderIndex } ?: 0)
        val warmups = listOf(
            0.5 to 8,
            0.7 to 5,
            0.85 to 3
        ).mapIndexed { idx, (pct, reps) ->
            SharedSet(
                id = "set_${nowEpochMillis()}_w_${Random.nextInt(10000, 99999)}_$idx",
                sessionId = sid,
                blockId = blockId,
                exerciseId = exerciseId,
                orderIndex = baseOrd + idx,
                setType = "warmup",
                weightKg = (targetWt * pct),
                reps = reps,
                restSec = 60
            )
        }
        val shifted = exSets.mapIndexed { idx, s -> s.copy(orderIndex = baseOrd + warmups.size + idx) }
        scope.launch {
            repo.upsertSets(warmups + shifted)
        }
    }

    fun saveWorkoutAsTemplate(name: String, category: String = "custom") {
        val cleanName = name.trim().ifBlank { session.value?.title ?: "Custom Template" }
        val cleanCat = category.trim().ifBlank { "custom" }
        val exIds = sets.value.sortedBy { it.orderIndex }.map { it.exerciseId }.distinct()
        if (exIds.isEmpty()) return
        val tmpl = SharedTemplate(
            id = "tmpl_${nowEpochMillis()}_${Random.nextInt(1000, 9999)}",
            name = cleanName,
            summary = "${exIds.size} exercises · $cleanCat",
            exerciseIds = exIds
        )
        scope.launch {
            val existing = repo.getSetting("shared_templates")?.let { raw ->
                runCatching { json.decodeFromString<List<SharedTemplate>>(raw) }.getOrNull()
            }.orEmpty()
            repo.setSetting("shared_templates", json.encodeToString(listOf(tmpl) + existing))
        }
    }

    fun saveWodScore(blockId: String, roundsCompleted: Int?, extraReps: Int?, durationSec: Int?) {
        val blk = blocks.value.find { it.id == blockId } ?: return
        scope.launch {
            repo.upsertBlocks(
                listOf(
                    blk.copy(
                        roundsCompleted = roundsCompleted,
                        extraReps = extraReps,
                        durationSec = durationSec
                    )
                )
            )
        }
    }

    fun addSet(blockId: String, exerciseId: String) {
        val sid = _sessionId.value ?: return
        val exSets = sets.value.filter { it.blockId == blockId && it.exerciseId == exerciseId }
        val prev = exSets.lastOrNull()
        val maxOrd = sets.value.maxOfOrNull { it.orderIndex } ?: 0
        val newSet = SharedSet(
            id = "set_${nowEpochMillis()}_${Random.nextInt(100000, 999999)}",
            sessionId = sid,
            blockId = blockId,
            exerciseId = exerciseId,
            orderIndex = maxOrd + 1,
            setType = "working",
            weightKg = prev?.weightKg,
            reps = prev?.reps ?: 8,
            durationSec = prev?.durationSec,
            rir = prev?.rir ?: 2.0,
            restSec = prev?.restSec ?: 90
        )
        scope.launch { repo.upsertSets(listOf(newSet)) }
    }

    fun addExercise(ex: EngineExerciseDef) {
        val sid = _sessionId.value ?: return
        val maxBlkOrd = blocks.value.maxOfOrNull { it.orderIndex } ?: -1
        val maxSetOrd = sets.value.maxOfOrNull { it.orderIndex } ?: -1
        val blkId = "blk_${nowEpochMillis()}_${Random.nextInt(100000, 999999)}"
        val blk = SharedBlock(id = blkId, sessionId = sid, orderIndex = maxBlkOrd + 1, blockType = "straight")
        val newSets = (0 until 3).map { idx ->
            SharedSet(
                id = "set_${nowEpochMillis()}_${Random.nextInt(100000, 999999)}_$idx",
                sessionId = sid,
                blockId = blkId,
                exerciseId = ex.id,
                orderIndex = maxSetOrd + 1 + idx,
                reps = if (ex.trackingType == "time") null else 10,
                durationSec = if (ex.trackingType == "time") 30 else null,
                restSec = 90
            )
        }
        scope.launch {
            repo.upsertBlocks(listOf(blk))
            repo.upsertSets(newSets)
        }
    }

    fun dismissProgressionBanner() {
        _progressionBanner.value = null
    }

    fun toggleSessionStatus() {
        val s = session.value ?: return
        val next = if (s.status == "planned") "in_progress" else "completed"
        val today = todayIsoDate()
        scope.launch {
            repo.upsertSession(
                s.copy(
                    status = next,
                    completedAt = if (next == "completed") today else s.completedAt
                )
            )
            if (next == "completed") {
                val curSets = sets.value.filter { it.isComplete == 1 && it.setType != "warmup" }
                if (curSets.isEmpty()) return@launch
                val existingMaxes = repo.getSetting("exercise_maxes")?.let { raw ->
                    runCatching { json.decodeFromString<List<KnownMaxEntry>>(raw) }.getOrNull()
                }.orEmpty().associateBy { it.exerciseId }.toMutableMap()

                var bumpedCount = 0
                val resetNotes = mutableListOf<String>()
                val byEx = curSets.groupBy { it.exerciseId }
                byEx.forEach { (exId, exSets) ->
                    val exName = _exercises.value[exId]?.name ?: exId
                    val priorDate = completedHistory.value.firstOrNull { it.exerciseId == exId && it.date < today }?.date
                    val daysOff = priorDate?.let { (DateHelper.parseEpochDays(today) - DateHelper.parseEpochDays(it)).toInt() } ?: 0
                    val resetFactor = when {
                        daysOff >= 56 -> 0.70
                        daysOff >= 28 -> 0.80
                        daysOff >= 14 -> 0.90
                        else -> 1.0
                    }
                    val bestSessionE1rmKg = exSets.maxOfOrNull { st ->
                        WorkoutLogic.estimate1RmKg(st.weightKg ?: 0.0, st.reps ?: 0)
                    } ?: 0.0
                    val bestSessionLb = WorkoutLogic.kgToDisplay(bestSessionE1rmKg, "lb")
                    val prevEntry = existingMaxes[exId]
                    val prevLb = prevEntry?.e1rmLb ?: 0.0
                    if (resetFactor < 1.0 && prevLb > 0.0) {
                        val resetLb = (prevLb * resetFactor).coerceAtLeast(bestSessionLb)
                        existingMaxes[exId] = KnownMaxEntry(exId, exName, resetLb, today)
                        val pctOff = ((1.0 - resetFactor) * 100).toInt()
                        resetNotes += "$exName -${pctOff}% (${daysOff}d break)"
                    } else if (bestSessionLb > prevLb) {
                        val hasAmrapBump = exSets.any { it.setType == "amrap" }
                        val finalLb = if (hasAmrapBump) bestSessionLb + 5.0 else bestSessionLb
                        existingMaxes[exId] = KnownMaxEntry(exId, exName, finalLb, today)
                        bumpedCount++
                    }
                }
                if (bumpedCount > 0 || resetNotes.isNotEmpty()) {
                    repo.setSetting("exercise_maxes", json.encodeToString(existingMaxes.values.sortedBy { it.exerciseName }))
                    val parts = buildList {
                        if (bumpedCount > 0) add("Progressed $bumpedCount lift(s)")
                        if (resetNotes.isNotEmpty()) add("Soft reset: ${resetNotes.joinToString(", ")}")
                    }
                    _progressionBanner.value = parts.joinToString(" · ")
                }
            }
        }
    }

    fun toggleWodTimer(blockId: String) {
        val cur = _wodTimer.value
        if (cur.blockId != blockId || (!cur.running && cur.accumulatedSec == 0 && cur.prepRemainingSec == 0)) {
            scope.launch {
                val td = repo.getSetting("training_defaults")?.let { raw ->
                    runCatching { json.decodeFromString<TrainingDefaultsState>(raw) }.getOrNull()
                }
                val prepSec = (td?.wodPrepSec ?: 5).coerceAtLeast(0)
                val now = nowEpochMillis()
                _wodTimer.value = if (prepSec > 0) {
                    SharedWodTimerState(blockId = blockId, running = true, prepRemainingSec = prepSec, prepEndMs = now + prepSec * 1000L)
                } else {
                    SharedWodTimerState(blockId = blockId, running = true, startedMs = now)
                }
            }
        } else if (cur.running) {
            if (cur.prepEndMs > 0L) {
                val rem = ((cur.prepEndMs - nowEpochMillis() + 999L) / 1000L).toInt().coerceAtLeast(0)
                _wodTimer.value = cur.copy(running = false, prepRemainingSec = rem, prepEndMs = 0L)
            } else {
                val elapsed = cur.accumulatedSec + ((nowEpochMillis() - cur.startedMs) / 1000L).toInt().coerceAtLeast(0)
                _wodTimer.value = cur.copy(running = false, accumulatedSec = elapsed)
            }
        } else {
            val now = nowEpochMillis()
            _wodTimer.value = if (cur.prepRemainingSec > 0) {
                cur.copy(running = true, prepEndMs = now + cur.prepRemainingSec * 1000L)
            } else {
                cur.copy(running = true, startedMs = now)
            }
        }
    }

    fun resetWodTimer() {
        _wodTimer.value = _wodTimer.value.copy(running = false, accumulatedSec = 0, startedMs = 0L, prepRemainingSec = 0, prepEndMs = 0L)
    }
}
