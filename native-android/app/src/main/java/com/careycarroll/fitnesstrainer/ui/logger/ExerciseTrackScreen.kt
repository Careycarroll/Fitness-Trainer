package com.careycarroll.fitnesstrainer.ui.logger

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.PrimaryTabRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.data.db.LoggedSetEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutBlockEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.timer.RestTimerService
import com.careycarroll.fitnesstrainer.timer.RestTimerState
import com.careycarroll.fitnesstrainer.ui.catalog.ExerciseAnimationCard
import com.careycarroll.fitnesstrainer.ui.theme.AppColors
import kotlinx.coroutines.delay
import kotlin.math.max
import kotlin.math.roundToInt

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
fun ExerciseTrackScreen(
    vm: WorkoutLoggerViewModel,
    restState: RestTimerState,
    timerDrawerOpen: Boolean,
    onToggleTimerDrawer: () -> Unit,
    onOpenMoreModal: () -> Unit,
    showMoreModal: Boolean,
    onDismissMoreModal: () -> Unit,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val activeKey by vm.activeExercise.collectAsStateWithLifecycle()
    val subTab by vm.subTab.collectAsStateWithLifecycle()
    val blocks by vm.blocks.collectAsStateWithLifecycle()
    val sets by vm.sets.collectAsStateWithLifecycle()
    val exercises by vm.allExercises.collectAsStateWithLifecycle()
    val exerciseMap by vm.exerciseMap.collectAsStateWithLifecycle()
    val focusedSetId by vm.focusedSetId.collectAsStateWithLifecycle()
    val statusMsg by vm.statusMsg.collectAsStateWithLifecycle()
    val unit by vm.unit.collectAsStateWithLifecycle()
    val priorSets by vm.priorSets.collectAsStateWithLifecycle()
    val instructions by vm.instructions.collectAsStateWithLifecycle()
    val layoutMode by vm.layoutMode.collectAsStateWithLifecycle()
    val wodTimer by vm.wodTimer.collectAsStateWithLifecycle()
    val wodElapsedSec by vm.wodElapsedSec.collectAsStateWithLifecycle()

    val key = activeKey ?: return
    val blk = blocks.find { it.id == key.blockId }
    val exObj = exerciseMap[key.exerciseId]
    val exSets = sets.filter { it.blockId == key.blockId && it.exerciseId == key.exerciseId }
    val partnerIds = sets.filter { it.blockId == key.blockId && it.exerciseId != key.exerciseId }
        .map { it.exerciseId }.distinct()

    var noteTargetSet by remember { mutableStateOf<LoggedSetEntity?>(null) }
    var editingSetId by remember(key) { mutableStateOf<String?>(null) }
    var showExerciseSwitcher by remember { mutableStateOf(false) }
    var showPlateCalc by remember { mutableStateOf(false) }
    var showSwapPicker by remember { mutableStateOf(false) }
    var showFanfare by remember { mutableStateOf(false) }
    LaunchedEffect(showFanfare) {
        if (showFanfare) {
            delay(1400L)
            showFanfare = false
        }
    }
    val editingSet = sets.find { it.id == editingSetId }

    val focusedSet = exSets.find { it.id == focusedSetId }
        ?: exSets.firstOrNull { it.isComplete == 0 }
        ?: exSets.firstOrNull()

    val priorWork = remember(priorSets) { priorSets.filter { it.setType != "warmup" } }
    val lastDate = priorWork.firstOrNull()?.date
    val lastDaySets = remember(priorWork, lastDate) {
        if (lastDate == null) emptyList() else priorWork.takeWhile { it.date == lastDate }
    }

    val liveBest1RmKg = exSets.maxOfOrNull { WorkoutLogic.estimate1RmKg(it.weightKg ?: 0.0, it.reps ?: 0) } ?: 0.0
    val priorBest1RmKg = priorSets.maxOfOrNull { WorkoutLogic.estimate1RmKg(it.weightKg ?: 0.0, it.reps ?: 0) } ?: 0.0
    val bestEst1RmKg = max(liveBest1RmKg, priorBest1RmKg)
    val ref1RmDisp = WorkoutLogic.kgToDisplay(bestEst1RmKg, unit)

    val tabIndex = when (subTab) {
        ExerciseSubTab.TRACK -> 0
        ExerciseSubTab.HISTORY -> 1
        ExerciseSubTab.INFO -> 2
    }
    val sessionExercises = remember(blocks, sets) {
        blocks.flatMap { b ->
            sets.filter { it.blockId == b.id }
                .map { it.exerciseId }
                .distinct()
                .map { eId -> b.id to eId }
        }
    }

    Column(modifier = modifier.fillMaxSize()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 14.dp, end = 6.dp, top = 4.dp, bottom = 2.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = if (sessionExercises.size > 1) "${exObj?.name ?: key.exerciseId} ▾" else (exObj?.name ?: key.exerciseId),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier
                    .weight(1f)
                    .then(
                        if (sessionExercises.size > 1) {
                            Modifier.clickable { showExerciseSwitcher = true }
                        } else {
                            Modifier
                        }
                    )
            )
            IconButton(onClick = { vm.cycleLayoutMode() }) {
                PhoneViewToggleIcon(mode = layoutMode)
            }
            IconButton(onClick = onOpenMoreModal) {
                Icon(Icons.Default.MoreVert, contentDescription = "Exercise options")
            }
        }

        PrimaryTabRow(selectedTabIndex = tabIndex) {
            Tab(
                selected = tabIndex == 0,
                onClick = { vm.setSubTab(ExerciseSubTab.TRACK) },
                text = { Text("Track") }
            )
            Tab(
                selected = tabIndex == 1,
                onClick = { vm.setSubTab(ExerciseSubTab.HISTORY) },
                text = { Text("History") }
            )
            Tab(
                selected = tabIndex == 2,
                onClick = { vm.setSubTab(ExerciseSubTab.INFO) },
                text = { Text("Info") }
            )
        }

        if (subTab != ExerciseSubTab.TRACK) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                if (subTab == ExerciseSubTab.HISTORY) {
                val byDate = remember(priorSets) { priorSets.groupBy { it.date } }
                if (byDate.isEmpty()) {
                    Text("No prior sessions recorded for this exercise yet.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        byDate.forEach { (dt, daySets) ->
                            item(key = dt) {
                                Card(
                                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                                    modifier = Modifier.fillMaxWidth()
                                ) {
                                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                        Text(dt, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                        daySets.forEachIndexed { i, s ->
                                            val wt = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(s.weightKg, unit)).ifEmpty { "0" }
                                            val main = s.durationSec?.let { "${it}s" } ?: "$wt $unit × ${s.reps ?: 0}"
                                            Text(
                                                "S${i + 1}: $main${s.rir?.let { " @ RIR $it" } ?: ""}${s.notes?.let { " ($it)" } ?: ""}${if (s.isPr == 1) " 🏆" else ""}",
                                                style = MaterialTheme.typography.bodySmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (exObj != null) {
                        val primList = runCatching {
                            kotlinx.serialization.json.Json.decodeFromString<List<String>>(exObj.primaryMuscles)
                        }.getOrDefault(emptyList())
                        item(key = "info_anim") {
                            ExerciseAnimationCard(
                                exerciseId = exObj.id,
                                pattern = exObj.pattern,
                                primaryMuscles = primList
                            )
                        }
                        item(key = "info_meta") {
                            val eqList = runCatching {
                                kotlinx.serialization.json.Json.decodeFromString<List<String>>(exObj.equipment)
                            }.getOrDefault(emptyList())
                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                if (primList.isNotEmpty()) {
                                    Text(
                                        "Muscles: ${primList.joinToString(", ") { it.replace('_', ' ') }}",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                Text(
                                    "Equipment: ${if (eqList.isNotEmpty()) eqList.joinToString(", ") { it.replace('_', ' ') } else "Bodyweight"}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                        }
                    }
                    if (instructions.isEmpty()) {
                        item { Text("No instructions recorded.", color = MaterialTheme.colorScheme.onSurfaceVariant) }
                    } else {
                        itemsIndexed(instructions) { idx, step ->
                            Text("${idx + 1}. $step", style = MaterialTheme.typography.bodyMedium)
                        }
                    }
                }
            }
        }
    } else {
        Column(modifier = Modifier.weight(1f)) {
            if (sessionExercises.size > 1) {
                ExerciseJumpPills(
                    sessionExercises = sessionExercises,
                    activeKey = key,
                    sets = sets,
                    onSelect = { bId, eId -> vm.selectExercise(bId, eId) }
                )
            }
            if (!statusMsg.isNullOrBlank()) {
                Text(
                    text = statusMsg!!,
                    color = MaterialTheme.colorScheme.primary,
                    style = MaterialTheme.typography.bodySmall,
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp)
                )
            }
            when (layoutMode) {
                LoggerLayoutMode.FOCUS -> FocusTrackView(
                    vm = vm,
                    key = key,
                    blk = blk,
                    exObj = exObj,
                    exSets = exSets,
                    focusedSet = focusedSet,
                    lastDaySets = lastDaySets,
                    unit = unit,
                    showFanfare = showFanfare,
                    onCelebrate = { showFanfare = true },
                    onOpenInfo = { vm.setSubTab(ExerciseSubTab.INFO) },
                    onOpenMore = onOpenMoreModal,
                    onOpenSetSettings = { sId -> editingSetId = sId },
                    modifier = Modifier.weight(1f)
                )
                LoggerLayoutMode.LIST -> ListTrackView(
                    vm = vm,
                    blocks = blocks,
                    sets = sets,
                    exerciseMap = exerciseMap,
                    activeKey = key,
                    focusedSetId = focusedSet?.id,
                    unit = unit,
                    onSelectExercise = { bId, eId -> vm.selectExercise(bId, eId) },
                    onOpenMore = { bId, eId ->
                        vm.selectExercise(bId, eId)
                        onOpenMoreModal()
                    },
                    onOpenSetSettings = { bId, eId, sId ->
                        if (bId != key.blockId || eId != key.exerciseId) vm.selectExercise(bId, eId)
                        editingSetId = sId
                    },
                    modifier = Modifier.weight(1f)
                )
                LoggerLayoutMode.CARD -> CardTrackView(
                    vm = vm,
                    key = key,
                    blk = blk,
                    sets = sets,
                    exerciseMap = exerciseMap,
                    sessionExercises = sessionExercises,
                    focusedSetId = focusedSet?.id,
                    unit = unit,
                    onSelectExercise = { bId, eId -> vm.selectExercise(bId, eId) },
                    onOpenMore = onOpenMoreModal,
                    onOpenSetSettings = { sId -> editingSetId = sId },
                    modifier = Modifier.weight(1f)
                )
                LoggerLayoutMode.TIMER -> TimerTrackView(
                    vm = vm,
                    key = key,
                    blk = blk,
                    exObj = exObj,
                    sets = sets,
                    exerciseMap = exerciseMap,
                    wodTimer = wodTimer,
                    wodElapsedSec = wodElapsedSec,
                    restState = restState,
                    onOpenMore = onOpenMoreModal,
                    modifier = Modifier.weight(1f)
                )
            }
        }
        if (restState.active) {
            StickyRestTimerBar(
                restState = restState,
                onAdjust = { delta -> RestTimerService.adjust(context, delta) },
                onSkip = { RestTimerService.skip(context) }
            )
        }
    }
    }

    if (showExerciseSwitcher) {
        ModalBottomSheet(onDismissRequest = { showExerciseSwitcher = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Workout Exercises", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                HorizontalDivider()
                sessionExercises.forEach { (bId, eId) ->
                    val exSetsForItem = sets.filter { it.blockId == bId && it.exerciseId == eId && it.setType != "warmup" && it.parentSetId == null }
                    val doneCount = exSetsForItem.count { it.isComplete == 1 }
                    val totalCount = exSetsForItem.size
                    val isCurrent = bId == key.blockId && eId == key.exerciseId
                    val name = exerciseMap[eId]?.name ?: eId
                    val status = if (totalCount > 0 && doneCount == totalCount) "✓" else "$doneCount/$totalCount"
                    OutlinedButton(
                        onClick = {
                            showExerciseSwitcher = false
                            vm.selectExercise(bId, eId)
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(
                            text = if (isCurrent) "$name · $status (Current)" else "$name · $status",
                            fontWeight = if (isCurrent) FontWeight.Bold else FontWeight.Medium
                        )
                    }
                }
            }
        }
    }

    if (editingSet != null) {
        val isTimeEdit = (exObj?.trackingType ?: if (exSets.firstOrNull()?.durationSec != null) "time" else "weight_reps") == "time"
        val step = if (unit == "kg") 2.5 else 5.0
        val eIdx = exSets.filter { it.parentSetId == null && it.setType != "warmup" }.indexOf(editingSet)
        val eBadge = WorkoutLogic.setTypeBadge(editingSet.setType, editingSet.dropIndex, if (eIdx >= 0) eIdx + 1 else 1)
        val summary = if (isTimeEdit) {
            "${editingSet.durationSec ?: 0}s"
        } else {
            val w = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(editingSet.weightKg, unit)).ifEmpty { "0" }
            "$w $unit × ${editingSet.reps ?: 0}"
        }
        ModalBottomSheet(onDismissRequest = { editingSetId = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(6.dp),
                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                        ) {
                            Text(
                                eBadge,
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp)
                            )
                        }
                        Text(summary, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    }
                    TextButton(onClick = { editingSetId = null }) { Text("Done") }
                }

                HorizontalDivider()

                if (!isTimeEdit) {
                    Text("Weight ($unit)", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        StepBtn("−${WorkoutLogic.formatNum(step)} $unit", modifier = Modifier.weight(1f)) {
                            vm.stepSet(editingSet.id, "weightKg", -step)
                        }
                        StepBtn("+${WorkoutLogic.formatNum(step)} $unit", modifier = Modifier.weight(1f)) {
                            vm.stepSet(editingSet.id, "weightKg", step)
                        }
                    }
                    Text("Reps", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        StepBtn("−1 rep", modifier = Modifier.weight(1f)) {
                            vm.stepSet(editingSet.id, "reps", -1.0)
                        }
                        StepBtn("+1 rep", modifier = Modifier.weight(1f)) {
                            vm.stepSet(editingSet.id, "reps", 1.0)
                        }
                    }
                } else {
                    Text("Duration", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        StepBtn("−5s", modifier = Modifier.weight(1f)) {
                            vm.stepSet(editingSet.id, "durationSec", -5.0)
                        }
                        StepBtn("+5s", modifier = Modifier.weight(1f)) {
                            vm.stepSet(editingSet.id, "durationSec", 5.0)
                        }
                    }
                }
                val curRir = editingSet.rir ?: 2.0
                val rirLabel = if (curRir == 0.0) "RIR: 0 (Failure)" else "RIR: ${WorkoutLogic.formatNum(curRir)}"
                Text(rirLabel, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    StepBtn("−0.5 RIR", modifier = Modifier.weight(1f)) {
                        vm.updateSetRir(editingSet.id, max(0.0, curRir - 0.5))
                    }
                    StepBtn("+0.5 RIR", modifier = Modifier.weight(1f)) {
                        vm.updateSetRir(editingSet.id, curRir + 0.5)
                    }
                }

                OutlinedButton(
                    onClick = {
                        noteTargetSet = editingSet
                        editingSetId = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("📝 Note") }

                Text("Set Modifiers", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (!isTimeEdit && editingSet.setType == "working" && editingSet.parentSetId == null) {
                        OutlinedButton(
                            onClick = {
                                vm.addDropSet(editingSet.id)
                                editingSetId = null
                            }
                        ) { Text("+ Drop Set") }
                    }
                    if (!isTimeEdit && (editingSet.setType == "working" || editingSet.setType == "myorep")) {
                        OutlinedButton(
                            onClick = {
                                vm.addMyoRepSet(editingSet.parentSetId ?: editingSet.id)
                                editingSetId = null
                            }
                        ) { Text("+ Burst") }
                    }
                    if (!isTimeEdit && (editingSet.setType == "working" || editingSet.setType == "rest_pause")) {
                        OutlinedButton(
                            onClick = {
                                vm.addRestPauseSet(editingSet.parentSetId ?: editingSet.id)
                                editingSetId = null
                            }
                        ) { Text("+ Rest-Pause") }
                    }
                    if (!isTimeEdit && (editingSet.setType == "working" || editingSet.setType == "cluster")) {
                        OutlinedButton(
                            onClick = {
                                vm.addClusterSet(editingSet.parentSetId ?: editingSet.id)
                                editingSetId = null
                            }
                        ) { Text("+ Cluster") }
                    }
                    OutlinedButton(
                        onClick = {
                            vm.toggleSetBackoff(editingSet.id)
                            editingSetId = null
                        }
                    ) { Text(if (editingSet.setType == "backoff") "Make Working" else "Back-off") }
                    OutlinedButton(
                        onClick = {
                            vm.markSetAsFailure(editingSet.id)
                            editingSetId = null
                        }
                    ) { Text(if (editingSet.rir == 0.0) "✓ Failure" else "Taken to Failure") }
                    OutlinedButton(
                        onClick = {
                            vm.markSetAsWarmup(editingSet.id)
                            editingSetId = null
                        }
                    ) { Text(if (editingSet.setType == "warmup") "Make Working" else "Mark Warm-up") }
                }

                OutlinedButton(
                    onClick = {
                        vm.deleteSet(editingSet.id)
                        editingSetId = null
                    },
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.error),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(
                        "🗑 Delete Set",
                        color = MaterialTheme.colorScheme.error,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }

    if (showMoreModal) {
        val inc = if (unit == "kg") 2.5 else 5.0
        Dialog(onDismissRequest = onDismissMoreModal) {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(exObj?.name ?: key.exerciseId, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        TextButton(onClick = onDismissMoreModal) { Text("✕") }
                    }

                    Text("View Layout", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
                    FlowRow(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        LoggerLayoutMode.entries.forEach { mode ->
                            FilterChip(
                                selected = layoutMode == mode,
                                onClick = {
                                    vm.setLayoutMode(mode)
                                    onDismissMoreModal()
                                },
                                label = { Text(mode.label) }
                            )
                        }
                    }

                    if (ref1RmDisp > 0) {
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(8.dp),
                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text("📈 Est. 1RM: ~${WorkoutLogic.formatNum(ref1RmDisp)} $unit", style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.Bold)
                                Row(
                                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    listOf(65, 70, 75, 80, 85, 90).forEach { pct ->
                                        val w = max(inc, ((ref1RmDisp * (pct / 100.0)) / inc).roundToInt() * inc)
                                        OutlinedButton(
                                            onClick = {
                                                onDismissMoreModal()
                                                vm.fillWeightOnNextSet(key.blockId, key.exerciseId, w)
                                            },
                                            contentPadding = PaddingValues(horizontal = 8.dp, vertical = 4.dp)
                                        ) {
                                            Text("$pct%·${WorkoutLogic.formatNum(w)}")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if (lastDaySets.isNotEmpty()) {
                        OutlinedButton(
                            onClick = {
                                onDismissMoreModal()
                                vm.copyLastSession(key.blockId, key.exerciseId)
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("📋 Copy Last Session") }
                    }
                    OutlinedButton(
                        onClick = {
                            onDismissMoreModal()
                            showPlateCalc = true
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("🏋️ Plate Calculator") }
                    OutlinedButton(
                        onClick = {
                            onDismissMoreModal()
                            vm.setSubTab(ExerciseSubTab.INFO)
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("ⓘ Info & Form") }
                    OutlinedButton(
                        onClick = {
                            onDismissMoreModal()
                            vm.addWarmupSets(key.blockId, key.exerciseId)
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("+ Warm-up Sets") }
                    OutlinedButton(
                        onClick = {
                            onDismissMoreModal()
                            showSwapPicker = true
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("⇄ Swap Exercise") }
                }
            }
        }
    }

    noteTargetSet?.let { target ->
        NoteEditorDialog(
            title = "Set Note",
            initialNote = target.notes ?: "",
            placeholder = "e.g. paused, slow eccentric, beltless",
            onDismiss = { noteTargetSet = null },
            onSave = { txt ->
                noteTargetSet = null
                vm.updateSetNote(target.id, txt)
            }
        )
    }

    if (showPlateCalc) {
        val initWt = focusedSet?.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) }
            ?: if (unit == "kg") 60.0 else 135.0
        PlateLoaderDialog(
            initialWeight = initWt,
            unit = unit,
            onDismiss = { showPlateCalc = false },
            onApplyWeight = focusedSet?.let { fs ->
                { wt ->
                    showPlateCalc = false
                    vm.updateSetWeightDisplay(fs.id, wt)
                }
            }
        )
    }

    if (showSwapPicker) {
        ExercisePickerDialog(
            title = "Swap ${exObj?.name ?: "Exercise"}",
            exercises = exercises,
            onDismiss = { showSwapPicker = false },
            onPick = { picked, _ ->
                showSwapPicker = false
                vm.swapExercise(key.blockId, key.exerciseId, picked)
            }
        )
    }
}

@Composable
private fun StepBtn(
    label: String,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    Surface(
        color = MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(10.dp),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = modifier
            .heightIn(min = 48.dp)
            .clip(RoundedCornerShape(10.dp))
            .clickable(onClick = onClick)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp)
        ) {
            Text(
                text = label,
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center
            )
        }
    }
}



@Composable
private fun PhoneViewToggleIcon(mode: LoggerLayoutMode) {
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        Box(
            modifier = Modifier
                .size(width = 18.dp, height = 24.dp)
                .border(1.75.dp, MaterialTheme.colorScheme.onSurface, RoundedCornerShape(4.dp))
                .padding(2.dp),
            contentAlignment = Alignment.Center
        ) {
            when (mode) {
                LoggerLayoutMode.FOCUS -> Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(MaterialTheme.colorScheme.primary, RoundedCornerShape(2.dp))
                )
                LoggerLayoutMode.LIST -> Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    repeat(3) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(3.dp)
                                .background(MaterialTheme.colorScheme.primary, RoundedCornerShape(1.dp))
                        )
                    }
                }
                LoggerLayoutMode.CARD -> Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .weight(1f)
                            .background(MaterialTheme.colorScheme.primary, RoundedCornerShape(1.5.dp))
                    )
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .weight(1f)
                            .background(MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.45f), RoundedCornerShape(1.5.dp))
                    )
                }
                LoggerLayoutMode.TIMER -> Box(
                    modifier = Modifier
                        .size(10.dp)
                        .border(2.dp, MaterialTheme.colorScheme.primary, CircleShape)
                )
            }
        }
        Text(
            text = mode.label,
            style = MaterialTheme.typography.labelSmall,
            fontSize = 9.sp,
            color = MaterialTheme.colorScheme.primary,
            fontWeight = FontWeight.Bold
        )
    }
}

