package com.careycarroll.fitnesstrainer.ui.planner

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.PrimaryScrollableTabRow
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.ProgramScheduler
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.ui.home.SharedDatePickerSheet

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun PlannerContent(
    controller: SharedPlannerController,
    showWodMode: Boolean,
    onOpenSession: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val defs by controller.defs.collectAsState()
    val request by controller.request.collectAsState()
    val program by controller.program.collectAsState()
    val selectedWeekIdx by controller.selectedWeekIdx.collectAsState()
    val wodReq by controller.wodRequest.collectAsState()
    val wodSess by controller.wodSession.collectAsState()
    val wodDesc by controller.wodDescription.collectAsState()
    val substitutionNotices by controller.substitutionNotices.collectAsState()

    var activePlannerSheet by remember { mutableStateOf<String?>(null) }
    var activeWodSheet by remember { mutableStateOf<String?>(null) }
    var showPlannerControls by remember { mutableStateOf(true) }
    var showWodControls by remember { mutableStateOf(true) }
    var scheduledBanner by remember { mutableStateOf<String?>(null) }

    val loadedDefs = defs
    if (loadedDefs == null) {
        Column(modifier = modifier.fillMaxSize().padding(16.dp)) {
            Text("Loading planner definitions…", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        return
    }

    if (showWodMode) {
        val curWodEquip = loadedDefs.equipmentProfiles.find { it.id == wodReq.equipmentProfileId } ?: loadedDefs.equipmentProfiles.firstOrNull()
        val curBmName = if (wodReq.benchmarkId == "daily") "Daily Benchmark (Rotates)" else (loadedDefs.benchmarks.find { it.id == wodReq.benchmarkId }?.name ?: wodReq.benchmarkId)
        var editWodMode by remember { mutableStateOf(false) }
        var editingWodBlockIdx by remember { mutableStateOf<Int?>(null) }
        var editingWodItem by remember { mutableStateOf<Pair<Int, Int>?>(null) }
        var wodExercisePickerTarget by remember { mutableStateOf<Pair<Int, Int?>?>(null) }

        LazyColumn(
            modifier = modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item(key = "wod_controls") {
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
                            Column(modifier = Modifier.weight(1f)) {
                                Text("Daily HIIT & WODs", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                                if (!showWodControls) {
                                    Text(
                                        text = "${if (wodReq.track == "hiit") "${wodReq.sessionMinutes}m HIIT" else curBmName} · ${curWodEquip?.name ?: ""} · Lv ${wodReq.skillLevel}",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                            }
                            TextButton(onClick = { showWodControls = !showWodControls }) {
                                Text(if (showWodControls) "Hide ▴" else "Edit ▾")
                            }
                        }
                        if (showWodControls) {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                FilterChip(
                                    selected = wodReq.track == "hiit",
                                    onClick = { controller.updateWodRequest { it.copy(track = "hiit") } },
                                    label = { Text("Daily Full-Body HIIT") },
                                    modifier = Modifier.weight(1f)
                                )
                                FilterChip(
                                    selected = wodReq.track == "crossfit",
                                    onClick = { controller.updateWodRequest { it.copy(track = "crossfit") } },
                                    label = { Text("CrossFit Challenge") },
                                    modifier = Modifier.weight(1f)
                                )
                            }
                            HorizontalDivider()
                            if (wodReq.track == "hiit") {
                                PlannerSummaryRow(
                                    title = "Time Limit",
                                    subtitle = "Session duration",
                                    valueLabel = "${wodReq.sessionMinutes}m",
                                    onClick = { activeWodSheet = "time" }
                                )
                            } else {
                                PlannerSummaryRow(
                                    title = "Challenge",
                                    subtitle = "CrossFit benchmark WOD",
                                    valueLabel = curBmName,
                                    onClick = { activeWodSheet = "benchmark" }
                                )
                            }
                            PlannerSummaryRow(
                                title = "Equipment",
                                subtitle = "Available gear profile",
                                valueLabel = curWodEquip?.name ?: "Select",
                                onClick = { activeWodSheet = "equip" }
                            )
                            PlannerSummaryRow(
                                title = "Experience Level",
                                subtitle = "Movement & pacing tier",
                                valueLabel = "Lv ${wodReq.skillLevel}",
                                onClick = { activeWodSheet = "skill" }
                            )
                            OutlinedButton(onClick = controller::regenerateWod, modifier = Modifier.fillMaxWidth()) {
                                Text("↻ Regenerate Workout")
                            }
                        }
                    }
                }
            }

            wodSess?.let { sess ->
                item(key = "wod_preview") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.55f)),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(sess.dayLabel, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                                    TextButton(onClick = { editWodMode = !editWodMode }) {
                                        Text(if (editWodMode) "Done" else "Edit")
                                    }
                                    Button(onClick = {
                                        controller.launchGeneratedSession(
                                            genSession = sess,
                                            title = sess.dayLabel,
                                            source = if (wodReq.track == "crossfit") "benchmark" else "wod",
                                            onOpened = onOpenSession
                                        )
                                    }) {
                                        Text("▶ Start")
                                    }
                                }
                            }
                            if (wodDesc.isNotBlank()) {
                                Text(wodDesc, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            sess.blocks.forEachIndexed { bIdx, blk ->
                                val blkHeader = buildString {
                                    append(blk.title?.takeIf { it.isNotBlank() } ?: WorkoutLogic.blockLabel(blk.blockType))
                                    blk.roundsTarget?.let { append(" · $it rounds") }
                                    blk.timeCapSec?.let { append(" · ${it / 60}m cap") }
                                }
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    if (sess.blocks.size > 1 || editWodMode || blk.roundsTarget != null || blk.timeCapSec != null) {
                                        Text(
                                            text = blkHeader,
                                            style = MaterialTheme.typography.labelMedium,
                                            fontWeight = FontWeight.Bold,
                                            color = MaterialTheme.colorScheme.primary,
                                            modifier = Modifier.weight(1f)
                                        )
                                    } else {
                                        Spacer(modifier = Modifier.weight(1f))
                                    }
                                    if (editWodMode) {
                                        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                            TextButton(onClick = { editingWodBlockIdx = bIdx }) { Text("Format") }
                                            TextButton(onClick = { wodExercisePickerTarget = bIdx to null }) { Text("+ Exercise") }
                                        }
                                    }
                                }
                                blk.items.forEachIndexed { iIdx, itSpec ->
                                    val target = itSpec.durationSec?.let { "${it}s work / ${itSpec.restSec}s rest" } ?: "${itSpec.reps ?: 0} reps"
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .let { m ->
                                                if (editWodMode) m.clip(RoundedCornerShape(6.dp)).clickable { editingWodItem = bIdx to iIdx }.padding(vertical = 4.dp, horizontal = 4.dp)
                                                else m
                                            },
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text(
                                            "• ${itSpec.exerciseName}: ${itSpec.setCount} × $target",
                                            style = MaterialTheme.typography.bodySmall,
                                            modifier = Modifier.weight(1f)
                                        )
                                        if (editWodMode) {
                                            Icon(
                                                imageVector = Icons.Default.Edit,
                                                contentDescription = "Edit movement",
                                                tint = MaterialTheme.colorScheme.primary,
                                                modifier = Modifier.padding(start = 6.dp)
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            item { Spacer(modifier = Modifier.height(24.dp)) }
        }

        if (activeWodSheet != null) {
            ModalBottomSheet(
                onDismissRequest = { activeWodSheet = null },
                sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 18.dp)
                        .padding(bottom = 28.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    val sheetTitle = when (activeWodSheet) {
                        "time" -> "HIIT Time Limit"
                        "benchmark" -> "CrossFit Challenge"
                        "equip" -> "Equipment Profile"
                        else -> "Experience Level"
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(sheetTitle, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        TextButton(onClick = { activeWodSheet = null }) { Text("Done") }
                    }
                    HorizontalDivider()
                    when (activeWodSheet) {
                        "time" -> listOf(15, 20, 30, 45, 60).forEach { m ->
                            PlannerSheetOption(
                                label = "$m minutes",
                                selected = wodReq.sessionMinutes == m,
                                onClick = {
                                    controller.updateWodRequest { it.copy(sessionMinutes = m) }
                                    activeWodSheet = null
                                }
                            )
                        }
                        "benchmark" -> LazyColumn(
                            modifier = Modifier.weight(1f, fill = false),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            item {
                                PlannerSheetOption(
                                    label = "Daily Benchmark (Rotates Daily)",
                                    selected = wodReq.benchmarkId == "daily",
                                    onClick = {
                                        controller.updateWodRequest { it.copy(benchmarkId = "daily") }
                                        activeWodSheet = null
                                    }
                                )
                            }
                            items(loadedDefs.benchmarks) { bm ->
                                PlannerSheetOption(
                                    label = "${bm.name} (${bm.category})",
                                    selected = wodReq.benchmarkId == bm.id,
                                    onClick = {
                                        controller.updateWodRequest { it.copy(benchmarkId = bm.id) }
                                        activeWodSheet = null
                                    }
                                )
                            }
                        }
                        "equip" -> loadedDefs.equipmentProfiles.forEach { pf ->
                            PlannerSheetOption(
                                label = pf.name,
                                selected = wodReq.equipmentProfileId == pf.id,
                                onClick = {
                                    controller.updateWodRequest { it.copy(equipmentProfileId = pf.id) }
                                    activeWodSheet = null
                                }
                            )
                        }
                        "skill" -> (1..5).forEach { lvl ->
                            PlannerSheetOption(
                                label = "Level $lvl",
                                selected = wodReq.skillLevel == lvl,
                                onClick = {
                                    controller.updateWodRequest { it.copy(skillLevel = lvl) }
                                    activeWodSheet = null
                                }
                            )
                        }
                    }
                }
            }
        }

        editingWodBlockIdx?.let { bIdx ->
            val blk = wodSess?.blocks?.getOrNull(bIdx)
            if (blk != null) {
                var blockType by remember(bIdx, blk.blockType) { mutableStateOf(blk.blockType) }
                var roundsText by remember(bIdx, blk.roundsTarget) { mutableStateOf(blk.roundsTarget?.toString() ?: "") }
                var capMinText by remember(bIdx, blk.timeCapSec) {
                    mutableStateOf(blk.timeCapSec?.let { (it / 60).coerceAtLeast(1).toString() } ?: "")
                }
                ModalBottomSheet(onDismissRequest = { editingWodBlockIdx = null }) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text("WOD Block Format", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            listOf("circuit", "emom", "amrap", "for_time", "tabata", "superset").forEach { t ->
                                FilterChip(
                                    selected = blockType == t,
                                    onClick = { blockType = t },
                                    label = { Text(WorkoutLogic.blockLabel(t)) }
                                )
                            }
                        }
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            OutlinedTextField(
                                value = roundsText,
                                onValueChange = { roundsText = it.filter { c -> c.isDigit() } },
                                label = { Text("Rounds") },
                                placeholder = { Text("e.g. 4") },
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                singleLine = true,
                                modifier = Modifier.weight(1f)
                            )
                            OutlinedTextField(
                                value = capMinText,
                                onValueChange = { capMinText = it.filter { c -> c.isDigit() } },
                                label = { Text("Time Cap (min)") },
                                placeholder = { Text("e.g. 15") },
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                singleLine = true,
                                modifier = Modifier.weight(1f)
                            )
                        }
                        Button(
                            onClick = {
                                controller.updateWodBlock(
                                    blockIdx = bIdx,
                                    blockType = blockType,
                                    roundsTarget = roundsText.toIntOrNull()?.takeIf { it > 0 },
                                    timeCapSec = capMinText.toIntOrNull()?.takeIf { it > 0 }?.times(60)
                                )
                                editingWodBlockIdx = null
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("Save Format") }
                    }
                }
            }
        }

        editingWodItem?.let { (bIdx, iIdx) ->
            val spec = wodSess?.blocks?.getOrNull(bIdx)?.items?.getOrNull(iIdx)
            if (spec != null) {
                val isTimed = spec.durationSec != null
                var setsText by remember(bIdx, iIdx) { mutableStateOf(spec.setCount.toString()) }
                var targetText by remember(bIdx, iIdx) {
                    mutableStateOf((spec.durationSec ?: spec.reps ?: 10).toString())
                }
                var restText by remember(bIdx, iIdx) { mutableStateOf(spec.restSec.toString()) }
                ModalBottomSheet(onDismissRequest = { editingWodItem = null }) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text(spec.exerciseName, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedTextField(
                                value = setsText,
                                onValueChange = { setsText = it.filter { c -> c.isDigit() } },
                                label = { Text("Sets / Rds") },
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                singleLine = true,
                                modifier = Modifier.weight(1f)
                            )
                            OutlinedTextField(
                                value = targetText,
                                onValueChange = { targetText = it.filter { c -> c.isDigit() } },
                                label = { Text(if (isTimed) "Work (sec)" else "Reps") },
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                singleLine = true,
                                modifier = Modifier.weight(1f)
                            )
                            OutlinedTextField(
                                value = restText,
                                onValueChange = { restText = it.filter { c -> c.isDigit() } },
                                label = { Text("Rest (sec)") },
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                singleLine = true,
                                modifier = Modifier.weight(1f)
                            )
                        }
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedButton(
                                onClick = {
                                    editingWodItem = null
                                    wodExercisePickerTarget = bIdx to iIdx
                                },
                                modifier = Modifier.weight(1f)
                            ) { Text("Swap Exercise") }
                            Button(
                                onClick = {
                                    val s = setsText.toIntOrNull()?.coerceAtLeast(1) ?: spec.setCount
                                    val t = targetText.toIntOrNull()?.coerceAtLeast(1) ?: (spec.durationSec ?: spec.reps ?: 10)
                                    val r = restText.toIntOrNull()?.coerceAtLeast(0) ?: spec.restSec
                                    controller.updateWodItem(
                                        blockIdx = bIdx,
                                        itemIdx = iIdx,
                                        setCount = s,
                                        reps = if (isTimed) null else t,
                                        durationSec = if (isTimed) t else null,
                                        restSec = r
                                    )
                                    editingWodItem = null
                                },
                                modifier = Modifier.weight(1f)
                            ) { Text("Save") }
                        }
                    }
                }
            }
        }

        wodExercisePickerTarget?.let { (bIdx, iIdx) ->
            var exQuery by remember { mutableStateOf("") }
            val filteredEx = remember(loadedDefs.exercises, exQuery) {
                val q = exQuery.trim().lowercase()
                val base = if (q.isEmpty()) loadedDefs.exercises else loadedDefs.exercises.filter {
                    it.name.lowercase().contains(q) || it.primaryMuscles.any { m -> m.lowercase().contains(q) }
                }
                base.take(50)
            }
            ModalBottomSheet(
                onDismissRequest = { wodExercisePickerTarget = null },
                sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
            ) {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        text = if (iIdx != null) "Swap Movement" else "Add Movement to WOD",
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold
                    )
                    OutlinedTextField(
                        value = exQuery,
                        onValueChange = { exQuery = it },
                        placeholder = { Text("Search exercises…") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    LazyColumn(
                        modifier = Modifier.heightIn(max = 360.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        items(filteredEx, key = { it.id }) { ex ->
                            PlannerSheetOption(
                                label = ex.name,
                                selected = false,
                                onClick = {
                                    if (iIdx != null) controller.swapWodItem(bIdx, iIdx, ex)
                                    else controller.addWodExercise(bIdx, ex)
                                    wodExercisePickerTarget = null
                                }
                            )
                        }
                    }
                }
            }
        }
        return
    }

    val curStyle = loadedDefs.styles.find { it.id == request.styleId } ?: loadedDefs.styles.firstOrNull()
    val curProfile = loadedDefs.equipmentProfiles.find { it.id == request.equipmentProfileId } ?: loadedDefs.equipmentProfiles.firstOrNull()
    val weeks = program?.weeks ?: emptyList()
    val activeWeek = weeks.getOrNull(selectedWeekIdx) ?: weeks.firstOrNull()

    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item(key = "planner_controls") {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                val curSplitLabel = request.splitId?.let { id -> loadedDefs.splits.find { it.id == id }?.name }
                    ?: "Auto (${program?.splitName ?: "${request.daysPerWeek}d"})"
                val daysLabel = request.availableDays.joinToString(", ") { it.take(2).replaceFirstChar { c -> c.uppercase() } }
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(bottom = 4.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                            Text(
                                "Program Builder",
                                style = MaterialTheme.typography.titleMedium,
                                fontWeight = FontWeight.Bold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            if (!showPlannerControls) {
                                Text(
                                    text = "${curStyle?.name ?: "Program"} · ${request.daysPerWeek}d × ${request.blockWeeks}w · Lv ${request.skillLevel}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            if (showPlannerControls) {
                                OutlinedButton(onClick = { controller.updateRequest { it.copy(seed = it.seed + 1L) } }) {
                                    Text("Reseed")
                                }
                            }
                            TextButton(onClick = { showPlannerControls = !showPlannerControls }) {
                                Text(if (showPlannerControls) "Hide ▴" else "Edit ▾")
                            }
                        }
                    }
                    if (showPlannerControls) {
                        HorizontalDivider()
                        PlannerSummaryRow(
                            title = "Training Style",
                            subtitle = curStyle?.domain?.replaceFirstChar { it.uppercase() } ?: "Program focus",
                            valueLabel = curStyle?.name ?: "Select",
                            onClick = { activePlannerSheet = "style" }
                        )
                        PlannerSummaryRow(
                            title = "Equipment Profile",
                            subtitle = "Available gym gear",
                            valueLabel = curProfile?.name ?: "Select",
                            onClick = { activePlannerSheet = "gym" }
                        )
                        PlannerSummaryRow(
                            title = "Weekly Split",
                            subtitle = "Session structure",
                            valueLabel = curSplitLabel,
                            onClick = { activePlannerSheet = "split" }
                        )
                        PlannerSummaryRow(
                            title = "Schedule",
                            subtitle = daysLabel,
                            valueLabel = "${request.daysPerWeek}d / wk",
                            onClick = { activePlannerSheet = "schedule" }
                        )
                        PlannerSummaryRow(
                            title = "Block & Level",
                            subtitle = "Mesocycle weeks, level & lift variance (${request.liftVariance}%)",
                            valueLabel = "${request.blockWeeks}w · Lv ${request.skillLevel}",
                            onClick = { activePlannerSheet = "block_level" }
                        )
                    }
                }
            }
        }

        if (substitutionNotices.isNotEmpty()) {
            item(key = "sub_notices") {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("Equipment Substitutions", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
                        substitutionNotices.forEach { n ->
                            Text("• $n", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            }
        }

        if (weeks.isNotEmpty()) {
            item(key = "schedule_program_bar") {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                Text(
                                    text = program?.styleName ?: "Program",
                                    style = MaterialTheme.typography.titleSmall,
                                    fontWeight = FontWeight.Bold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = "${weeks.size} wks · ${weeks.sumOf { it.sessions.size }} workouts",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            Button(onClick = { activePlannerSheet = "schedule_program" }) {
                                Text("Schedule")
                            }
                        }
                        if (scheduledBanner != null) {
                            Surface(
                                color = MaterialTheme.colorScheme.primary.copy(alpha = 0.12f),
                                shape = RoundedCornerShape(8.dp)
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text(
                                        text = scheduledBanner!!,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.primary,
                                        fontWeight = FontWeight.SemiBold,
                                        modifier = Modifier.weight(1f)
                                    )
                                    TextButton(onClick = { scheduledBanner = null }) {
                                        Text("Dismiss")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            item(key = "week_tabs") {
                PrimaryScrollableTabRow(
                    selectedTabIndex = selectedWeekIdx.coerceIn(0, weeks.lastIndex),
                    edgePadding = 0.dp
                ) {
                    weeks.forEachIndexed { idx, w ->
                        Tab(
                            selected = idx == selectedWeekIdx,
                            onClick = { controller.selectWeek(idx) },
                            text = { Text(if (w.isDeload) "W${w.week} (Deload)" else "Week ${w.week}", maxLines = 1) }
                        )
                    }
                }
            }
        }

        if (activeWeek != null) {
            val trainedMuscles = activeWeek.volume.values
                .filter { it.total > 0.0 }
                .sortedByDescending { it.total }
            if (trainedMuscles.isNotEmpty()) {
                item(key = "weekly_volume_${activeWeek.week}") {
                    val overMrv = activeWeek.volumeConcerns.filter { it.verdict == "over-mrv" }
                    Card(
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text(
                                "Weekly Muscle Volume (sets · direct + ½ indirect)",
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.SemiBold
                            )
                            if (overMrv.isNotEmpty()) {
                                val names = overMrv.joinToString(", ") {
                                    "${it.muscle.replace('_', ' ')} (${it.total}/${it.landmark?.mrv ?: "?"})"
                                }
                                Text(
                                    "⚠ Above MRV: $names",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.error,
                                    fontWeight = FontWeight.Medium
                                )
                            }
                            Row(
                                modifier = Modifier.horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                trainedMuscles.forEach { report ->
                                    val isOver = report.verdict == "over-mrv"
                                    val isProductive = report.verdict == "productive"
                                    val bg = when {
                                        isOver -> MaterialTheme.colorScheme.errorContainer
                                        isProductive -> MaterialTheme.colorScheme.primaryContainer
                                        else -> MaterialTheme.colorScheme.surfaceVariant
                                    }
                                    val fg = when {
                                        isOver -> MaterialTheme.colorScheme.onErrorContainer
                                        isProductive -> MaterialTheme.colorScheme.onPrimaryContainer
                                        else -> MaterialTheme.colorScheme.onSurfaceVariant
                                    }
                                    val cap = report.landmark?.mrv?.let { "/$it" } ?: ""
                                    val totalText = if (report.total % 1.0 == 0.0) report.total.toInt().toString() else report.total.toString()
                                    Surface(color = bg, shape = RoundedCornerShape(8.dp)) {
                                        Text(
                                            text = "${report.muscle.replace('_', ' ')}: $totalText$cap",
                                            style = MaterialTheme.typography.labelSmall,
                                            color = fg,
                                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
            itemsIndexed(activeWeek.sessions, key = { idx, s -> "${activeWeek.week}_${idx}_${s.dayLabel}" }) { _, sess ->
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(sess.dayLabel, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                            Button(
                                onClick = {
                                    controller.launchGeneratedSession(
                                        genSession = sess,
                                        title = "W${activeWeek.week} · ${sess.dayLabel}",
                                        source = "planner",
                                        onOpened = onOpenSession
                                    )
                                }
                            ) {
                                Text("▶ Start")
                            }
                        }
                        sess.blocks.flatMap { it.items }.forEach { itSpec ->
                            val target = itSpec.durationSec?.let { "${it}s" } ?: "${itSpec.reps ?: 8} reps"
                            val pct = itSpec.intensityPct?.let { " @ $it% 1RM" } ?: ""
                            Text(
                                "• ${itSpec.exerciseName}: ${itSpec.setCount} × $target$pct (RIR ${itSpec.rir})",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }
            }
        }

        item { Spacer(modifier = Modifier.height(24.dp)) }
    }

    if (activePlannerSheet != null) {
        ModalBottomSheet(
            onDismissRequest = { activePlannerSheet = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                val sheetTitle = when (activePlannerSheet) {
                    "schedule_program" -> "Schedule Program"
                    "style" -> "Training Style"
                    "gym" -> "Equipment Profile"
                    "split" -> "Weekly Split"
                    "schedule" -> "Schedule & Frequency"
                    else -> "Block Length & Experience"
                }
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(sheetTitle, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { activePlannerSheet = null }) { Text("Done") }
                }
                HorizontalDivider()

                when (activePlannerSheet) {
                    "schedule_program" -> {
                        val today = remember { todayIsoDate() }
                        val tomorrow = remember(today) { DateHelper.addDays(today, 1) }
                        val nextMonday = remember(today) {
                            var d = DateHelper.addDays(today, 1)
                            var steps = 0
                            while (DateHelper.dayOfWeekShort(d) != "mon" && steps < 7) {
                                d = DateHelper.addDays(d, 1)
                                steps++
                            }
                            d
                        }
                        val allowedTokens = remember(request.availableDays) {
                            request.availableDays.map { it.lowercase() }.toSet()
                        }
                        val defaultStart = remember(today, allowedTokens) {
                            if (allowedTokens.isEmpty() || allowedTokens.size >= 7) today
                            else {
                                var d = today
                                var steps = 0
                                while (DateHelper.dayOfWeekShort(d) !in allowedTokens && steps < 7) {
                                    d = DateHelper.addDays(d, 1)
                                    steps++
                                }
                                d
                            }
                        }
                        var startDate by remember(defaultStart) { mutableStateOf(defaultStart) }
                        var replaceFuturePlanned by remember { mutableStateOf(true) }
                        var showDatePicker by remember { mutableStateOf(false) }

                        val preview = remember(program, startDate, request.availableDays) {
                            program?.let { ProgramScheduler.computeSchedule(it, startDate, request.availableDays) }.orEmpty()
                        }
                        val week1Preview = remember(preview) {
                            val firstWeekNum = preview.firstOrNull()?.weekNumber
                            preview.filter { it.weekNumber == firstWeekNum }
                        }

                        Text("Start Date", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            FilterChip(selected = startDate == today, onClick = { startDate = today }, label = { Text("Today") })
                            FilterChip(selected = startDate == tomorrow, onClick = { startDate = tomorrow }, label = { Text("Tomorrow") })
                            FilterChip(selected = startDate == nextMonday, onClick = { startDate = nextMonday }, label = { Text("Next Mon") })
                            FilterChip(
                                selected = startDate != today && startDate != tomorrow && startDate != nextMonday,
                                onClick = { showDatePicker = true },
                                label = { Text("Pick Date…") }
                            )
                        }
                        Text(
                            text = "Starts $startDate (${DateHelper.dayOfWeekShort(startDate).uppercase()}) · ${preview.size} workouts" +
                                (preview.lastOrNull()?.let { " (ends ${it.isoDate})" } ?: ""),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )

                        Text("Week 1 Preview", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(max = 200.dp)
                                .verticalScroll(rememberScrollState()),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            week1Preview.forEach { entry ->
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text(
                                        text = "${DateHelper.dayOfWeekShort(entry.isoDate).replaceFirstChar { it.uppercase() }} ${entry.isoDate}",
                                        style = MaterialTheme.typography.bodySmall,
                                        fontWeight = FontWeight.SemiBold,
                                        color = MaterialTheme.colorScheme.primary
                                    )
                                    Text(
                                        text = entry.session.dayLabel,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.padding(start = 12.dp)
                                    )
                                }
                            }
                        }

                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { replaceFuturePlanned = !replaceFuturePlanned }
                                .padding(vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Checkbox(
                                checked = replaceFuturePlanned,
                                onCheckedChange = { replaceFuturePlanned = it }
                            )
                            Text(
                                text = "Replace existing planned workouts from start date",
                                style = MaterialTheme.typography.bodySmall
                            )
                        }

                        Button(
                            onClick = {
                                val chosenStart = startDate
                                controller.scheduleProgram(chosenStart, replaceFuturePlanned) { count ->
                                    scheduledBanner = "✓ Scheduled $count workouts starting $chosenStart"
                                    activePlannerSheet = null
                                }
                            },
                            enabled = preview.isNotEmpty(),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text("Confirm & Schedule (${preview.size} workouts)")
                        }

                        if (showDatePicker) {
                            SharedDatePickerSheet(
                                title = "Pick Program Start Date",
                                initialDate = startDate,
                                confirmLabel = "Select",
                                onDismiss = { showDatePicker = false },
                                onConfirm = { picked ->
                                    startDate = picked
                                    showDatePicker = false
                                }
                            )
                        }
                    }
                    "style" -> LazyColumn(
                        modifier = Modifier.weight(1f, fill = false),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(loadedDefs.styles) { st ->
                            PlannerSheetOption(
                                label = "${st.name} (${st.domain})",
                                selected = request.styleId == st.id,
                                onClick = {
                                    controller.updateRequest { it.copy(styleId = st.id, splitId = null) }
                                    activePlannerSheet = null
                                }
                            )
                        }
                    }
                    "gym" -> loadedDefs.equipmentProfiles.forEach { pf ->
                        PlannerSheetOption(
                            label = pf.name,
                            selected = request.equipmentProfileId == pf.id,
                            onClick = {
                                controller.updateRequest { it.copy(equipmentProfileId = pf.id) }
                                activePlannerSheet = null
                            }
                        )
                    }
                    "split" -> LazyColumn(
                        modifier = Modifier.weight(1f, fill = false),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        item {
                            PlannerSheetOption(
                                label = "Auto (match sessions/week)",
                                selected = request.splitId == null,
                                onClick = {
                                    controller.updateRequest { it.copy(splitId = null) }
                                    activePlannerSheet = null
                                }
                            )
                        }
                        items(loadedDefs.splits) { sp ->
                            PlannerSheetOption(
                                label = "${sp.name} (${sp.daysPerWeek}d)",
                                selected = request.splitId == sp.id,
                                onClick = {
                                    controller.updateRequest { it.copy(splitId = sp.id, daysPerWeek = sp.daysPerWeek) }
                                    activePlannerSheet = null
                                }
                            )
                        }
                    }
                    "schedule" -> {
                        Text("Days I can train", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun").forEach { d ->
                                val active = d in request.availableDays
                                FilterChip(
                                    selected = active,
                                    onClick = {
                                        controller.updateRequest { r ->
                                            val next = if (active && r.availableDays.size > 1) r.availableDays - d else if (!active) r.availableDays + d else r.availableDays
                                            r.copy(availableDays = next)
                                        }
                                    },
                                    label = { Text(d.replaceFirstChar { it.uppercase() }) }
                                )
                            }
                        }
                        Text("Sessions / week", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            (1..7).forEach { d ->
                                FilterChip(
                                    selected = request.daysPerWeek == d,
                                    onClick = { controller.updateRequest { it.copy(daysPerWeek = d, splitId = null) } },
                                    label = { Text("${d}d") }
                                )
                            }
                        }
                    }
                    else -> {
                        Text("Mesocycle Length", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            listOf(1, 2, 3, 4, 6, 8, 12).forEach { w ->
                                FilterChip(
                                    selected = request.blockWeeks == w,
                                    onClick = { controller.updateRequest { it.copy(blockWeeks = w) } },
                                    label = { Text("${w}w") }
                                )
                            }
                        }
                        Text("Experience Level", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            (1..5).forEach { lvl ->
                                FilterChip(
                                    selected = request.skillLevel == lvl,
                                    onClick = { controller.updateRequest { it.copy(skillLevel = lvl) } },
                                    label = { Text("Lv $lvl") }
                                )
                            }
                        }
                        Text(
                            "Lift Variance: ${request.liftVariance}% (${when { request.liftVariance <= 20 -> "Normal Lifts"; request.liftVariance >= 80 -> "High Variety"; else -> "Balanced" }})",
                            style = MaterialTheme.typography.labelLarge,
                            fontWeight = FontWeight.SemiBold
                        )
                        Slider(
                            value = request.liftVariance.toFloat(),
                            onValueChange = { v -> controller.updateRequest { it.copy(liftVariance = v.toInt()) } },
                            valueRange = 0f..100f
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun PlannerSummaryRow(
    title: String,
    subtitle: String,
    valueLabel: String,
    onClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(8.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 4.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 10.dp)) {
            Text(
                title,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                subtitle,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Surface(
            modifier = Modifier.widthIn(max = 180.dp),
            color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
            shape = RoundedCornerShape(8.dp),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.primary)
        ) {
            Text(
                text = valueLabel,
                color = MaterialTheme.colorScheme.primary,
                style = MaterialTheme.typography.labelMedium,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp)
            )
        }
    }
}

@Composable
private fun PlannerSheetOption(
    label: String,
    selected: Boolean,
    onClick: () -> Unit
) {
    OutlinedButton(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth()
    ) {
        Text(
            text = if (selected) "✓ $label" else label,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium
        )
    }
}
