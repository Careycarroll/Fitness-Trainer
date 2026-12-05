package com.careycarroll.fitnesstrainer.ui.logger

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.data.db.LoggedSetEntity
import com.careycarroll.fitnesstrainer.data.db.WorkoutBlockEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.theme.AppColors

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
fun WorkoutOverviewScreen(
    vm: WorkoutLoggerViewModel,
    modifier: Modifier = Modifier
) {
    val session by vm.session.collectAsStateWithLifecycle()
    val blocks by vm.blocks.collectAsStateWithLifecycle()
    val sets by vm.sets.collectAsStateWithLifecycle()
    val exercises by vm.allExercises.collectAsStateWithLifecycle()
    val exerciseMap by vm.exerciseMap.collectAsStateWithLifecycle()
    val editOrder by vm.editOrder.collectAsStateWithLifecycle()
    val selectedBlockIds by vm.selectedBlockIds.collectAsStateWithLifecycle()
    val statusMsg by vm.statusMsg.collectAsStateWithLifecycle()
    val unit by vm.unit.collectAsStateWithLifecycle()
    val wodTimer by vm.wodTimer.collectAsStateWithLifecycle()
    val wodElapsedSec by vm.wodElapsedSec.collectAsStateWithLifecycle()
    val editingTemplateId by vm.editingTemplateId.collectAsStateWithLifecycle()
    val isTemplateEdit = editingTemplateId != null

    var showAddExercise by remember { mutableStateOf(false) }
    var showNoteModal by remember { mutableStateOf(false) }
    var showSaveTemplate by remember { mutableStateOf(false) }
    var selectedGroupType by remember { mutableStateOf("superset") }
    var showGroupTypeSheet by remember { mutableStateOf(false) }
    var editingGroupBlock by remember { mutableStateOf<WorkoutBlockEntity?>(null) }
    var locationText by remember(session?.id) { mutableStateOf(session?.location ?: "") }

    val activeSess = session ?: return

    Box(modifier = modifier.fillMaxSize()) {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item(key = "head_card") {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        if (!isTemplateEdit) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                OutlinedTextField(
                                    value = locationText,
                                    onValueChange = {
                                        locationText = it
                                        vm.updateSessionLocation(it)
                                    },
                                    placeholder = { Text("📍 Location / Gym") },
                                    singleLine = true,
                                    modifier = Modifier.weight(1f)
                                )
                                Button(onClick = vm::startOrFinishSession) {
                                    Text(if (activeSess.status == "planned") "▶ Start" else "✓ Finish")
                                }
                            }
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            OutlinedButton(
                                onClick = { showNoteModal = true },
                                modifier = Modifier.weight(1f)
                            ) {
                                Text(if (!activeSess.notes.isNullOrBlank()) "📝 Notes ✓" else "📝 Notes", maxLines = 1)
                            }
                            OutlinedButton(
                                onClick = vm::toggleEditOrder,
                                modifier = Modifier.weight(1f)
                            ) {
                                Text(if (editOrder) "✓ Done" else "✎ Edit", maxLines = 1)
                            }
                            if (isTemplateEdit) {
                                Button(
                                    onClick = vm::saveEditedTemplate,
                                    modifier = Modifier.weight(1f)
                                ) {
                                    Text("💾 Save", maxLines = 1)
                                }
                            } else {
                                OutlinedButton(
                                    onClick = { showSaveTemplate = true },
                                    modifier = Modifier.weight(1f)
                                ) {
                                    Text("💾 Save", maxLines = 1)
                                }
                            }
                        }

                        if (editOrder) {
                            Surface(
                                color = MaterialTheme.colorScheme.primary.copy(alpha = 0.1f),
                                shape = RoundedCornerShape(8.dp),
                                border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.4f)),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                FlowRow(
                                    modifier = Modifier.padding(8.dp),
                                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                                    verticalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    Text("${selectedBlockIds.size} selected", style = MaterialTheme.typography.bodySmall)
                                    OutlinedButton(onClick = { showGroupTypeSheet = true }) {
                                        Text("${WorkoutLogic.blockLabel(selectedGroupType)} ▾")
                                    }
                                    Button(
                                        onClick = { vm.groupSelectedBlocks(selectedGroupType) },
                                        enabled = selectedBlockIds.size >= 2
                                    ) {
                                        Text("🔗 Group")
                                    }
                                    if (selectedBlockIds.isNotEmpty()) {
                                        TextButton(onClick = vm::clearBlockSelection) { Text("Clear") }
                                    }
                                }
                            }
                        }

                    if (!statusMsg.isNullOrBlank()) {
                        Text(
                            text = statusMsg!!,
                            color = MaterialTheme.colorScheme.primary,
                            style = MaterialTheme.typography.bodySmall,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                }
            }
        }

        if (blocks.isEmpty()) {
            item(key = "empty_blocks") {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Text(
                        text = "No exercises yet — tap + Add Exercise above.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(16.dp)
                    )
                }
            }
        } else {
            val groupColorByBlockId = buildMap {
                var idx = 0
                for (b in blocks) {
                    val count = sets.filter { it.blockId == b.id }.map { it.exerciseId }.distinct().size
                    if (WorkoutLogic.isGroupedBlockType(b.blockType) && count > 1) {
                        put(b.id, AppColors.GroupPaletteDark[idx++ % AppColors.GroupPaletteDark.size])
                    }
                }
            }
            itemsIndexed(blocks, key = { _, b -> b.id }) { bIdx, blk ->
                val blkSets = sets.filter { it.blockId == blk.id }
                val exIds = blkSets.map { it.exerciseId }.distinct()
                if (exIds.isEmpty()) return@itemsIndexed
                val isGrouped = WorkoutLogic.isGroupedBlockType(blk.blockType) && exIds.size > 1
                val groupColor = if (isGrouped) groupColorByBlockId[blk.id] else null

                if (isGrouped && groupColor != null) {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = groupColor.copy(alpha = 0.08f)),
                        border = BorderStroke(1.dp, groupColor.copy(alpha = 0.55f)),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                val grpTitle = blk.title ?: if (blk.blockType == "superset") {
                                    "${if (exIds.size >= 3) "Giant Set" else "Superset"} (${exIds.size})"
                                } else {
                                    "${WorkoutLogic.blockLabel(blk.blockType)} (${exIds.size})"
                                }
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    Surface(color = groupColor.copy(alpha = 0.22f), shape = RoundedCornerShape(6.dp)) {
                                        Text(
                                            text = grpTitle,
                                            color = groupColor,
                                            style = MaterialTheme.typography.labelMedium,
                                            fontWeight = FontWeight.Bold,
                                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp)
                                        )
                                    }
                                    IconButton(
                                        onClick = { editingGroupBlock = blk },
                                        modifier = Modifier.size(28.dp)
                                    ) {
                                        Icon(
                                            imageVector = Icons.Default.Edit,
                                            contentDescription = "Group settings",
                                            tint = groupColor,
                                            modifier = Modifier.size(16.dp)
                                        )
                                    }
                                }
                                if (editOrder) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Checkbox(
                                            checked = blk.id in selectedBlockIds,
                                            onCheckedChange = { vm.toggleBlockSelection(blk.id) }
                                        )
                                        TextButton(onClick = { vm.moveBlock(blk.id, -1) }, enabled = bIdx > 0) { Text("↑") }
                                        TextButton(onClick = { vm.moveBlock(blk.id, 1) }, enabled = bIdx < blocks.lastIndex) { Text("↓") }
                                    }
                                }
                            }

                            if (blk.blockType in WorkoutLogic.COND_BLOCK_TYPES) {
                                WodGroupPanel(
                                    blk = blk,
                                    blkSets = blkSets,
                                    exerciseNames = exerciseMap.mapValues { it.value.name },
                                    isActive = wodTimer.blockId == blk.id || (wodTimer.blockId == null && bIdx == 0),
                                    running = wodTimer.blockId == blk.id && wodTimer.running,
                                    elapsedSec = if (wodTimer.blockId == blk.id) wodElapsedSec else (blk.durationSec ?: 0),
                                    onActivate = { vm.activateWodBlock(blk.id) },
                                    onToggle = { vm.toggleWodTimer(blk.id) },
                                    onReset = vm::resetWodTimer,
                                    onSave = { vm.saveWodScore(blk.id) }
                                )
                            }

                            exIds.forEachIndexed { eIdx, exId ->
                                val exName = exerciseMap[exId]?.name ?: exId
                                OverviewExerciseCard(
                                    name = exName,
                                    sets = blkSets.filter { it.exerciseId == exId },
                                    unit = unit,
                                    editOrder = editOrder,
                                    canUnlink = true,
                                    canMoveUp = eIdx > 0,
                                    canMoveDown = eIdx < exIds.lastIndex,
                                    onMoveUp = { vm.moveExerciseInBlock(blk.id, exId, -1) },
                                    onMoveDown = { vm.moveExerciseInBlock(blk.id, exId, 1) },
                                    onSelect = { vm.selectExercise(blk.id, exId) },
                                    onUnlink = { vm.unlinkExercise(blk.id, exId) }
                                )
                            }
                        }
                    }
                } else {
                    val exId = exIds.first()
                    val exName = exerciseMap[exId]?.name ?: exId
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        if (editOrder) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Checkbox(
                                    checked = blk.id in selectedBlockIds,
                                    onCheckedChange = { vm.toggleBlockSelection(blk.id) }
                                )
                                Text("Select", style = MaterialTheme.typography.bodySmall)
                                Spacer(modifier = Modifier.weight(1f))
                                TextButton(onClick = { vm.moveBlock(blk.id, -1) }, enabled = bIdx > 0) { Text("↑") }
                                TextButton(onClick = { vm.moveBlock(blk.id, 1) }, enabled = bIdx < blocks.lastIndex) { Text("↓") }
                            }
                        }
                        OverviewExerciseCard(
                            name = exName,
                            sets = blkSets.filter { it.exerciseId == exId },
                            unit = unit,
                            editOrder = editOrder,
                            isSelected = blk.id in selectedBlockIds,
                            canUnlink = false,
                            onSelect = {
                                if (editOrder) {
                                    vm.toggleBlockSelection(blk.id)
                                } else {
                                    vm.selectExercise(blk.id, exId)
                                }
                            },
                            onUnlink = {}
                        )
                    }
                }
            }
        }

        item { Spacer(modifier = Modifier.height(76.dp)) }
        }

        FloatingActionButton(
            onClick = { showAddExercise = true },
            containerColor = MaterialTheme.colorScheme.primary,
            contentColor = MaterialTheme.colorScheme.onPrimary,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(16.dp)
        ) {
            Icon(Icons.Default.Add, contentDescription = "Add Exercise")
        }
    }

    if (showGroupTypeSheet) {
        ModalBottomSheet(onDismissRequest = { showGroupTypeSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Group Block Type", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                listOf("superset", "circuit", "emom", "amrap", "for_time", "tabata").forEach { t ->
                    OutlinedButton(
                        onClick = {
                            selectedGroupType = t
                            showGroupTypeSheet = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(
                            if (selectedGroupType == t) "${WorkoutLogic.blockLabel(t)} ✓" else WorkoutLogic.blockLabel(t),
                            fontWeight = if (selectedGroupType == t) FontWeight.Bold else FontWeight.Medium
                        )
                    }
                }
            }
        }
    }

    if (showAddExercise) {
        val opts = listOf(TargetGroupOption(null, "New standalone exercise")) + blocks.mapNotNull { blk ->
            val names = sets.filter { it.blockId == blk.id }.mapNotNull { exerciseMap[it.exerciseId]?.name }.distinct()
            if (names.isEmpty()) null
            else TargetGroupOption(blk.id, "Add to: ${blk.title ?: names.joinToString(" + ")}")
        }
        ExercisePickerDialog(
            title = "Add Exercise to Workout",
            exercises = exercises,
            targetOptions = opts,
            onDismiss = { showAddExercise = false },
            onPick = { ex, targetBlk ->
                showAddExercise = false
                vm.addExerciseToSession(ex, targetBlk)
            }
        )
    }

    if (showNoteModal) {
        NoteEditorDialog(
            title = "Workout Notes",
            initialNote = activeSess.notes ?: "",
            placeholder = "How did you feel, sleep, tweaks, etc.",
            onDismiss = { showNoteModal = false },
            onSave = { txt ->
                showNoteModal = false
                vm.updateSessionNotes(txt)
            }
        )
    }

    if (showSaveTemplate) {
        var tmplName by remember { mutableStateOf(activeSess.title) }
        ModalBottomSheet(onDismissRequest = { showSaveTemplate = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("Save Workout Template", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                OutlinedTextField(
                    value = tmplName,
                    onValueChange = { tmplName = it },
                    label = { Text("Template Name") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Button(
                    onClick = {
                        showSaveTemplate = false
                        vm.saveAsTemplate(tmplName)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Template") }
            }
        }
    }

    editingGroupBlock?.let { blk ->
        var titleText by remember(blk.id) { mutableStateOf(blk.title ?: "") }
        var blockType by remember(blk.id) { mutableStateOf(blk.blockType) }
        var roundsText by remember(blk.id) { mutableStateOf(blk.roundsTarget?.toString() ?: "") }
        var timeCapMinText by remember(blk.id) {
            mutableStateOf(blk.timeCapSec?.let { (it / 60).coerceAtLeast(1).toString() } ?: "")
        }
        ModalBottomSheet(onDismissRequest = { editingGroupBlock = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("Group Settings", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                OutlinedTextField(
                    value = titleText,
                    onValueChange = { titleText = it },
                    label = { Text("Group Name") },
                    placeholder = { Text(WorkoutLogic.blockLabel(blockType)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Text("Format", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    listOf("superset", "circuit", "emom", "amrap", "for_time", "tabata").forEach { t ->
                        FilterChip(
                            selected = blockType == t,
                            onClick = { blockType = t },
                            label = { Text(WorkoutLogic.blockLabel(t)) }
                        )
                    }
                }
                if (blockType in WorkoutLogic.COND_BLOCK_TYPES) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        OutlinedTextField(
                            value = roundsText,
                            onValueChange = { roundsText = it.filter { ch -> ch.isDigit() } },
                            label = { Text("Rounds") },
                            placeholder = { Text("e.g. 4") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        OutlinedTextField(
                            value = timeCapMinText,
                            onValueChange = { timeCapMinText = it.filter { ch -> ch.isDigit() } },
                            label = { Text("Time Cap (min)") },
                            placeholder = { Text("e.g. 12") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
                Button(
                    onClick = {
                        val rounds = if (blockType in WorkoutLogic.COND_BLOCK_TYPES) {
                            roundsText.toIntOrNull()?.takeIf { it > 0 }
                        } else null
                        val capSec = if (blockType in WorkoutLogic.COND_BLOCK_TYPES) {
                            timeCapMinText.toIntOrNull()?.takeIf { it > 0 }?.times(60)
                        } else null
                        vm.updateGroupSettings(blk.id, titleText, blockType, rounds, capSec)
                        editingGroupBlock = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Group") }
            }
        }
    }
}

@Composable
private fun OverviewExerciseCard(
    name: String,
    sets: List<LoggedSetEntity>,
    unit: String,
    editOrder: Boolean,
    isSelected: Boolean = false,
    canUnlink: Boolean,
    canMoveUp: Boolean = false,
    canMoveDown: Boolean = false,
    onMoveUp: () -> Unit = {},
    onMoveDown: () -> Unit = {},
    onSelect: () -> Unit,
    onUnlink: () -> Unit
) {
    Card(
        colors = CardDefaults.cardColors(
            containerColor = if (isSelected) MaterialTheme.colorScheme.primary.copy(alpha = 0.12f) else MaterialTheme.colorScheme.surface
        ),
        border = BorderStroke(
            width = if (isSelected) 1.5.dp else 1.dp,
            color = if (isSelected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline
        ),
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onSelect)
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                if (editOrder && canUnlink) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        TextButton(onClick = onMoveUp, enabled = canMoveUp) { Text("↑") }
                        TextButton(onClick = onMoveDown, enabled = canMoveDown) { Text("↓") }
                        TextButton(onClick = onUnlink) { Text("Unlink") }
                    }
                } else if (!editOrder) {
                    Text("Track →", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            sets.forEachIndexed { idx, st ->
                val wt = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(st.weightKg, unit)).ifEmpty { "0" }
                val line = if (st.durationSec != null) "${st.durationSec}s" else "$wt $unit · ${st.reps ?: 0} reps"
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    val setBadge = when {
                        st.setType == "myorep" -> "M${st.dropIndex ?: ""}"
                        st.setType == "drop" -> "D${st.dropIndex ?: ""}"
                        st.setType == "warmup" -> "W"
                        else -> "${idx + 1}"
                    }
                    Text(
                        "$setBadge   $line",
                        style = MaterialTheme.typography.bodySmall,
                        color = if (st.isComplete == 1) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    if (st.isComplete == 1) {
                        Text("✓", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }
}

@Composable
private fun WodGroupPanel(
    blk: WorkoutBlockEntity,
    blkSets: List<LoggedSetEntity>,
    exerciseNames: Map<String, String>,
    isActive: Boolean,
    running: Boolean,
    elapsedSec: Int,
    onActivate: () -> Unit,
    onToggle: () -> Unit,
    onReset: () -> Unit,
    onSave: () -> Unit
) {
    if (!isActive) {
        OutlinedButton(onClick = onActivate) {
            Text("⏱️ Open ${WorkoutLogic.blockLabel(blk.blockType)} Timer")
        }
        return
    }
    val byEx = blkSets.filter { it.setType != "warmup" && it.parentSetId == null }.groupBy { it.exerciseId }.values.toList()
    val maxLen = byEx.maxOfOrNull { it.size } ?: 0
    val roundLabels = buildList {
        for (r in 0 until maxLen) {
            for (list in byEx) {
                val st = list.getOrNull(r) ?: continue
                val repTxt = st.reps?.let { "$it " } ?: st.durationSec?.let { "${it}s " } ?: ""
                add("$repTxt${exerciseNames[st.exerciseId] ?: st.exerciseId}")
            }
        }
    }
    val movements = byEx.mapNotNull { list ->
        val st = list.firstOrNull() ?: return@mapNotNull null
        val repTxt = st.reps?.let { "$it " } ?: st.durationSec?.let { "${it}s " } ?: ""
        "$repTxt${exerciseNames[st.exerciseId] ?: st.exerciseId}"
    }
    val firstTimed = blkSets.firstOrNull { it.setType != "warmup" && it.durationSec != null && it.durationSec > 0 }
    val wst = WorkoutLogic.computeConditioningState(
        mode = blk.blockType,
        elapsedSec = elapsedSec,
        roundsTarget = blk.roundsTarget,
        timeCapSec = blk.timeCapSec,
        movements = movements,
        roundLabels = roundLabels,
        intervalWorkSec = firstTimed?.durationSec,
        intervalRestSec = firstTimed?.restSec ?: 0
    )
    Surface(
        color = MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(10.dp),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.45f)),
        modifier = Modifier.fillMaxWidth()
    ) {
        Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = wst.totalRounds?.let { "${blk.blockType.uppercase()} · Round ${wst.currentRound} / $it" }
                        ?: blk.blockType.uppercase(),
                    style = MaterialTheme.typography.labelLarge,
                    fontWeight = FontWeight.Bold
                )
                Text(wst.totalClock, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Text(
                text = wst.displayClock,
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.ExtraBold,
                color = MaterialTheme.colorScheme.primary
            )
            Text("NOW: ${wst.currentMovement}", style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.SemiBold)
            Text("NEXT: ${wst.nextMovement}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = onToggle) { Text(if (running) "⏸ Pause" else "▶ Start") }
                OutlinedButton(onClick = onReset) { Text("↺ Reset") }
                OutlinedButton(onClick = onSave) { Text("💾 Save") }
            }
        }
    }
}