@Composable
private fun StickyRestTimerBar(
    restState: RestTimerState,
    onAdjust: (Int) -> Unit,
    onSkip: () -> Unit
) {
    Surface(
        color = MaterialTheme.colorScheme.surfaceVariant,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.55f)),
        shadowElevation = 6.dp,
        modifier = Modifier.fillMaxWidth()
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp, vertical = 10.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text(
                    text = WorkoutLogic.formatClock(restState.remainingSec),
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.ExtraBold,
                    color = MaterialTheme.colorScheme.primary
                )
                Text(
                    text = restState.label.ifBlank { "Rest" },
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                OutlinedButton(
                    onClick = { onAdjust(-15) },
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp)
                ) { Text("−15s") }
                OutlinedButton(
                    onClick = { onAdjust(15) },
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp)
                ) { Text("+15s") }
                Button(
                    onClick = onSkip,
                    contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp)
                ) { Text("Skip") }
            }
        }
    }
}



@Composable
private fun ExerciseJumpPills(
    sessionExercises: List<Pair<String, String>>,
    activeKey: ActiveExerciseKey,
    sets: List<LoggedSetEntity>,
    onSelect: (String, String) -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState())
            .padding(horizontal = 12.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        sessionExercises.forEachIndexed { idx, (bId, eId) ->
            val exPrimary = sets.filter { it.blockId == bId && it.exerciseId == eId && it.parentSetId == null }
            val allDone = exPrimary.isNotEmpty() && exPrimary.all { it.isComplete == 1 }
            val isActive = bId == activeKey.blockId && eId == activeKey.exerciseId
            val bg = when {
                isActive -> MaterialTheme.colorScheme.primary
                allDone -> AppColors.Success.copy(alpha = 0.22f)
                else -> MaterialTheme.colorScheme.surfaceVariant
            }
            val fg = when {
                isActive -> MaterialTheme.colorScheme.onPrimary
                allDone -> AppColors.Success
                else -> MaterialTheme.colorScheme.onSurface
            }
            val borderCol = when {
                isActive -> MaterialTheme.colorScheme.primary
                allDone -> AppColors.Success
                else -> MaterialTheme.colorScheme.outline
            }
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(32.dp)
                    .clip(CircleShape)
                    .background(bg)
                    .border(1.5.dp, borderCol, CircleShape)
                    .clickable { onSelect(bId, eId) }
            ) {
                Text(
                    text = "${idx + 1}",
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Bold,
                    color = fg
                )
            }
        }
    }
}



