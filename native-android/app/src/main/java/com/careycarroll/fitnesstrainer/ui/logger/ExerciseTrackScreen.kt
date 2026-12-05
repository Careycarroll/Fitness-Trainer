package com.careycarroll.fitnesstrainer.ui.logger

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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.PrimaryTabRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.ui.platform.LocalContext
import com.careycarroll.fitnesstrainer.timer.RestTimerService
import com.careycarroll.fitnesstrainer.timer.RestTimerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.data.db.LoggedSetEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.catalog.ExerciseAnimationCard
import com.careycarroll.fitnesstrainer.ui.theme.AppColors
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
    val editingSet = exSets.find { it.id == editingSetId }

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
            if (timerDrawerOpen || restState.active) {
                Surface(
                    color = MaterialTheme.colorScheme.surfaceVariant,
                    shape = RoundedCornerShape(16.dp),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp)
                    ) {
                        Text(
                            text = if (restState.active) WorkoutLogic.formatClock(restState.remainingSec) else "Rest 60s",
                            style = MaterialTheme.typography.labelMedium,
                            fontWeight = FontWeight.Bold
                        )
                        if (restState.active) {
                            TextButton(
                                onClick = { RestTimerService.adjust(context, 15) },
                                contentPadding = PaddingValues(horizontal = 4.dp)
                            ) { Text("+15s") }
                            TextButton(
                                onClick = { RestTimerService.skip(context) },
                                contentPadding = PaddingValues(horizontal = 4.dp)
                            ) { Text("Skip") }
                        } else {
                            TextButton(
                                onClick = { RestTimerService.start(context, 60, "Rest") },
                                contentPadding = PaddingValues(horizontal = 4.dp)
                            ) { Text("▶") }
                        }
                    }
                }
            }
            IconButton(onClick = onToggleTimerDrawer) { Text("⏱️") }
            IconButton(onClick = onOpenMoreModal) { Text("⋮", fontWeight = FontWeight.Bold) }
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
        val isTime = (exObj?.trackingType ?: if (exSets.firstOrNull()?.durationSec != null) "time" else "weight_reps") == "time"
        val sharedRest = exSets.firstOrNull { it.setType != "warmup" }?.restSec ?: exSets.firstOrNull()?.restSec ?: 90
        var restText by remember(key, sharedRest) { mutableStateOf(sharedRest.toString()) }

        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 10.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            if (blk != null && (blk.blockType != "straight" || partnerIds.isNotEmpty())) {
                item(key = "group_bar") {
                    Surface(
                        color = MaterialTheme.colorScheme.surfaceVariant,
                        shape = RoundedCornerShape(8.dp),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        FlowRow(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Text(
                                text = blk.title ?: WorkoutLogic.blockLabel(blk.blockType),
                                style = MaterialTheme.typography.labelLarge,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.align(Alignment.CenterVertically)
                            )
                            partnerIds.forEach { pId ->
                                OutlinedButton(
                                    onClick = { vm.selectExercise(blk.id, pId) },
                                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp)
                                ) {
                                    Text("⇄ ${exerciseMap[pId]?.name ?: pId}", maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                            }
                        }
                    }
                }
            }

            item(key = "meta_bar") {
                Surface(
                    color = MaterialTheme.colorScheme.surface,
                    shape = RoundedCornerShape(10.dp),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 10.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        val lastSummary = if (lastDaySets.isEmpty()) {
                            "No prior history"
                        } else {
                            "Last: " + lastDaySets.take(4).joinToString(", ") {
                                it.durationSec?.let { d -> "${d}s" }
                                    ?: "${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(it.weightKg, unit)).ifEmpty { "0" }}×${it.reps ?: 0}"
                            }
                        }
                        Text(
                            text = lastSummary,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f)
                        )
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text("Rest", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            CompactBoxInput(
                                value = restText,
                                placeholder = "90",
                                onCommit = { txt ->
                                    restText = txt
                                    val sec = txt.toIntOrNull()?.coerceAtLeast(0) ?: 90
                                    vm.updateExerciseRest(key.blockId, key.exerciseId, sec)
                                },
                                modifier = Modifier.width(46.dp)
                            )
                            Text("s", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            }

            if (!statusMsg.isNullOrBlank()) {
                item(key = "status") {
                    Text(
                        text = statusMsg!!,
                        color = MaterialTheme.colorScheme.primary,
                        style = MaterialTheme.typography.bodySmall,
                        fontWeight = FontWeight.SemiBold
                    )
                }
            }

            item(key = "thead") {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Text("#", modifier = Modifier.width(34.dp), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Text(if (isTime) "SEC" else unit.uppercase(), modifier = Modifier.weight(1.1f), textAlign = TextAlign.Center, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    if (!isTime) {
                        Text("REPS", modifier = Modifier.weight(0.9f), textAlign = TextAlign.Center, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Text("RIR", modifier = Modifier.weight(0.75f), textAlign = TextAlign.Center, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Text("📝", modifier = Modifier.width(34.dp), textAlign = TextAlign.Center, style = MaterialTheme.typography.labelSmall)
                    Text("✓", modifier = Modifier.width(32.dp), textAlign = TextAlign.Center, style = MaterialTheme.typography.labelSmall)
                }
            }

            var workNum = 0
            itemsIndexed(exSets, key = { _, s -> s.id }) { _, st ->
                val isDrop = st.setType == "drop" && st.parentSetId != null
                val isMyo = st.setType == "myorep" && st.parentSetId != null
                val isChild = isDrop || isMyo
                val isWarm = st.setType == "warmup"
                if (!isChild && !isWarm) workNum += 1
                val badge = when {
                    isMyo -> "M${st.dropIndex ?: ""}"
                    isDrop -> "D${st.dropIndex ?: ""}"
                    isWarm -> "W"
                    else -> "S$workNum"
                }
                val prevSt = if (!isChild && !isWarm) lastDaySets.getOrNull(workNum - 1) else null
                val phWeight = prevSt?.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) }
                val phReps = prevSt?.reps
                val phDur = prevSt?.durationSec
                val isFocused = focusedSet?.id == st.id

                CompactSetRow(
                    st = st,
                    badge = badge,
                    isTime = isTime,
                    unit = unit,
                    isFocused = isFocused,
                    phWeight = phWeight,
                    phReps = phReps,
                    phDur = phDur,
                    onFocus = {
                        vm.setFocusedSet(st.id)
                        editingSetId = st.id
                    },
                    onWeightChange = { v -> vm.updateSetWeightDisplay(st.id, v) },
                    onRepsChange = { v -> vm.updateSetReps(st.id, v) },
                    onDurChange = { v -> vm.updateSetDuration(st.id, v) },
                    onRirChange = { v -> vm.updateSetRir(st.id, v) },
                    onOpenNote = { noteTargetSet = st },
                    onToggleComplete = { checked ->
                        vm.toggleSetComplete(st.id, checked, phWeight, phReps, phDur)
                    }
                )
            }

            item(key = "add_set") {
                Button(
                    onClick = { vm.addSet(key.blockId, key.exerciseId) },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("+ Add Set")
                }
            }

            item { Spacer(modifier = Modifier.height(24.dp)) }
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
        val eBadge = when {
            editingSet.setType == "myorep" -> "M${editingSet.dropIndex ?: ""}"
            editingSet.setType == "drop" -> "D${editingSet.dropIndex ?: ""}"
            editingSet.setType == "warmup" -> "W"
            else -> "S${if (eIdx >= 0) eIdx + 1 else 1}"
        }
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
                Text("RIR", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    StepBtn("−0.5 RIR", modifier = Modifier.weight(1f)) {
                        vm.updateSetRir(editingSet.id, max(0.0, curRir - 0.5))
                    }
                    StepBtn("+0.5 RIR", modifier = Modifier.weight(1f)) {
                        vm.updateSetRir(editingSet.id, curRir + 0.5)
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (!isTimeEdit && editingSet.setType == "working" && editingSet.parentSetId == null) {
                        OutlinedButton(
                            onClick = {
                                vm.addDropSet(editingSet.id)
                                editingSetId = null
                            },
                            modifier = Modifier.weight(1f)
                        ) { Text("+Drop") }
                    }
                    if (!isTimeEdit && (editingSet.setType == "working" || editingSet.setType == "myorep")) {
                        OutlinedButton(
                            onClick = {
                                vm.addMyoRepSet(editingSet.parentSetId ?: editingSet.id)
                                editingSetId = null
                            },
                            modifier = Modifier.weight(1f)
                        ) { Text("+Myo") }
                    }
                    OutlinedButton(
                        onClick = {
                            noteTargetSet = editingSet
                            editingSetId = null
                        },
                        modifier = Modifier.weight(1f)
                    ) { Text("📝 Note") }
                    OutlinedButton(
                        onClick = {
                            vm.deleteSet(editingSet.id)
                            editingSetId = null
                        },
                        modifier = Modifier.weight(1f)
                    ) { Text("Delete", color = MaterialTheme.colorScheme.error) }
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
private fun CompactSetRow(
    st: LoggedSetEntity,
    badge: String,
    isTime: Boolean,
    unit: String,
    isFocused: Boolean,
    phWeight: Double?,
    phReps: Int?,
    phDur: Int?,
    onFocus: () -> Unit,
    onWeightChange: (Double?) -> Unit,
    onRepsChange: (Int?) -> Unit,
    onDurChange: (Int?) -> Unit,
    onRirChange: (Double?) -> Unit,
    onOpenNote: () -> Unit,
    onToggleComplete: (Boolean) -> Unit
) {
    val wtInit = st.weightKg?.let { WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(it, unit)) } ?: ""
    val repsInit = st.reps?.toString() ?: ""
    val durInit = st.durationSec?.toString() ?: ""
    val rirInit = st.rir?.let { WorkoutLogic.formatNum(it) } ?: ""

    var wtText by remember(st.id, st.weightKg) { mutableStateOf(wtInit) }
    var repsText by remember(st.id, st.reps) { mutableStateOf(repsInit) }
    var durText by remember(st.id, st.durationSec) { mutableStateOf(durInit) }
    var rirText by remember(st.id, st.rir) { mutableStateOf(rirInit) }

    val borderColor = if (isFocused) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline
    val bgColor = if (isFocused) MaterialTheme.colorScheme.primary.copy(alpha = 0.1f) else MaterialTheme.colorScheme.surfaceVariant

    Surface(
        color = bgColor,
        shape = RoundedCornerShape(8.dp),
        border = BorderStroke(if (isFocused) 1.5.dp else 1.dp, borderColor),
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onFocus)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 6.dp, vertical = 5.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Box(
                modifier = Modifier
                    .width(34.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(MaterialTheme.colorScheme.surface)
                    .border(1.dp, MaterialTheme.colorScheme.outline, RoundedCornerShape(6.dp))
                    .padding(vertical = 4.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(badge, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold)
            }

            if (!isTime) {
                CompactBoxInput(
                    value = wtText,
                    placeholder = phWeight?.let { WorkoutLogic.formatNum(it) } ?: "0",
                    onCommit = { t ->
                        wtText = t
                        onWeightChange(t.toDoubleOrNull())
                    },
                    modifier = Modifier.weight(1.1f)
                )
                CompactBoxInput(
                    value = repsText,
                    placeholder = phReps?.toString() ?: "0",
                    onCommit = { t ->
                        repsText = t
                        onRepsChange(t.toIntOrNull())
                    },
                    modifier = Modifier.weight(0.9f)
                )
            } else {
                CompactBoxInput(
                    value = durText,
                    placeholder = phDur?.toString() ?: "60",
                    onCommit = { t ->
                        durText = t
                        onDurChange(t.toIntOrNull())
                    },
                    modifier = Modifier.weight(1.1f)
                )
            }

            CompactBoxInput(
                value = rirText,
                placeholder = "—",
                onCommit = { t ->
                    rirText = t
                    onRirChange(t.toDoubleOrNull())
                },
                modifier = Modifier.weight(0.75f)
            )

            Surface(
                color = if (!st.notes.isNullOrBlank()) MaterialTheme.colorScheme.primary.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surface,
                shape = RoundedCornerShape(6.dp),
                border = BorderStroke(1.dp, if (!st.notes.isNullOrBlank()) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline),
                modifier = Modifier
                    .width(34.dp)
                    .height(32.dp)
                    .clickable(onClick = onOpenNote)
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Text("📝", fontSize = 13.sp)
                }
            }

            Box(modifier = Modifier.width(32.dp), contentAlignment = Alignment.Center) {
                Checkbox(
                    checked = st.isComplete == 1,
                    onCheckedChange = onToggleComplete
                )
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
