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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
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

    var showAddExercise by remember { mutableStateOf(false) }
    var editingSetId by remember { mutableStateOf<String?>(null) }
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

        val curKey = activeKey
        if (curKey == null) {
            Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                LazyColumn(
                    modifier = Modifier.fillMaxSize().padding(12.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    if (blocks.isEmpty()) {
                        item {
                            Text("No exercises yet. Tap + to add one.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                    items(blocks, key = { it.id }) { blk ->
                        val blkSets = sets.filter { it.blockId == blk.id }
                        val exIds = blkSets.map { it.exerciseId }.distinct()
                        exIds.forEach { eId ->
                            val exSets = blkSets.filter { it.exerciseId == eId && it.parentSetId == null }
                            val done = exSets.count { it.isComplete == 1 }
                            Card(
                                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                                modifier = Modifier.fillMaxWidth().clickable { controller.selectExercise(blk.id, eId) }
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(12.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(exercises[eId]?.name ?: eId, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                        Text("$done / ${exSets.size} sets", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                    Text("Open ›", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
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
                            val plates = if (!isTime) WorkoutLogic.formatInlinePlates(wtDisp, unit) else null
                            item {
                                Card(
                                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                                    border = BorderStroke(1.5.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.6f))
                                ) {
                                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                            Text("Set ${idx + 1} / ${primary.size}", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                                            IconButton(onClick = { editingSetId = activeSet.id }) { Icon(Icons.Default.MoreVert, contentDescription = "Set settings") }
                                        }
                                        if (plates != null) {
                                            Text("◎ $plates", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                        if (!isTime) {
                                            SharedBigStepper("Load ($unit)", WorkoutLogic.formatNum(wtDisp).ifEmpty { "0" }, { controller.stepSet(activeSet.id, "weightKg", -step) }, { controller.stepSet(activeSet.id, "weightKg", step) })
                                            SharedBigStepper("Reps", "${activeSet.reps ?: 0}", { controller.stepSet(activeSet.id, "reps", -1.0) }, { controller.stepSet(activeSet.id, "reps", 1.0) })
                                        } else {
                                            SharedBigStepper("Duration (sec)", "${activeSet.durationSec ?: 60}s", { controller.stepSet(activeSet.id, "durationSec", -5.0) }, { controller.stepSet(activeSet.id, "durationSec", 5.0) })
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
                                    Text(ex?.name ?: eId, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                                    var prevWt: Double? = null
                                    cSets.forEachIndexed { idx, st ->
                                        val wtDisp = st.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: 0.0
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                                        ) {
                                            Text("${idx + 1}", fontWeight = FontWeight.Bold, modifier = Modifier.width(22.dp))
                                            if (!isTime) {
                                                OutlinedButton(onClick = { controller.stepSet(st.id, "weightKg", -step) }, modifier = Modifier.weight(1f)) { Text("− ${WorkoutLogic.formatNum(wtDisp)} +") }
                                                OutlinedButton(onClick = { controller.stepSet(st.id, "reps", 1.0) }, modifier = Modifier.weight(0.8f)) { Text("${st.reps ?: 0}r") }
                                            } else {
                                                OutlinedButton(onClick = { controller.stepSet(st.id, "durationSec", 5.0) }, modifier = Modifier.weight(1.8f)) { Text("${st.durationSec ?: 60}s") }
                                            }
                                            IconButton(onClick = { editingSetId = st.id }, modifier = Modifier.size(28.dp)) {
                                                Icon(Icons.Default.MoreVert, contentDescription = "Set options", modifier = Modifier.size(16.dp))
                                            }
                                            IconButton(onClick = { controller.toggleSetComplete(st.id, st.isComplete != 1) }, modifier = Modifier.size(32.dp)) {
                                                Icon(Icons.Default.Check, contentDescription = "Complete", tint = if (st.isComplete == 1) AppColors.Success else MaterialTheme.colorScheme.onSurfaceVariant)
                                            }
                                        }
                                        if (!isTime && st.weightKg != null && (prevWt == null || abs(wtDisp - prevWt!!) > 0.05)) {
                                            WorkoutLogic.formatInlinePlates(wtDisp, unit)?.let { p ->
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
                                        Text(if (wodTimer.running && wodTimer.blockId == activeBlk?.id) "⏸ Pause" else "▶ Start", fontWeight = FontWeight.Bold)
                                    }
                                    OutlinedButton(onClick = controller::resetWodTimer, modifier = Modifier.weight(1f).heightIn(min = 50.dp)) { Text("Reset") }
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
        val curRir = editSet.rir ?: 2.0
        ModalBottomSheet(onDismissRequest = { editingSetId = null }) {
            Column(modifier = Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Set Settings", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                Text(if (curRir == 0.0) "RIR: 0 (Failure)" else "RIR: ${WorkoutLogic.formatNum(curRir)}", style = MaterialTheme.typography.labelLarge)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(onClick = { controller.updateSetRir(editSet.id, max(0.0, curRir - 0.5)) }, modifier = Modifier.weight(1f)) { Text("−0.5 RIR") }
                    OutlinedButton(onClick = { controller.updateSetRir(editSet.id, curRir + 0.5) }, modifier = Modifier.weight(1f)) { Text("+0.5 RIR") }
                }
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = { controller.markSetAsFailure(editSet.id); editingSetId = null }) { Text("Taken to Failure") }
                    OutlinedButton(onClick = { controller.markSetAsWarmup(editSet.id); editingSetId = null }) { Text(if (editSet.setType == "warmup") "Make Working" else "Mark Warm-up") }
                }
                Spacer(Modifier.height(12.dp))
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
}

@Composable
private fun SharedBigStepper(label: String, value: String, onDec: () -> Unit, onInc: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.align(Alignment.CenterHorizontally))
        Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth()) {
            Row(modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = onDec) { Text("−", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold) }
                Text(value, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                TextButton(onClick = onInc) { Text("+", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold) }
            }
        }
    }
}