@Composable
private fun FocusTrackView(
    vm: WorkoutLoggerViewModel,
    key: ActiveExerciseKey,
    blk: WorkoutBlockEntity?,
    exObj: ExerciseEntity?,
    exSets: List<LoggedSetEntity>,
    focusedSet: LoggedSetEntity?,
    lastDaySets: List<com.careycarroll.fitnesstrainer.data.db.PriorSetRow>,
    unit: String,
    showFanfare: Boolean,
    onCelebrate: () -> Unit,
    onOpenInfo: () -> Unit,
    onOpenMore: () -> Unit,
    onOpenSetSettings: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val primarySets = remember(exSets) { exSets.filter { it.parentSetId == null } }
    val activeSet = primarySets.find { it.id == focusedSet?.id }
        ?: primarySets.find { it.id == focusedSet?.parentSetId }
        ?: primarySets.firstOrNull { it.isComplete == 0 }
        ?: primarySets.firstOrNull()

    if (activeSet == null) {
        Box(modifier = modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Button(onClick = { vm.addSet(key.blockId, key.exerciseId) }) { Text("+ Add Set") }
        }
        return
    }

    val setIdx = primarySets.indexOfFirst { it.id == activeSet.id }.coerceAtLeast(0)
    val childSets = exSets.filter { it.parentSetId == activeSet.id }
    val isTime = (exObj?.trackingType ?: if (activeSet.durationSec != null) "time" else "weight_reps") == "time"
    val step = if (unit == "kg") 2.5 else 5.0
    val prevSt = lastDaySets.getOrNull(setIdx)
    val phWeight = prevSt?.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) }
    val phReps = prevSt?.reps
    val phDur = prevSt?.durationSec
    val curWeightDisp = activeSet.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: 0.0
    val equipList = remember(exObj?.equipment) {
        exObj?.equipment?.let {
            runCatching { kotlinx.serialization.json.Json.decodeFromString<List<String>>(it) }.getOrNull()
        } ?: emptyList()
    }
    val plateSummary = if (!isTime) WorkoutLogic.formatInlinePlates(curWeightDisp, unit, equipList) else null

    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item(key = "focus_card") {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.5.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.6f)),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            if (blk != null && blk.blockType != "straight") {
                                Text(
                                    text = blk.title ?: WorkoutLogic.blockLabel(blk.blockType),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.primary,
                                    fontWeight = FontWeight.Bold
                                )
                            }
                            Text(
                                text = exObj?.name ?: key.exerciseId,
                                style = MaterialTheme.typography.titleLarge,
                                fontWeight = FontWeight.Bold,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            IconButton(onClick = onOpenInfo) {
                                Icon(Icons.Default.Info, contentDescription = "Exercise info")
                            }
                            IconButton(onClick = onOpenMore) {
                                Icon(Icons.Default.MoreVert, contentDescription = "Exercise settings")
                            }
                        }
                    }

                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Surface(color = MaterialTheme.colorScheme.primary, shape = RoundedCornerShape(8.dp)) {
                            Text(
                                text = "${setIdx + 1}/${primarySets.size}",
                                color = MaterialTheme.colorScheme.onPrimary,
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp)
                            )
                        }
                        if (activeSet.setType == "warmup") {
                            Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = RoundedCornerShape(8.dp)) {
                                Text("Warm-up", style = MaterialTheme.typography.labelMedium, modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp))
                            }
                        }
                        if (activeSet.rir == 0.0) {
                            Surface(color = MaterialTheme.colorScheme.error.copy(alpha = 0.16f), shape = RoundedCornerShape(8.dp)) {
                                Text("Failure", color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp))
                            }
                        }
                        Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = RoundedCornerShape(8.dp)) {
                            val targetTxt = if (isTime) "${activeSet.durationSec ?: phDur ?: 60}s" else "${activeSet.reps ?: phReps ?: 8} Reps"
                            Text(targetTxt, style = MaterialTheme.typography.labelMedium, modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp))
                        }
                        Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = RoundedCornerShape(8.dp)) {
                            Text("Rest ${activeSet.restSec ?: 90}s", style = MaterialTheme.typography.labelMedium, modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp))
                        }
                    }

                    if (plateSummary != null) {
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(8.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(
                                text = "◎ $plateSummary",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp)
                            )
                        }
                    }

                    if (!isTime) {
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(
                                text = "Load ($unit)",
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.align(Alignment.CenterHorizontally)
                            )
                            Surface(
                                color = MaterialTheme.colorScheme.surfaceVariant,
                                shape = RoundedCornerShape(12.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 4.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    TextButton(onClick = { vm.stepSet(activeSet.id, "weightKg", -step) }) {
                                        Text("−", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                                    }
                                    Text(
                                        text = WorkoutLogic.formatNum(curWeightDisp).ifEmpty { "0" },
                                        style = MaterialTheme.typography.headlineSmall,
                                        fontWeight = FontWeight.Bold
                                    )
                                    TextButton(onClick = { vm.stepSet(activeSet.id, "weightKg", step) }) {
                                        Text("+", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                                    }
                                }
                            }
                        }

                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(
                                text = "Reps",
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.align(Alignment.CenterHorizontally)
                            )
                            Surface(
                                color = MaterialTheme.colorScheme.surfaceVariant,
                                shape = RoundedCornerShape(12.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 4.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    TextButton(onClick = { vm.stepSet(activeSet.id, "reps", -1.0) }) {
                                        Text("−", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                                    }
                                    Text(
                                        text = "${activeSet.reps ?: phReps ?: 0}",
                                        style = MaterialTheme.typography.headlineSmall,
                                        fontWeight = FontWeight.Bold
                                    )
                                    TextButton(onClick = { vm.stepSet(activeSet.id, "reps", 1.0) }) {
                                        Text("+", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                                    }
                                }
                            }
                        }
                    } else {
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(
                                text = "Duration (sec)",
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.align(Alignment.CenterHorizontally)
                            )
                            Surface(
                                color = MaterialTheme.colorScheme.surfaceVariant,
                                shape = RoundedCornerShape(12.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 4.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    TextButton(onClick = { vm.stepSet(activeSet.id, "durationSec", -5.0) }) {
                                        Text("−", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                                    }
                                    Text(
                                        text = "${activeSet.durationSec ?: phDur ?: 60}s",
                                        style = MaterialTheme.typography.headlineSmall,
                                        fontWeight = FontWeight.Bold
                                    )
                                    TextButton(onClick = { vm.stepSet(activeSet.id, "durationSec", 5.0) }) {
                                        Text("+", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                                    }
                                }
                            }
                        }
                    }

                    if (childSets.isNotEmpty()) {
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text("Drop / Burst Sets", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
                            childSets.forEach { child ->
                                val badge = if (child.setType == "myorep") "M${child.dropIndex ?: ""}" else "D${child.dropIndex ?: ""}"
                                InlineStepperSetRow(
                                    st = child,
                                    badge = badge,
                                    isTime = isTime,
                                    unit = unit,
                                    step = step,
                                    onStepWeight = { d -> vm.stepSet(child.id, "weightKg", d) },
                                    onStepReps = { d -> vm.stepSet(child.id, "reps", d) },
                                    onStepDur = { d -> vm.stepSet(child.id, "durationSec", d) },
                                    onToggleComplete = { checked -> vm.toggleSetComplete(child.id, checked) },
                                    onOpenSettings = { onOpenSetSettings(child.id) }
                                )
                            }
                        }
                    }

                    AnimatedVisibility(visible = showFanfare) {
                        Surface(
                            color = AppColors.Success.copy(alpha = 0.2f),
                            shape = RoundedCornerShape(10.dp),
                            border = BorderStroke(1.dp, AppColors.Success),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(
                                text = "🎉 Set Complete! Great work!",
                                color = AppColors.Success,
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                textAlign = TextAlign.Center,
                                modifier = Modifier.padding(vertical = 8.dp)
                            )
                        }
                    }

                    Button(
                        onClick = {
                            val nextChecked = activeSet.isComplete != 1
                            if (nextChecked) onCelebrate()
                            vm.toggleSetComplete(activeSet.id, nextChecked, phWeight, phReps, phDur)
                        },
                        modifier = Modifier.fillMaxWidth().heightIn(min = 52.dp)
                    ) {
                        Icon(Icons.Default.Check, contentDescription = null)
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = if (activeSet.isComplete == 1) "Completed (Tap to Undo)" else "Complete",
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.Bold
                        )
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        OutlinedButton(
                            onClick = { vm.navigateFocusSet(1) },
                            modifier = Modifier.weight(1f).heightIn(min = 46.dp)
                        ) {
                            Text("▷ Skip")
                        }
                        OutlinedButton(
                            onClick = { onOpenSetSettings(activeSet.id) },
                            modifier = Modifier.heightIn(min = 46.dp)
                        ) {
                            Icon(Icons.Default.MoreVert, contentDescription = "Set settings")
                        }
                    }
                }
            }
        }

        item(key = "focus_nav") {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                OutlinedButton(
                    onClick = { vm.navigateFocusSet(-1) },
                    modifier = Modifier.weight(1f).heightIn(min = 46.dp)
                ) {
                    Text("< Prev")
                }
                OutlinedButton(
                    onClick = { vm.navigateFocusSet(1) },
                    modifier = Modifier.weight(1f).heightIn(min = 46.dp)
                ) {
                    Text("Next >")
                }
            }
        }
    }
}



