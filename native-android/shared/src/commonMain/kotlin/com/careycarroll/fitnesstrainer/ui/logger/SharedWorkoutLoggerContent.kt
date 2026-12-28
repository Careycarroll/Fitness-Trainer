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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.HorizontalDivider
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
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.careycarroll.fitnesstrainer.data.SharedBlock
import com.careycarroll.fitnesstrainer.data.SharedSet
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.theme.AppColors
import kotlinx.coroutines.delay
import kotlin.math.abs
import kotlin.math.max

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun SharedWorkoutLoggerContent(
    controller: SharedLoggerController,
    onClose: () -> Unit,
    modifier: Modifier = Modifier
) {
    val session by controller.session.collectAsState()
    val blocks by controller.blocks.collectAsState()
    val sets by controller.sets.collectAsState()
    val activeKey by controller.activeExercise.collectAsState()
    val focusedSetId by controller.focusedSetId.collectAsState()
    val layoutMode by controller.layoutMode.collectAsState()
    val unit by controller.unit.collectAsState()
    val exercises by controller.exercises.collectAsState()
    val wodTimer by controller.wodTimer.collectAsState()
    val wodElapsed by controller.wodElapsedSec.collectAsState()
    val editOrder by controller.editOrder.collectAsState()
    val selectedBlockIds by controller.selectedBlockIds.collectAsState()
    val completedHistory by controller.completedHistory.collectAsState()
    val progressionBanner by controller.progressionBanner.collectAsState()
    val activeEquipment by controller.activeEquipment.collectAsState()
    val avoidJoints by controller.avoidJoints.collectAsState()

    var showAddExercise by remember { mutableStateOf(false) }
    var numericEditTarget by remember { mutableStateOf<Triple<String, String, String>?>(null) } // (setId, field, initialText)
    var editingSetId by remember { mutableStateOf<String?>(null) }
    var noteTargetSet by remember { mutableStateOf<SharedSet?>(null) }
    var exerciseSettingsKey by remember { mutableStateOf<Pair<String, String>?>(null) }
    var swapTargetKey by remember { mutableStateOf<Pair<String, String>?>(null) }
    var historyExerciseId by remember { mutableStateOf<String?>(null) }
    var showSaveTemplateSheet by remember { mutableStateOf(false) }
    var wodScoreBlock by remember { mutableStateOf<SharedBlock?>(null) }
    var showGroupTypeSheet by remember { mutableStateOf(false) }
    var editingGroupBlock by remember { mutableStateOf<SharedBlock?>(null) }
    var showFanfare by remember { mutableStateOf(false) }
    LaunchedEffect(showFanfare) {
        if (showFanfare) {
            delay(1400L)
            showFanfare = false
        }
    }

    val activeSess = session
    if (activeSess == null) {
        Column(modifier = modifier.fillMaxSize().padding(16.dp)) {
            Text("Loading workout…", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        return
    }

    val sessionExercises = remember(blocks, sets) {
        blocks.flatMap { b ->
            sets.filter { it.blockId == b.id }.map { it.exerciseId }.distinct().map { eId -> b.id to eId }
        }
    }

    Column(modifier = modifier.fillMaxSize()) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            TextButton(onClick = { if (activeKey != null) controller.backToOverview() else onClose() }) {
                Text(if (activeKey != null) "← Overview" else "← Home")
            }
            Text(
                text = if (activeKey != null) (exercises[activeKey!!.exerciseId]?.name ?: activeKey!!.exerciseId) else activeSess.title,
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f).padding(horizontal = 6.dp)
            )
            if (activeKey != null) {
                TextButton(onClick = controller::cycleLayoutMode) {
                    Text(layoutMode.label, fontWeight = FontWeight.Bold)
                }
            } else {
                Button(onClick = controller::toggleSessionStatus) {
                    Text(if (activeSess.status == "planned") "▶ Start" else "✓ Finish")
                }
            }
        }
        HorizontalDivider()
        progressionBanner?.let { msg ->
            Surface(
                color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
                modifier = Modifier.fillMaxWidth().clickable { controller.dismissProgressionBanner() }
            ) {
                Text(
                    text = msg,
                    color = MaterialTheme.colorScheme.primary,
                    style = MaterialTheme.typography.bodySmall,
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp)
                )
            }
        }

        val curKey = activeKey
        if (curKey == null) {
            val groupColorByBlockId = remember(blocks, sets) {
                buildMap {
                    var idx = 0
                    for (b in blocks) {
                        val count = sets.filter { it.blockId == b.id }.map { it.exerciseId }.distinct().size
                        if (WorkoutLogic.isGroupedBlockType(b.blockType) && count > 1) {
                            put(b.id, AppColors.GroupPaletteDark[idx++ % AppColors.GroupPaletteDark.size])
                        }
                    }
                }
            }
            Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                LazyColumn(
                    modifier = Modifier.fillMaxSize().padding(12.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    item(key = "overview_toolbar") {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                FilterChip(
                                    selected = editOrder,
                                    onClick = controller::toggleEditOrder,
                                    label = { Text(if (editOrder) "Done Editing" else "Edit / Group") }
                                )
                                if (editOrder) {
                                    Button(
                                        onClick = { showGroupTypeSheet = true },
                                        enabled = selectedBlockIds.size >= 2
                                    ) { Text("Group (${selectedBlockIds.size})") }
                                    if (selectedBlockIds.isNotEmpty()) {
                                        TextButton(onClick = controller::clearBlockSelection) { Text("Clear") }
                                    }
                                }
                            }
                            if (blocks.isNotEmpty()) {
                                OutlinedButton(onClick = { showSaveTemplateSheet = true }) {
                                    Text("Save Template")
                                }
                            }
                        }
                    }
                    if (blocks.isEmpty()) {
                        item {
                            Text("No exercises yet. Tap + to add one.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                    itemsIndexed(blocks, key = { _, b -> b.id }) { bIdx, blk ->
                        val blkSets = sets.filter { it.blockId == blk.id }
                        val exIds = blkSets.map { it.exerciseId }.distinct()
                        if (exIds.isEmpty()) return@itemsIndexed
                        val isGrouped = WorkoutLogic.isGroupedBlockType(blk.blockType) && exIds.size > 1
                        val groupColor = if (isGrouped) groupColorByBlockId[blk.id] else null

                        if (isGrouped && groupColor != null) {
                            val grpTitle = blk.title ?: if (blk.blockType == "superset") {
                                "${if (exIds.size >= 3) "Giant Set" else "Superset"} (${exIds.size})"
                            } else {
                                "${WorkoutLogic.blockLabel(blk.blockType)} (${exIds.size})"
                            }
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
                                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                            Surface(color = groupColor.copy(alpha = 0.22f), shape = RoundedCornerShape(6.dp)) {
                                                Text(
                                                    text = grpTitle,
                                                    color = groupColor,
                                                    style = MaterialTheme.typography.labelMedium,
                                                    fontWeight = FontWeight.Bold,
                                                    modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp)
                                                )
                                            }
                                            IconButton(onClick = { editingGroupBlock = blk }, modifier = Modifier.size(28.dp)) {
                                                Icon(Icons.Default.Edit, contentDescription = "Group settings", tint = groupColor, modifier = Modifier.size(16.dp))
                                            }
                                        }
                                        if (editOrder) {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                Checkbox(
                                                    checked = blk.id in selectedBlockIds,
                                                    onCheckedChange = { controller.toggleBlockSelection(blk.id) }
                                                )
                                                TextButton(onClick = { controller.moveBlock(blk.id, -1) }, enabled = bIdx > 0) { Text("Up") }
                                                TextButton(onClick = { controller.moveBlock(blk.id, 1) }, enabled = bIdx < blocks.lastIndex) { Text("Dn") }
                                            }
                                        }
                                    }
                                    exIds.forEachIndexed { eIdx, eId ->
                                        val exSets = blkSets.filter { it.exerciseId == eId && it.parentSetId == null }
                                        val done = exSets.count { it.isComplete == 1 }
                                        Card(
                                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                                            modifier = Modifier.fillMaxWidth().clickable { controller.selectExercise(blk.id, eId) }
                                        ) {
                                            Row(
                                                modifier = Modifier.fillMaxWidth().padding(10.dp),
                                                horizontalArrangement = Arrangement.SpaceBetween,
                                                verticalAlignment = Alignment.CenterVertically
                                            ) {
                                                Column(modifier = Modifier.weight(1f)) {
                                                    Text(exercises[eId]?.name ?: eId, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                                    Text("$done / ${exSets.size} sets", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                                }
                                                if (editOrder) {
                                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                                        TextButton(onClick = { controller.moveExerciseInBlock(blk.id, eId, -1) }, enabled = eIdx > 0) { Text("Up") }
                                                        TextButton(onClick = { controller.moveExerciseInBlock(blk.id, eId, 1) }, enabled = eIdx < exIds.lastIndex) { Text("Dn") }
                                                        TextButton(onClick = { controller.unlinkExercise(blk.id, eId) }) { Text("Unlink") }
                                                    }
                                                } else {
                                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                                        Text("Open ›", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                                                        IconButton(onClick = { exerciseSettingsKey = blk.id to eId }) {
                                                            Icon(Icons.Default.MoreVert, contentDescription = "Exercise settings")
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        } else {
                            exIds.forEach { eId ->
                                val exSets = blkSets.filter { it.exerciseId == eId && it.parentSetId == null }
                                val done = exSets.count { it.isComplete == 1 }
                                val isSelected = blk.id in selectedBlockIds
                                Card(
                                    colors = CardDefaults.cardColors(
                                        containerColor = if (isSelected) MaterialTheme.colorScheme.primary.copy(alpha = 0.12f) else MaterialTheme.colorScheme.surface
                                    ),
                                    border = BorderStroke(
                                        width = if (isSelected) 1.5.dp else 1.dp,
                                        color = if (isSelected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline
                                    ),
                                    modifier = Modifier.fillMaxWidth().clickable {
                                        if (editOrder) controller.toggleBlockSelection(blk.id)
                                        else controller.selectExercise(blk.id, eId)
                                    }
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth().padding(12.dp),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        if (editOrder) {
                                            Checkbox(
                                                checked = isSelected,
                                                onCheckedChange = { controller.toggleBlockSelection(blk.id) }
                                            )
                                        }
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(exercises[eId]?.name ?: eId, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                            Text("$done / ${exSets.size} sets", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                        if (editOrder) {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                TextButton(onClick = { controller.moveBlock(blk.id, -1) }, enabled = bIdx > 0) { Text("Up") }
                                                TextButton(onClick = { controller.moveBlock(blk.id, 1) }, enabled = bIdx < blocks.lastIndex) { Text("Dn") }
                                            }
                                        } else {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                Text("Open ›", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                                                IconButton(onClick = { exerciseSettingsKey = blk.id to eId }) {
                                                    Icon(Icons.Default.MoreVert, contentDescription = "Exercise settings")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    item { Spacer(Modifier.height(72.dp)) }
                }
                FloatingActionButton(
                    onClick = { showAddExercise = true },
                    modifier = Modifier.align(Alignment.BottomEnd).padding(16.dp)
                ) {
                    Icon(Icons.Default.Add, contentDescription = "Add Exercise")
                }
            }
        } else {
            val blk = blocks.find { it.id == curKey.blockId }
            val exObj = exercises[curKey.exerciseId]
            val exSets = sets.filter { it.blockId == curKey.blockId && it.exerciseId == curKey.exerciseId }
            val activeSet = exSets.find { it.id == focusedSetId } ?: exSets.firstOrNull { it.isComplete == 0 } ?: exSets.firstOrNull()

            if (sessionExercises.size > 1) {
                Row(
                    modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 12.dp, vertical = 6.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    sessionExercises.forEachIndexed { idx, (bId, eId) ->
                        val isAct = bId == curKey.blockId && eId == curKey.exerciseId
                        val done = sets.filter { it.blockId == bId && it.exerciseId == eId && it.parentSetId == null }.let { it.isNotEmpty() && it.all { s -> s.isComplete == 1 } }
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(30.dp)
                                .clip(CircleShape)
                                .background(if (isAct) MaterialTheme.colorScheme.primary else if (done) AppColors.Success.copy(alpha = 0.2f) else MaterialTheme.colorScheme.surfaceVariant)
                                .clickable { controller.selectExercise(bId, eId) }
                        ) {
                            Text("${idx + 1}", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold, color = if (isAct) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurface)
                        }
                    }
                }
            }

            when (layoutMode) {
                SharedLayoutMode.FOCUS -> {
                    val step = if (unit == "kg") 2.5 else 5.0
                    LazyColumn(
                        modifier = Modifier.weight(1f).padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        if (activeSet != null) {
                            val primary = exSets.filter { it.parentSetId == null }
                            val idx = primary.indexOfFirst { it.id == activeSet.id }.coerceAtLeast(0)
                            val isTime = (exObj?.trackingType ?: if (activeSet.durationSec != null) "time" else "weight_reps") == "time"
                            val wtDisp = activeSet.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: 0.0
                            val plates = if (!isTime) WorkoutLogic.formatInlinePlates(wtDisp, unit, exObj?.equipment) else null
                            item {
                                Card(
                                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                    border = BorderStroke(1.5.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.6f))
                                ) {
                                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                            Column(modifier = Modifier.weight(1f)) {
                                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                                    Text(exObj?.name ?: curKey.exerciseId, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                                    if (activeSet.isPr == 1) {
                                                        Surface(color = AppColors.Success.copy(alpha = 0.2f), shape = RoundedCornerShape(4.dp)) {
                                                            Text("PR!", color = AppColors.Success, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp))
                                                        }
                                                    }
                                                }
                                                Text("Set ${idx + 1} / ${primary.size}", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                                                val priorForEx = completedHistory.filter { it.exerciseId == curKey.exerciseId }
                                                val lastDate = priorForEx.firstOrNull()?.date
                                                val lastBest = priorForEx.filter { it.date == lastDate }.maxByOrNull { it.weightKg ?: 0.0 }
                                                if (lastBest != null) {
                                                    val lw = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(lastBest.weightKg, unit)).ifEmpty { "0" }
                                                    Text("Last: $lw $unit × ${lastBest.reps ?: 0} ($lastDate)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                                }
                                            }
                                            Row {
                                                TextButton(onClick = { historyExerciseId = curKey.exerciseId }) { Text("History") }
                                                IconButton(onClick = { exerciseSettingsKey = curKey.blockId to curKey.exerciseId }) {
                                                    Icon(Icons.Default.Settings, contentDescription = "Exercise settings")
                                                }
                                                IconButton(onClick = { editingSetId = activeSet.id }) {
                                                    Icon(Icons.Default.MoreVert, contentDescription = "Set settings")
                                                }
                                            }
                                        }
                                        if (plates != null) {
                                            Text("◎ $plates", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                        if (!isTime) {
                                            val wtStr = WorkoutLogic.formatNum(wtDisp).ifEmpty { "0" }
                                            SharedBigStepper(
                                                label = "Load ($unit)",
                                                value = wtStr,
                                                onDec = { controller.stepSet(activeSet.id, "weightKg", -step) },
                                                onInc = { controller.stepSet(activeSet.id, "weightKg", step) },
                                                onValueClick = { numericEditTarget = Triple(activeSet.id, "weightKg", wtStr) }
                                            )
                                            val repsLabel = if (activeSet.setType == "amrap") "${activeSet.reps ?: 0}+ (AMRAP)" else "${activeSet.reps ?: 0}"
                                            SharedBigStepper(
                                                label = "Reps",
                                                value = repsLabel,
                                                onDec = { controller.stepSet(activeSet.id, "reps", -1.0) },
                                                onInc = { controller.stepSet(activeSet.id, "reps", 1.0) },
                                                onValueClick = { numericEditTarget = Triple(activeSet.id, "reps", "${activeSet.reps ?: 0}") }
                                            )
                                        } else {
                                            SharedBigStepper(
                                                label = "Duration (sec)",
                                                value = "${activeSet.durationSec ?: 60}s",
                                                onDec = { controller.stepSet(activeSet.id, "durationSec", -5.0) },
                                                onInc = { controller.stepSet(activeSet.id, "durationSec", 5.0) },
                                                onValueClick = { numericEditTarget = Triple(activeSet.id, "durationSec", "${activeSet.durationSec ?: 60}") }
                                            )
                                        }
                                        AnimatedVisibility(visible = showFanfare) {
                                            Text("✓ Set Complete!", color = AppColors.Success, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
                                        }
                                        Button(
                                            onClick = {
                                                val next = activeSet.isComplete != 1
                                                if (next) showFanfare = true
                                                controller.toggleSetComplete(activeSet.id, next)
                                            },
                                            modifier = Modifier.fillMaxWidth().heightIn(min = 50.dp)
                                        ) {
                                            Icon(Icons.Default.Check, contentDescription = null)
                                            Spacer(Modifier.width(8.dp))
                                            Text(if (activeSet.isComplete == 1) "Completed" else "Complete", fontWeight = FontWeight.Bold)
                                        }
                                        OutlinedButton(onClick = { controller.navigateFocusSet(1) }, modifier = Modifier.fillMaxWidth()) { Text("▷ Skip") }
                                    }
                                }
                            }
                            item {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                    OutlinedButton(onClick = { controller.navigateFocusSet(-1) }, modifier = Modifier.weight(1f)) { Text("< Prev") }
                                    OutlinedButton(onClick = { controller.navigateFocusSet(1) }, modifier = Modifier.weight(1f)) { Text("Next >") }
                                }
                            }
                        }
                    }
                }
                SharedLayoutMode.LIST, SharedLayoutMode.CARD -> {
                    val step = if (unit == "kg") 2.5 else 5.0
                    val cards = if (layoutMode == SharedLayoutMode.CARD) listOf(curKey.blockId to curKey.exerciseId) else sessionExercises
                    LazyColumn(
                        modifier = Modifier.weight(1f).padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        items(cards, key = { "${it.first}_${it.second}" }) { (bId, eId) ->
                            val ex = exercises[eId]
                            val cSets = sets.filter { it.blockId == bId && it.exerciseId == eId }
                            val isTime = (ex?.trackingType ?: if (cSets.firstOrNull()?.durationSec != null) "time" else "weight_reps") == "time"
                            Card(
                                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                            ) {
                                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text(ex?.name ?: eId, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                                        IconButton(onClick = { exerciseSettingsKey = bId to eId }, modifier = Modifier.size(30.dp)) {
                                            Icon(Icons.Default.Settings, contentDescription = "Exercise settings", modifier = Modifier.size(18.dp))
                                        }
                                    }
                                    var prevWt: Double? = null
                                    cSets.forEachIndexed { idx, st ->
                                        val wtDisp = st.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: 0.0
                                        val badge = WorkoutLogic.setTypeBadge(st.setType, st.dropIndex, idx + 1)
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                                        ) {
                                            Text(badge, fontWeight = FontWeight.Bold, modifier = Modifier.width(26.dp))
                                            if (!isTime) {
                                                val wtStr = WorkoutLogic.formatNum(wtDisp).ifEmpty { "0" }
                                                SharedCompactStepper(
                                                    value = wtStr,
                                                    onDec = { controller.stepSet(st.id, "weightKg", -step) },
                                                    onInc = { controller.stepSet(st.id, "weightKg", step) },
                                                    onValueClick = { numericEditTarget = Triple(st.id, "weightKg", wtStr) },
                                                    modifier = Modifier.weight(1.1f)
                                                )
                                                val rTxt = if (st.setType == "amrap") "${st.reps ?: 0}+" else "${st.reps ?: 0}"
                                                SharedCompactStepper(
                                                    value = rTxt,
                                                    onDec = { controller.stepSet(st.id, "reps", -1.0) },
                                                    onInc = { controller.stepSet(st.id, "reps", 1.0) },
                                                    onValueClick = { numericEditTarget = Triple(st.id, "reps", "${st.reps ?: 0}") },
                                                    modifier = Modifier.weight(0.9f)
                                                )
                                            } else {
                                                SharedCompactStepper(
                                                    value = "${st.durationSec ?: 60}s",
                                                    onDec = { controller.stepSet(st.id, "durationSec", -5.0) },
                                                    onInc = { controller.stepSet(st.id, "durationSec", 5.0) },
                                                    onValueClick = { numericEditTarget = Triple(st.id, "durationSec", "${st.durationSec ?: 60}") },
                                                    modifier = Modifier.weight(2f)
                                                )
                                            }
                                            IconButton(onClick = { editingSetId = st.id }, modifier = Modifier.size(28.dp)) {
                                                Icon(Icons.Default.MoreVert, contentDescription = "Set options", modifier = Modifier.size(16.dp))
                                            }
                                            IconButton(onClick = { controller.toggleSetComplete(st.id, st.isComplete != 1) }, modifier = Modifier.size(32.dp)) {
                                                Icon(Icons.Default.Check, contentDescription = "Complete", tint = if (st.isComplete == 1) AppColors.Success else MaterialTheme.colorScheme.onSurfaceVariant)
                                            }
                                        }
                                        if (!isTime && st.weightKg != null && (prevWt == null || abs(wtDisp - prevWt!!) > 0.05)) {
                                            WorkoutLogic.formatInlinePlates(wtDisp, unit, ex?.equipment)?.let { p ->
                                                Text("◎ $p", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                            }
                                            prevWt = wtDisp
                                        }
                                    }
                                    TextButton(onClick = { controller.addSet(bId, eId) }) { Text("+ Add Set") }
                                }
                            }
                        }
                    }
                }
                SharedLayoutMode.TIMER -> {
                    val activeBlk = blk
                    val isCond = activeBlk != null && activeBlk.blockType in WorkoutLogic.COND_BLOCK_TYPES
                    val isPrep = isCond && wodTimer.blockId == activeBlk?.id && wodTimer.prepRemainingSec > 0
                    val elapsed = if (wodTimer.blockId == activeBlk?.id) wodElapsed else 0
                    val blkSets = sets.filter { it.blockId == curKey.blockId && it.setType != "warmup" && it.parentSetId == null }
                    val movements = blkSets.map { exercises[it.exerciseId]?.name ?: it.exerciseId }.distinct()
                    val firstTimed = blkSets.firstOrNull { it.durationSec != null && it.durationSec > 0 }
                    val wst = WorkoutLogic.computeConditioningState(
                        mode = activeBlk?.blockType ?: "circuit",
                        elapsedSec = elapsed,
                        roundsTarget = activeBlk?.roundsTarget,
                        timeCapSec = activeBlk?.timeCapSec,
                        movements = movements,
                        roundLabels = movements,
                        intervalWorkSec = firstTimed?.durationSec,
                        intervalRestSec = firstTimed?.restSec ?: 0
                    )
                    Column(modifier = Modifier.weight(1f).fillMaxSize().padding(14.dp)) {
                        Card(
                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                            border = BorderStroke(1.5.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.6f)),
                            modifier = Modifier.fillMaxSize()
                        ) {
                            Column(
                                modifier = Modifier.fillMaxSize().padding(18.dp),
                                verticalArrangement = Arrangement.SpaceBetween,
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text(
                                    text = if (isPrep) "GET READY" else wst.totalRounds?.let { "${wst.mode.uppercase()} · Round ${wst.currentRound} / $it" } ?: wst.mode.uppercase(),
                                    style = MaterialTheme.typography.titleSmall,
                                    fontWeight = FontWeight.Bold,
                                    color = MaterialTheme.colorScheme.primary
                                )
                                Text(
                                    text = if (isPrep) "${wodTimer.prepRemainingSec}" else wst.displayClock,
                                    fontSize = 68.sp,
                                    fontWeight = FontWeight.ExtraBold,
                                    color = if (isPrep) AppColors.Warn else MaterialTheme.colorScheme.primary
                                )
                                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Text("NOW", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    Text(wst.currentMovement, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
                                    Text("NEXT: ${wst.nextMovement}", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                    Button(
                                        onClick = { activeBlk?.let { controller.toggleWodTimer(it.id) } },
                                        modifier = Modifier.weight(1.4f).heightIn(min = 50.dp)
                                    ) {
                                        Text(if (wodTimer.running && wodTimer.blockId == activeBlk?.id) "Pause" else "Start", fontWeight = FontWeight.Bold)
                                    }
                                    OutlinedButton(onClick = controller::resetWodTimer, modifier = Modifier.weight(1f).heightIn(min = 50.dp)) { Text("Reset") }
                                }
                                if (activeBlk != null) {
                                    OutlinedButton(
                                        onClick = { wodScoreBlock = activeBlk },
                                        modifier = Modifier.fillMaxWidth()
                                    ) {
                                        val existingScore = activeBlk.roundsCompleted?.let { r ->
                                            "Score: $r rds" + (activeBlk.extraReps?.let { " + $it" } ?: "")
                                        }
                                        Text(existingScore ?: "Log WOD Score")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    val editSet = sets.find { it.id == editingSetId }
    if (editSet != null) {
        val editEx = exercises[editSet.exerciseId]
        val isTimeEdit = (editEx?.trackingType ?: if (editSet.durationSec != null) "time" else "weight_reps") == "time"
        val step = if (unit == "kg") 2.5 else 5.0
        val exPrimarySets = sets.filter { it.blockId == editSet.blockId && it.exerciseId == editSet.exerciseId && it.parentSetId == null && it.setType != "warmup" }
        val eIdx = exPrimarySets.indexOfFirst { it.id == editSet.id }
        val eBadge = WorkoutLogic.setTypeBadge(editSet.setType, editSet.dropIndex, if (eIdx >= 0) eIdx + 1 else 1)
        val summary = if (isTimeEdit) {
            "${editSet.durationSec ?: 0}s"
        } else {
            val w = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(editSet.weightKg, unit)).ifEmpty { "0" }
            "$w $unit × ${editSet.reps ?: 0}"
        }
        val curRir = editSet.rir ?: 2.0
        ModalBottomSheet(onDismissRequest = { editingSetId = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 24.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceVariant,
                            shape = RoundedCornerShape(6.dp),
                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                        ) {
                            Text(eBadge, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp))
                        }
                        Text(summary, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    }
                    TextButton(onClick = { editingSetId = null }) { Text("Done") }
                }
                HorizontalDivider()
                if (!isTimeEdit) {
                    Text("Weight ($unit)", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(onClick = { controller.stepSet(editSet.id, "weightKg", -step) }, modifier = Modifier.weight(1f)) { Text("−${WorkoutLogic.formatNum(step)} $unit") }
                        OutlinedButton(onClick = { controller.stepSet(editSet.id, "weightKg", step) }, modifier = Modifier.weight(1f)) { Text("+${WorkoutLogic.formatNum(step)} $unit") }
                    }
                    Text("Reps", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(onClick = { controller.stepSet(editSet.id, "reps", -1.0) }, modifier = Modifier.weight(1f)) { Text("−1 rep") }
                        OutlinedButton(onClick = { controller.stepSet(editSet.id, "reps", 1.0) }, modifier = Modifier.weight(1f)) { Text("+1 rep") }
                    }
                } else {
                    Text("Duration", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(onClick = { controller.stepSet(editSet.id, "durationSec", -5.0) }, modifier = Modifier.weight(1f)) { Text("−5s") }
                        OutlinedButton(onClick = { controller.stepSet(editSet.id, "durationSec", 5.0) }, modifier = Modifier.weight(1f)) { Text("+5s") }
                    }
                }
                Text(if (curRir == 0.0) "RIR: 0 (Failure)" else "RIR: ${WorkoutLogic.formatNum(curRir)}", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(onClick = { controller.updateSetRir(editSet.id, max(0.0, curRir - 0.5)) }, modifier = Modifier.weight(1f)) { Text("−0.5 RIR") }
                    OutlinedButton(onClick = { controller.updateSetRir(editSet.id, curRir + 0.5) }, modifier = Modifier.weight(1f)) { Text("+0.5 RIR") }
                }
                OutlinedButton(
                    onClick = {
                        noteTargetSet = editSet
                        editingSetId = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text(if (editSet.notes.isNullOrBlank()) "Add Note" else "Edit Note: ${editSet.notes}") }
                Text("Set Modifiers", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (!isTimeEdit && editSet.setType == "working" && editSet.parentSetId == null) {
                        OutlinedButton(onClick = { controller.addDropSet(editSet.id); editingSetId = null }) { Text("+ Drop Set") }
                    }
                    if (!isTimeEdit && (editSet.setType == "working" || editSet.setType == "myorep")) {
                        OutlinedButton(onClick = { controller.addMyoRepSet(editSet.parentSetId ?: editSet.id); editingSetId = null }) { Text("+ Burst") }
                    }
                    if (!isTimeEdit && (editSet.setType == "working" || editSet.setType == "rest_pause")) {
                        OutlinedButton(onClick = { controller.addRestPauseSet(editSet.parentSetId ?: editSet.id); editingSetId = null }) { Text("+ Rest-Pause") }
                    }
                    if (!isTimeEdit && (editSet.setType == "working" || editSet.setType == "cluster")) {
                        OutlinedButton(onClick = { controller.addClusterSet(editSet.parentSetId ?: editSet.id); editingSetId = null }) { Text("+ Cluster") }
                    }
                    OutlinedButton(onClick = { controller.toggleSetBackoff(editSet.id); editingSetId = null }) {
                        Text(if (editSet.setType == "backoff") "Make Working" else "Back-off")
                    }
                    OutlinedButton(onClick = { controller.markSetAsFailure(editSet.id); editingSetId = null }) {
                        Text(if (editSet.setType == "failure" || editSet.rir == 0.0) "✓ Failure" else "Taken to Failure")
                    }
                    OutlinedButton(onClick = { controller.markSetAsWarmup(editSet.id); editingSetId = null }) {
                        Text(if (editSet.setType == "warmup") "Make Working" else "Mark Warm-up")
                    }
                }
                OutlinedButton(
                    onClick = {
                        controller.deleteSet(editSet.id)
                        editingSetId = null
                    },
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.error),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("Delete Set", color = MaterialTheme.colorScheme.error, fontWeight = FontWeight.Bold)
                }
            }
        }
    }

    noteTargetSet?.let { nSet ->
        var noteText by remember(nSet.id) { mutableStateOf(nSet.notes.orEmpty()) }
        AlertDialog(
            onDismissRequest = { noteTargetSet = null },
            title = { Text("Set Note") },
            text = {
                OutlinedTextField(
                    value = noteText,
                    onValueChange = { noteText = it },
                    placeholder = { Text("Cues, tempo, form notes…") },
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                Button(onClick = {
                    controller.updateSetNotes(nSet.id, noteText)
                    noteTargetSet = null
                }) { Text("Save") }
            },
            dismissButton = {
                TextButton(onClick = { noteTargetSet = null }) { Text("Cancel") }
            }
        )
    }

    exerciseSettingsKey?.let { (bId, eId) ->
        val exObjSettings = exercises[eId]
        val targetSets = sets.filter { it.blockId == bId && it.exerciseId == eId }
        val curRest = targetSets.firstOrNull()?.restSec ?: 90
        val uriHandler = LocalUriHandler.current
        ModalBottomSheet(onDismissRequest = { exerciseSettingsKey = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text(exObjSettings?.name ?: eId, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                    TextButton(onClick = { exerciseSettingsKey = null }) { Text("Done") }
                }
                if (exObjSettings != null) {
                    Text(
                        "Muscles: ${exObjSettings.primaryMuscles.joinToString(", ") { it.replace('_', ' ') }} · Equipment: ${if (exObjSettings.equipment.isNotEmpty()) exObjSettings.equipment.joinToString(", ") { it.replace('_', ' ') } else "Bodyweight"}",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                HorizontalDivider()
                Text("Rest Timer: ${curRest}s", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(onClick = { controller.updateExerciseRestSec(bId, eId, curRest - 15) }, modifier = Modifier.weight(1f)) { Text("−15s") }
                    OutlinedButton(onClick = { controller.updateExerciseRestSec(bId, eId, curRest + 15) }, modifier = Modifier.weight(1f)) { Text("+15s") }
                }
                OutlinedButton(
                    onClick = {
                        controller.addSet(bId, eId)
                        exerciseSettingsKey = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("+ Add Set") }
                OutlinedButton(
                    onClick = {
                        controller.addWarmupSets(bId, eId)
                        exerciseSettingsKey = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("+ Add Warm-up Sets") }
                OutlinedButton(
                    onClick = {
                        historyExerciseId = eId
                        exerciseSettingsKey = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Exercise History") }
                OutlinedButton(
                    onClick = {
                        uriHandler.openUri(WorkoutLogic.youtubeFormSearchUrl(exObjSettings?.name ?: eId))
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Watch Form on YouTube") }
                OutlinedButton(
                    onClick = {
                        swapTargetKey = bId to eId
                        exerciseSettingsKey = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Swap Exercise") }
                OutlinedButton(
                    onClick = {
                        controller.removeExercise(bId, eId)
                        exerciseSettingsKey = null
                    },
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.error),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text("Remove Exercise", color = MaterialTheme.colorScheme.error, fontWeight = FontWeight.Bold)
                }
            }
        }
    }

    swapTargetKey?.let { (bId, oldExId) ->
        var q by remember { mutableStateOf("") }
        val targetEx = exercises[oldExId]
        val recommended = remember(targetEx, exercises, activeEquipment, avoidJoints) {
            if (targetEx == null) emptyList()
            else WorkoutLogic.rankSubstitutes(
                target = targetEx,
                catalog = exercises.values,
                availableEquipment = activeEquipment,
                avoidJoints = avoidJoints,
                limit = 8
            )
        }
        val filtered = remember(exercises, q) {
            val t = q.trim().lowercase()
            exercises.values.filter { t.isEmpty() || it.name.lowercase().contains(t) }.take(40)
        }
        ModalBottomSheet(onDismissRequest = { swapTargetKey = null }) {
            Column(modifier = Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Swap Exercise", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                OutlinedTextField(value = q, onValueChange = { q = it }, placeholder = { Text("Search replacement…") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                LazyColumn(modifier = Modifier.heightIn(max = 360.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    if (q.isBlank() && recommended.isNotEmpty()) {
                        item {
                            Text(
                                "Recommended Substitutes",
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.padding(top = 4.dp)
                            )
                        }
                        items(recommended, key = { "rec_${it.id}" }) { ex ->
                            OutlinedButton(onClick = {
                                controller.swapExercise(bId, oldExId, ex)
                                swapTargetKey = null
                            }, modifier = Modifier.fillMaxWidth()) {
                                Text(ex.name)
                            }
                        }
                        item {
                            HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                            Text(
                                "All Exercises",
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                    items(filtered, key = { it.id }) { ex ->
                        OutlinedButton(onClick = {
                            controller.swapExercise(bId, oldExId, ex)
                            swapTargetKey = null
                        }, modifier = Modifier.fillMaxWidth()) {
                            Text(ex.name)
                        }
                    }
                }
            }
        }
    }

    if (showGroupTypeSheet) {
        ModalBottomSheet(onDismissRequest = { showGroupTypeSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Group Selected Exercises As", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                listOf("superset", "circuit", "emom", "amrap", "for_time", "tabata").forEach { t ->
                    OutlinedButton(
                        onClick = {
                            controller.groupSelectedBlocks(t)
                            showGroupTypeSheet = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text(WorkoutLogic.blockLabel(t)) }
                }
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
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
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
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("superset", "circuit", "emom", "amrap", "for_time", "tabata").forEach { t ->
                        FilterChip(
                            selected = blockType == t,
                            onClick = { blockType = t },
                            label = { Text(WorkoutLogic.blockLabel(t)) }
                        )
                    }
                }
                if (blockType in WorkoutLogic.COND_BLOCK_TYPES) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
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
                        controller.updateGroupSettings(blk.id, titleText, blockType, rounds, capSec)
                        editingGroupBlock = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Group") }
            }
        }
    }

    if (showSaveTemplateSheet) {
        var tmplName by remember(activeSess.id) { mutableStateOf(activeSess.title) }
        var tmplCat by remember(activeSess.id) { mutableStateOf("custom") }
        ModalBottomSheet(onDismissRequest = { showSaveTemplateSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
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
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    listOf("custom", "strength", "hypertrophy", "conditioning", "mobility").forEach { c ->
                        FilterChip(
                            selected = tmplCat == c,
                            onClick = { tmplCat = c },
                            label = { Text(c.replaceFirstChar { it.uppercase() }) }
                        )
                    }
                }
                Button(
                    onClick = {
                        controller.saveWorkoutAsTemplate(tmplName, tmplCat)
                        showSaveTemplateSheet = false
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Template") }
            }
        }
    }

    historyExerciseId?.let { histExId ->
        val histExName = exercises[histExId]?.name ?: histExId
        val byDate = completedHistory.filter { it.exerciseId == histExId }.groupBy { it.date }
        ModalBottomSheet(onDismissRequest = { historyExerciseId = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("$histExName History", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                    TextButton(onClick = { historyExerciseId = null }) { Text("Done") }
                }
                HorizontalDivider()
                if (byDate.isEmpty()) {
                    Text("No completed sets logged for this exercise yet.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    LazyColumn(modifier = Modifier.heightIn(max = 360.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        items(byDate.entries.toList(), key = { it.key }) { (d, daySets) ->
                            Card(
                                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Text(d, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
                                    daySets.forEachIndexed { idx, s ->
                                        val w = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(s.weightKg, unit)).ifEmpty { "0" }
                                        val e1rm = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(s.weightKg ?: 0.0, s.reps ?: 0), unit))
                                        val prTag = if (s.isPr == 1) " · PR!" else ""
                                        Text("${idx + 1}. $w $unit × ${s.reps ?: 0} (e1RM $e1rm $unit)$prTag", style = MaterialTheme.typography.bodySmall)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    wodScoreBlock?.let { wBlk ->
        var roundsStr by remember(wBlk.id) { mutableStateOf(wBlk.roundsCompleted?.toString().orEmpty()) }
        var extraStr by remember(wBlk.id) { mutableStateOf(wBlk.extraReps?.toString().orEmpty()) }
        var durStr by remember(wBlk.id) { mutableStateOf((wBlk.durationSec ?: wodElapsed).takeIf { it > 0 }?.toString().orEmpty()) }
        ModalBottomSheet(onDismissRequest = { wodScoreBlock = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("Log WOD Score", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = roundsStr,
                        onValueChange = { roundsStr = it.filter { ch -> ch.isDigit() } },
                        label = { Text("Rounds") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    OutlinedTextField(
                        value = extraStr,
                        onValueChange = { extraStr = it.filter { ch -> ch.isDigit() } },
                        label = { Text("Extra Reps") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    OutlinedTextField(
                        value = durStr,
                        onValueChange = { durStr = it.filter { ch -> ch.isDigit() } },
                        label = { Text("Sec") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                }
                Button(
                    onClick = {
                        controller.saveWodScore(
                            blockId = wBlk.id,
                            roundsCompleted = roundsStr.toIntOrNull(),
                            extraReps = extraStr.toIntOrNull(),
                            durationSec = durStr.toIntOrNull()
                        )
                        wodScoreBlock = null
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Score") }
            }
        }
    }

    if (showAddExercise) {
        var q by remember { mutableStateOf("") }
        val filtered = remember(exercises, q) {
            val t = q.trim().lowercase()
            exercises.values.filter { t.isEmpty() || it.name.lowercase().contains(t) }.take(40)
        }
        ModalBottomSheet(onDismissRequest = { showAddExercise = false }) {
            Column(modifier = Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Add Exercise", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                OutlinedTextField(value = q, onValueChange = { q = it }, placeholder = { Text("Search…") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                LazyColumn(modifier = Modifier.heightIn(max = 320.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(filtered, key = { it.id }) { ex ->
                        OutlinedButton(onClick = { controller.addExercise(ex); showAddExercise = false }, modifier = Modifier.fillMaxWidth()) {
                            Text(ex.name)
                        }
                    }
                }
            }
        }
    }
    numericEditTarget?.let { (setId, field, initialText) ->
        var text by remember(setId, field, initialText) { mutableStateOf(initialText) }
        val isWeight = field == "weightKg"
        val title = when (field) {
            "weightKg" -> "Enter Load ($unit)"
            "reps" -> "Enter Reps"
            else -> "Enter Duration (sec)"
        }
        AlertDialog(
            onDismissRequest = { numericEditTarget = null },
            title = { Text(title) },
            text = {
                OutlinedTextField(
                    value = text,
                    onValueChange = { raw ->
                        text = if (isWeight) raw.filter { it.isDigit() || it == '.' }
                        else raw.filter { it.isDigit() }
                    },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(
                        keyboardType = if (isWeight) KeyboardType.Decimal else KeyboardType.Number
                    ),
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    val parsed = text.toDoubleOrNull()
                    if (parsed != null) {
                        controller.setExactValue(setId, field, parsed)
                    }
                    numericEditTarget = null
                }) { Text("Save") }
            },
            dismissButton = {
                TextButton(onClick = { numericEditTarget = null }) { Text("Cancel") }
            }
        )
    }
}

@Composable
private fun SharedCompactStepper(
    value: String,
    onDec: () -> Unit,
    onInc: () -> Unit,
    onValueClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    Surface(
        color = MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(8.dp),
        modifier = modifier
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 2.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "−",
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .clickable(onClick = onDec)
                    .padding(horizontal = 8.dp, vertical = 6.dp)
            )
            Text(
                text = value,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .weight(1f)
                    .clickable(onClick = onValueClick)
                    .padding(vertical = 6.dp)
            )
            Text(
                text = "+",
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .clickable(onClick = onInc)
                    .padding(horizontal = 8.dp, vertical = 6.dp)
            )
        }
    }
}

@Composable
private fun SharedBigStepper(
    label: String,
    value: String,
    onDec: () -> Unit,
    onInc: () -> Unit,
    onValueClick: (() -> Unit)? = null
) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.align(Alignment.CenterHorizontally))
        Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth()) {
            Row(modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = onDec) { Text("−", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold) }
                Text(
                    value,
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    modifier = if (onValueClick != null) Modifier.clickable(onClick = onValueClick).padding(horizontal = 8.dp, vertical = 4.dp) else Modifier
                )
                TextButton(onClick = onInc) { Text("+", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold) }
            }
        }
    }
}