@Composable
private fun ListTrackView(
    vm: WorkoutLoggerViewModel,
    blocks: List<WorkoutBlockEntity>,
    sets: List<LoggedSetEntity>,
    exerciseMap: Map<String, ExerciseEntity>,
    activeKey: ActiveExerciseKey,
    focusedSetId: String?,
    unit: String,
    onSelectExercise: (String, String) -> Unit,
    onOpenMore: (String, String) -> Unit,
    onOpenSetSettings: (String, String, String) -> Unit,
    modifier: Modifier = Modifier
) {
    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 10.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        blocks.forEach { blk ->
            val blkSets = sets.filter { it.blockId == blk.id }
            val exIds = blkSets.map { it.exerciseId }.distinct()
            if (exIds.isEmpty()) return@forEach
            val isGrouped = WorkoutLogic.isGroupedBlockType(blk.blockType) && exIds.size > 1
            item(key = "list_blk_${blk.id}") {
                if (isGrouped) {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.06f)),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.45f)),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text(
                                text = blk.title ?: WorkoutLogic.blockLabel(blk.blockType),
                                style = MaterialTheme.typography.labelLarge,
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.primary
                            )
                            exIds.forEach { eId ->
                                ExerciseSetCard(
                                    vm = vm,
                                    blockId = blk.id,
                                    exerciseId = eId,
                                    exercise = exerciseMap[eId],
                                    exSets = blkSets.filter { it.exerciseId == eId },
                                    isCurrent = activeKey.blockId == blk.id && activeKey.exerciseId == eId,
                                    focusedSetId = focusedSetId,
                                    unit = unit,
                                    onSetCurrent = { onSelectExercise(blk.id, eId) },
                                    onOpenMore = { onOpenMore(blk.id, eId) },
                                    onOpenSetSettings = { sId -> onOpenSetSettings(blk.id, eId, sId) }
                                )
                            }
                        }
                    }
                } else {
                    val eId = exIds.first()
                    ExerciseSetCard(
                        vm = vm,
                        blockId = blk.id,
                        exerciseId = eId,
                        exercise = exerciseMap[eId],
                        exSets = blkSets.filter { it.exerciseId == eId },
                        isCurrent = activeKey.blockId == blk.id && activeKey.exerciseId == eId,
                        focusedSetId = focusedSetId,
                        unit = unit,
                        onSetCurrent = { onSelectExercise(blk.id, eId) },
                        onOpenMore = { onOpenMore(blk.id, eId) },
                        onOpenSetSettings = { sId -> onOpenSetSettings(blk.id, eId, sId) }
                    )
                }
            }
        }
        item { Spacer(modifier = Modifier.height(16.dp)) }
    }
}

@Composable
private fun CardTrackView(
    vm: WorkoutLoggerViewModel,
    key: ActiveExerciseKey,
    blk: WorkoutBlockEntity?,
    sets: List<LoggedSetEntity>,
    exerciseMap: Map<String, ExerciseEntity>,
    sessionExercises: List<Pair<String, String>>,
    focusedSetId: String?,
    unit: String,
    onSelectExercise: (String, String) -> Unit,
    onOpenMore: () -> Unit,
    onOpenSetSettings: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val curIdx = sessionExercises.indexOfFirst { it.first == key.blockId && it.second == key.exerciseId }.coerceAtLeast(0)
    val exSets = sets.filter { it.blockId == key.blockId && it.exerciseId == key.exerciseId }
    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 10.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item(key = "card_active") {
            ExerciseSetCard(
                vm = vm,
                blockId = key.blockId,
                exerciseId = key.exerciseId,
                exercise = exerciseMap[key.exerciseId],
                exSets = exSets,
                isCurrent = true,
                focusedSetId = focusedSetId,
                unit = unit,
                groupLabel = blk?.takeIf { it.blockType != "straight" }?.let { it.title ?: WorkoutLogic.blockLabel(it.blockType) },
                onSetCurrent = {},
                onOpenMore = onOpenMore,
                onOpenSetSettings = onOpenSetSettings
            )
        }
        if (sessionExercises.size > 1) {
            item(key = "card_nav") {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(
                        onClick = {
                            val prev = sessionExercises[(curIdx - 1).coerceAtLeast(0)]
                            onSelectExercise(prev.first, prev.second)
                        },
                        enabled = curIdx > 0,
                        modifier = Modifier.weight(1f)
                    ) { Text("< Prev Exercise") }
                    OutlinedButton(
                        onClick = {
                            val next = sessionExercises[(curIdx + 1).coerceAtMost(sessionExercises.lastIndex)]
                            onSelectExercise(next.first, next.second)
                        },
                        enabled = curIdx < sessionExercises.lastIndex,
                        modifier = Modifier.weight(1f)
                    ) { Text("Next Exercise >") }
                }
            }
        }
    }
}



@Composable
private fun ExerciseSetCard(
    vm: WorkoutLoggerViewModel,
    blockId: String,
    exerciseId: String,
    exercise: ExerciseEntity?,
    exSets: List<LoggedSetEntity>,
    isCurrent: Boolean,
    focusedSetId: String?,
    unit: String,
    groupLabel: String? = null,
    onSetCurrent: () -> Unit,
    onOpenMore: () -> Unit,
    onOpenSetSettings: (String) -> Unit
) {
    val isTime = (exercise?.trackingType ?: if (exSets.firstOrNull()?.durationSec != null) "time" else "weight_reps") == "time"
    val step = if (unit == "kg") 2.5 else 5.0

    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(if (isCurrent) 1.5.dp else 1.dp, if (isCurrent) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline),
        modifier = Modifier.fillMaxWidth()
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f).clickable(onClick = onSetCurrent)) {
                    if (groupLabel != null) {
                        Text(groupLabel, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                    }
                    Text(
                        text = exercise?.name ?: exerciseId,
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                IconButton(onClick = onOpenMore) {
                    Icon(Icons.Default.MoreVert, contentDescription = "Exercise options")
                }
            }

            var workNum = 0
            var lastShownWeightDisp: Double? = null
            exSets.forEach { st ->
                val isDrop = st.setType == "drop" && st.parentSetId != null
                val isMyo = st.setType == "myorep" && st.parentSetId != null
                val isWarm = st.setType == "warmup"
                if (!isDrop && !isMyo && !isWarm) workNum += 1
                val badge = when {
                    isMyo -> "M${st.dropIndex ?: ""}"
                    isDrop -> "D${st.dropIndex ?: ""}"
                    isWarm -> "W"
                    else -> "$workNum"
                }

                InlineStepperSetRow(
                    st = st,
                    badge = badge,
                    isTime = isTime,
                    unit = unit,
                    step = step,
                    isFocused = focusedSetId == st.id,
                    onStepWeight = { d -> vm.stepSet(st.id, "weightKg", d) },
                    onStepReps = { d -> vm.stepSet(st.id, "reps", d) },
                    onStepDur = { d -> vm.stepSet(st.id, "durationSec", d) },
                    onToggleComplete = { checked -> vm.toggleSetComplete(st.id, checked) },
                    onOpenSettings = { onOpenSetSettings(st.id) }
                )

                if (!isTime && st.weightKg != null) {
                    val wtDisp = WorkoutLogic.kgToDisplay(st.weightKg, unit)
                    val changed = lastShownWeightDisp == null || kotlin.math.abs(wtDisp - lastShownWeightDisp!!) > 0.05
                    if (changed) {
                        val cardEquipList = remember(exercise?.equipment) {
                            exercise?.equipment?.let {
                                runCatching { kotlinx.serialization.json.Json.decodeFromString<List<String>>(it) }.getOrNull()
                            } ?: emptyList()
                        }
                        val plates = WorkoutLogic.formatInlinePlates(wtDisp, unit, cardEquipList)
                        if (plates != null) {
                            val delta = lastShownWeightDisp?.let { wtDisp - it }
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(
                                    text = "◎ $plates",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                                if (delta != null && kotlin.math.abs(delta) > 0.05) {
                                    val sign = if (delta > 0) "+" else ""
                                    Text(
                                        text = "$sign${WorkoutLogic.formatNum(delta)}",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = MaterialTheme.colorScheme.primary,
                                        fontWeight = FontWeight.Bold
                                    )
                                }
                            }
                        }
                        lastShownWeightDisp = wtDisp
                    }
                }
            }

            TextButton(onClick = { vm.addSet(blockId, exerciseId) }) {
                Text("+ Add Set")
            }
        }
    }
}



@Composable
private fun InlineStepperSetRow(
    st: LoggedSetEntity,
    badge: String,
    isTime: Boolean,
    unit: String,
    step: Double,
    isFocused: Boolean = false,
    onStepWeight: (Double) -> Unit,
    onStepReps: (Double) -> Unit,
    onStepDur: (Double) -> Unit,
    onToggleComplete: (Boolean) -> Unit,
    onOpenSettings: () -> Unit
) {
    val wtDisp = st.weightKg?.let { WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(it, unit)) }?.ifEmpty { "0" } ?: "0"
    val repsTxt = (st.reps ?: 0).toString()
    val durTxt = "${st.durationSec ?: 60}s"
    val done = st.isComplete == 1

    Surface(
        color = if (done) AppColors.Success.copy(alpha = 0.08f) else if (isFocused) MaterialTheme.colorScheme.primary.copy(alpha = 0.08f) else MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(10.dp),
        border = BorderStroke(1.dp, if (isFocused) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline),
        modifier = Modifier.fillMaxWidth()
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(28.dp)
                    .clip(CircleShape)
                    .background(if (done) AppColors.Success else MaterialTheme.colorScheme.surface)
                    .border(1.dp, if (done) AppColors.Success else MaterialTheme.colorScheme.outline, CircleShape)
                    .clickable(onClick = onOpenSettings)
            ) {
                Text(
                    text = badge,
                    style = MaterialTheme.typography.labelSmall,
                    fontWeight = FontWeight.Bold,
                    color = if (done) Color.White else MaterialTheme.colorScheme.onSurface
                )
            }

            if (!isTime) {
                Surface(
                    color = MaterialTheme.colorScheme.surface,
                    shape = RoundedCornerShape(8.dp),
                    modifier = Modifier.weight(1.15f)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 2.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("−", modifier = Modifier.clickable { onStepWeight(-step) }.padding(horizontal = 8.dp, vertical = 6.dp), fontWeight = FontWeight.Bold)
                        Text(wtDisp, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Bold)
                        Text("+", modifier = Modifier.clickable { onStepWeight(step) }.padding(horizontal = 8.dp, vertical = 6.dp), fontWeight = FontWeight.Bold)
                    }
                }
                Surface(
                    color = MaterialTheme.colorScheme.surface,
                    shape = RoundedCornerShape(8.dp),
                    modifier = Modifier.weight(0.95f)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 2.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("−", modifier = Modifier.clickable { onStepReps(-1.0) }.padding(horizontal = 8.dp, vertical = 6.dp), fontWeight = FontWeight.Bold)
                        Text(repsTxt, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Bold)
                        Text("+", modifier = Modifier.clickable { onStepReps(1.0) }.padding(horizontal = 8.dp, vertical = 6.dp), fontWeight = FontWeight.Bold)
                    }
                }
            } else {
                Surface(
                    color = MaterialTheme.colorScheme.surface,
                    shape = RoundedCornerShape(8.dp),
                    modifier = Modifier.weight(2.1f)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("−5s", modifier = Modifier.clickable { onStepDur(-5.0) }.padding(horizontal = 8.dp, vertical = 6.dp), fontWeight = FontWeight.Bold)
                        Text(durTxt, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Bold)
                        Text("+5s", modifier = Modifier.clickable { onStepDur(5.0) }.padding(horizontal = 8.dp, vertical = 6.dp), fontWeight = FontWeight.Bold)
                    }
                }
            }

            IconButton(onClick = onOpenSettings, modifier = Modifier.size(28.dp)) {
                Icon(Icons.Default.MoreVert, contentDescription = "Set options", modifier = Modifier.size(16.dp))
            }

            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(32.dp)
                    .clip(CircleShape)
                    .background(if (done) AppColors.Success else Color.Transparent)
                    .border(2.dp, if (done) AppColors.Success else MaterialTheme.colorScheme.outline, CircleShape)
                    .clickable { onToggleComplete(!done) }
            ) {
                if (done) {
                    Icon(Icons.Default.Check, contentDescription = "Completed", tint = Color.White, modifier = Modifier.size(18.dp))
                }
            }
        }
    }
}



@Composable
private fun CompactBoxInput(
    value: String,
    placeholder: String,
    onCommit: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    Surface(
        color = MaterialTheme.colorScheme.surface,
        shape = RoundedCornerShape(6.dp),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = modifier.height(34.dp)
    ) {
        Box(contentAlignment = Alignment.Center, modifier = Modifier.padding(horizontal = 4.dp)) {
            if (value.isEmpty()) {
                Text(
                    text = placeholder,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.6f),
                    textAlign = TextAlign.Center
                )
            }
            BasicTextField(
                value = value,
                onValueChange = onCommit,
                singleLine = true,
                textStyle = TextStyle(
                    color = MaterialTheme.colorScheme.onSurface,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Medium,
                    textAlign = TextAlign.Center
                ),
                cursorBrush = SolidColor(MaterialTheme.colorScheme.primary),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}

@Composable
private fun TimerTrackView(
    vm: WorkoutLoggerViewModel,
    key: ActiveExerciseKey,
    blk: WorkoutBlockEntity?,
    exObj: ExerciseEntity?,
    sets: List<LoggedSetEntity>,
    exerciseMap: Map<String, ExerciseEntity>,
    wodTimer: WodTimerState,
    wodElapsedSec: Int,
    restState: RestTimerState,
    onOpenMore: () -> Unit,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val blkSets = sets.filter { it.blockId == key.blockId }
    val isCond = blk != null && blk.blockType in WorkoutLogic.COND_BLOCK_TYPES

    if (isCond && blk != null) {
        val byEx = blkSets.filter { it.setType != "warmup" && it.parentSetId == null }
            .groupBy { it.exerciseId }.values.toList()
        val maxLen = byEx.maxOfOrNull { it.size } ?: 0
        val roundLabels = buildList {
            for (r in 0 until maxLen) {
                for (list in byEx) {
                    val st = list.getOrNull(r) ?: continue
                    val repTxt = st.reps?.let { "$it " } ?: st.durationSec?.let { "${it}s " } ?: ""
                    add("$repTxt${exerciseMap[st.exerciseId]?.name ?: st.exerciseId}")
                }
            }
        }
        val movements = byEx.mapNotNull { list ->
            val st = list.firstOrNull() ?: return@mapNotNull null
            val repTxt = st.reps?.let { "$it " } ?: st.durationSec?.let { "${it}s " } ?: ""
            "$repTxt${exerciseMap[st.exerciseId]?.name ?: st.exerciseId}"
        }
        val firstTimed = blkSets.firstOrNull { it.setType != "warmup" && it.durationSec != null && it.durationSec > 0 }
        val workSec = firstTimed?.durationSec
        val restSec = firstTimed?.restSec ?: 0
        val isActiveBlock = wodTimer.blockId == blk.id
        val isPrep = isActiveBlock && wodTimer.prepRemainingSec > 0
        val elapsed = if (isActiveBlock) wodElapsedSec else (blk.durationSec ?: 0)
        val running = isActiveBlock && wodTimer.running
        val wst = WorkoutLogic.computeConditioningState(
            mode = blk.blockType,
            elapsedSec = elapsed,
            roundsTarget = blk.roundsTarget,
            timeCapSec = blk.timeCapSec,
            movements = movements,
            roundLabels = roundLabels,
            intervalWorkSec = workSec,
            intervalRestSec = restSec
        )

        Column(
            modifier = modifier
                .fillMaxSize()
                .padding(horizontal = 14.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.5.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.65f)),
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(18.dp),
                    verticalArrangement = Arrangement.SpaceBetween,
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = if (isPrep) "GET READY" else wst.totalRounds?.let { "${blk.blockType.uppercase()} · Round ${wst.currentRound} / $it" }
                                ?: blk.blockType.uppercase(),
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.Bold,
                            color = MaterialTheme.colorScheme.primary
                        )
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text(
                                text = "Total ${wst.totalClock}",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                            IconButton(onClick = onOpenMore, modifier = Modifier.size(28.dp)) {
                                Icon(Icons.Default.MoreVert, contentDescription = "Options")
                            }
                        }
                    }

                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(
                            text = if (isPrep) "${wodTimer.prepRemainingSec}" else wst.displayClock,
                            fontSize = 68.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = if (isPrep) AppColors.Warn else if (wst.completed) AppColors.Success else MaterialTheme.colorScheme.primary
                        )
                        val cycleText = when {
                            workSec != null -> "Work ${workSec}s · Rest ${restSec}s"
                            else -> "Rest ${firstTimed?.restSec ?: blkSets.firstOrNull()?.restSec ?: 0}s"
                        }
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(8.dp)
                        ) {
                            Text(
                                text = cycleText,
                                style = MaterialTheme.typography.labelLarge,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp)
                            )
                        }
                    }

                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Text("NOW", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text(
                            text = wst.currentMovement,
                            style = MaterialTheme.typography.headlineSmall,
                            fontWeight = FontWeight.Bold,
                            textAlign = TextAlign.Center
                        )
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(10.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 10.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("NEXT", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, fontWeight = FontWeight.Bold)
                                Text(
                                    text = wst.nextMovement,
                                    style = MaterialTheme.typography.bodyMedium,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.padding(start = 10.dp)
                                )
                            }
                        }
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Button(
                            onClick = { vm.toggleWodTimer(blk.id) },
                            modifier = Modifier.weight(1.4f).heightIn(min = 50.dp)
                        ) {
                            Text(
                                text = if (running) "⏸ Pause" else if (elapsed > 0) "▶ Resume" else "▶ Start",
                                style = MaterialTheme.typography.titleMedium,
                                fontWeight = FontWeight.Bold
                            )
                        }
                        OutlinedButton(
                            onClick = vm::resetWodTimer,
                            modifier = Modifier.weight(1f).heightIn(min = 50.dp)
                        ) { Text("Reset") }
                    }
                }
            }
        }
    } else {
        val exSets = blkSets.filter { it.exerciseId == key.exerciseId && it.parentSetId == null }
        val activeSet = exSets.firstOrNull { it.isComplete == 0 } ?: exSets.firstOrNull()
        val nextExId = sets.map { it.blockId to it.exerciseId }.distinct()
            .let { list ->
                val idx = list.indexOfFirst { it.first == key.blockId && it.second == key.exerciseId }
                if (idx >= 0 && idx + 1 < list.size) list[idx + 1].second else null
            }
        val workSec = activeSet?.durationSec
        val restSec = activeSet?.restSec ?: 90
        val clockText = if (restState.active) WorkoutLogic.formatClock(restState.remainingSec) else WorkoutLogic.formatClock(workSec ?: restSec)

        Column(
            modifier = modifier
                .fillMaxSize()
                .padding(horizontal = 14.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.5.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.65f)),
                modifier = Modifier.fillMaxWidth().weight(1f)
            ) {
                Column(
                    modifier = Modifier.fillMaxSize().padding(18.dp),
                    verticalArrangement = Arrangement.SpaceBetween,
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = if (restState.active) "RESTING" else "READY",
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.Bold,
                            color = MaterialTheme.colorScheme.primary
                        )
                        IconButton(onClick = onOpenMore, modifier = Modifier.size(28.dp)) {
                            Icon(Icons.Default.MoreVert, contentDescription = "Options")
                        }
                    }

                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(
                            text = clockText,
                            fontSize = 68.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = MaterialTheme.colorScheme.primary
                        )
                        Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = RoundedCornerShape(8.dp)) {
                            val cycle = if (workSec != null) "Work ${workSec}s · Rest ${restSec}s" else "${activeSet?.reps ?: 8} reps · Rest ${restSec}s"
                            Text(cycle, style = MaterialTheme.typography.labelLarge, modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp))
                        }
                    }

                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Text("NOW", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text(
                            text = exObj?.name ?: key.exerciseId,
                            style = MaterialTheme.typography.headlineSmall,
                            fontWeight = FontWeight.Bold,
                            textAlign = TextAlign.Center
                        )
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(10.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 10.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("NEXT", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, fontWeight = FontWeight.Bold)
                                Text(
                                    text = nextExId?.let { exerciseMap[it]?.name ?: it } ?: "Finish Workout",
                                    style = MaterialTheme.typography.bodyMedium,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.padding(start = 10.dp)
                                )
                            }
                        }
                    }

                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        if (activeSet != null) {
                            Button(
                                onClick = { vm.toggleSetComplete(activeSet.id, true) },
                                modifier = Modifier.weight(1.4f).heightIn(min = 50.dp)
                            ) {
                                Text("✓ Complete Set", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                            }
                        }
                        OutlinedButton(
                            onClick = { RestTimerService.start(context, restSec, "Rest (${exObj?.name ?: ""})") },
                            modifier = Modifier.weight(1f).heightIn(min = 50.dp)
                        ) { Text("▶ Rest") }
                    }
                }
            }
        }
    }
}
