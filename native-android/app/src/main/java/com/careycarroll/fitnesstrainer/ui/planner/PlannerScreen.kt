package com.careycarroll.fitnesstrainer.ui.planner

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle

@Composable
fun PlannerScreen(
    vm: PlannerViewModel,
    showWodMode: Boolean,
    onOpenSession: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val defs by vm.defs.collectAsStateWithLifecycle()
    val request by vm.request.collectAsStateWithLifecycle()
    val program by vm.program.collectAsStateWithLifecycle()
    val selectedWeekIdx by vm.selectedWeekIdx.collectAsStateWithLifecycle()
    val wodReq by vm.wodRequest.collectAsStateWithLifecycle()
    val wodSess by vm.wodSession.collectAsStateWithLifecycle()
    val wodDesc by vm.wodDescription.collectAsStateWithLifecycle()

    var styleMenuOpen by remember { mutableStateOf(false) }
    var profileMenuOpen by remember { mutableStateOf(false) }
    var splitMenuOpen by remember { mutableStateOf(false) }
    var wodBenchmarkMenuOpen by remember { mutableStateOf(false) }
    var wodEquipMenuOpen by remember { mutableStateOf(false) }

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
                        Text("Daily HIIT & WODs", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            FilterChip(
                                selected = wodReq.track == "hiit",
                                onClick = { vm.updateWodRequest { it.copy(track = "hiit") } },
                                label = { Text("Daily Full-Body HIIT") }
                            )
                            FilterChip(
                                selected = wodReq.track == "crossfit",
                                onClick = { vm.updateWodRequest { it.copy(track = "crossfit") } },
                                label = { Text("CrossFit Challenge") }
                            )
                        }

                        if (wodReq.track == "hiit") {
                            Text("Time Limit", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Row(
                                modifier = Modifier.horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                listOf(15, 20, 30, 45, 60).forEach { m ->
                                    FilterChip(
                                        selected = wodReq.sessionMinutes == m,
                                        onClick = { vm.updateWodRequest { it.copy(sessionMinutes = m) } },
                                        label = { Text("${m}m") }
                                    )
                                }
                            }
                        } else {
                            Box {
                                OutlinedButton(onClick = { wodBenchmarkMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                    Text("Challenge: $curBmName", maxLines = 1)
                                }
                                DropdownMenu(expanded = wodBenchmarkMenuOpen, onDismissRequest = { wodBenchmarkMenuOpen = false }) {
                                    DropdownMenuItem(
                                        text = { Text("Daily Benchmark (Rotates Daily)") },
                                        onClick = {
                                            wodBenchmarkMenuOpen = false
                                            vm.updateWodRequest { it.copy(benchmarkId = "daily") }
                                        }
                                    )
                                    loadedDefs.benchmarks.forEach { bm ->
                                        DropdownMenuItem(
                                            text = { Text("${bm.name} (${bm.category})") },
                                            onClick = {
                                                wodBenchmarkMenuOpen = false
                                                vm.updateWodRequest { it.copy(benchmarkId = bm.id) }
                                            }
                                        )
                                    }
                                }
                            }
                        }

                        Box {
                            OutlinedButton(onClick = { wodEquipMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                Text("Equipment: ${curWodEquip?.name ?: "Select"}", maxLines = 1)
                            }
                            DropdownMenu(expanded = wodEquipMenuOpen, onDismissRequest = { wodEquipMenuOpen = false }) {
                                loadedDefs.equipmentProfiles.forEach { pf ->
                                    DropdownMenuItem(
                                        text = { Text(pf.name) },
                                        onClick = {
                                            wodEquipMenuOpen = false
                                            vm.updateWodRequest { it.copy(equipmentProfileId = pf.id) }
                                        }
                                    )
                                }
                            }
                        }

                        Text("Experience Level", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            (1..5).forEach { lvl ->
                                FilterChip(
                                    selected = wodReq.skillLevel == lvl,
                                    onClick = { vm.updateWodRequest { it.copy(skillLevel = lvl) } },
                                    label = { Text("$lvl") }
                                )
                            }
                        }

                        OutlinedButton(onClick = vm::regenerateWod, modifier = Modifier.fillMaxWidth()) {
                            Text("↻ Regenerate Workout")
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
                                Button(onClick = {
                                    vm.launchGeneratedSession(
                                        genSession = sess,
                                        title = sess.dayLabel,
                                        source = if (wodReq.track == "crossfit") "benchmark" else "wod",
                                        onOpened = onOpenSession
                                    )
                                }) {
                                    Text("▶ Start")
                                }
                            }
                            if (wodDesc.isNotBlank()) {
                                Text(wodDesc, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            sess.blocks.flatMap { it.items }.forEach { itSpec ->
                                val target = itSpec.durationSec?.let { "${it}s work / ${itSpec.restSec}s rest" } ?: "${itSpec.reps ?: 0} reps"
                                Text("• ${itSpec.exerciseName}: ${itSpec.setCount} × $target", style = MaterialTheme.typography.bodySmall)
                            }
                        }
                    }
                }
            }

            item { Spacer(modifier = Modifier.height(24.dp)) }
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
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Program Builder", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)

                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(modifier = Modifier.weight(1f)) {
                            OutlinedButton(onClick = { styleMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                Text("Style: ${curStyle?.name ?: "Select"}", maxLines = 1)
                            }
                            DropdownMenu(expanded = styleMenuOpen, onDismissRequest = { styleMenuOpen = false }) {
                                loadedDefs.styles.forEach { st ->
                                    DropdownMenuItem(
                                        text = { Text("${st.name} (${st.domain})") },
                                        onClick = {
                                            styleMenuOpen = false
                                            vm.updateRequest { it.copy(styleId = st.id, splitId = null) }
                                        }
                                    )
                                }
                            }
                        }
                        Box(modifier = Modifier.weight(1f)) {
                            OutlinedButton(onClick = { profileMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                Text("Gym: ${curProfile?.name ?: "Select"}", maxLines = 1)
                            }
                            DropdownMenu(expanded = profileMenuOpen, onDismissRequest = { profileMenuOpen = false }) {
                                loadedDefs.equipmentProfiles.forEach { pf ->
                                    DropdownMenuItem(
                                        text = { Text(pf.name) },
                                        onClick = {
                                            profileMenuOpen = false
                                            vm.updateRequest { it.copy(equipmentProfileId = pf.id) }
                                        }
                                    )
                                }
                            }
                        }
                    }

                    val curSplitLabel = request.splitId?.let { id -> loadedDefs.splits.find { it.id == id }?.name }
                        ?: "Auto (${program?.splitName ?: "${request.daysPerWeek}d"})"
                    Box {
                        OutlinedButton(onClick = { splitMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                            Text("Split: $curSplitLabel", maxLines = 1)
                        }
                        DropdownMenu(expanded = splitMenuOpen, onDismissRequest = { splitMenuOpen = false }) {
                            DropdownMenuItem(
                                text = { Text("Auto (match sessions/week)") },
                                onClick = {
                                    splitMenuOpen = false
                                    vm.updateRequest { it.copy(splitId = null) }
                                }
                            )
                            loadedDefs.splits.forEach { sp ->
                                DropdownMenuItem(
                                    text = { Text("${sp.name} (${sp.daysPerWeek}d)") },
                                    onClick = {
                                        splitMenuOpen = false
                                        vm.updateRequest { it.copy(splitId = sp.id, daysPerWeek = sp.daysPerWeek) }
                                    }
                                )
                            }
                        }
                    }

                    Text("Days I can train", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun").forEach { d ->
                            val active = d in request.availableDays
                            FilterChip(
                                selected = active,
                                onClick = {
                                    vm.updateRequest { r ->
                                        val next = if (active && r.availableDays.size > 1) r.availableDays - d else if (!active) r.availableDays + d else r.availableDays
                                        r.copy(availableDays = next)
                                    }
                                },
                                label = { Text(d.replaceFirstChar { it.uppercase() }) }
                            )
                        }
                    }

                    Text("Sessions / week", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        (1..7).forEach { d ->
                            FilterChip(
                                selected = request.daysPerWeek == d,
                                onClick = { vm.updateRequest { it.copy(daysPerWeek = d, splitId = null) } },
                                label = { Text("$d") }
                            )
                        }
                    }

                    Text("Block length (weeks)", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        listOf(1, 2, 3, 4, 6, 8, 12).forEach { w ->
                            FilterChip(
                                selected = request.blockWeeks == w,
                                onClick = { vm.updateRequest { it.copy(blockWeeks = w) } },
                                label = { Text("${w}w") }
                            )
                        }
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text("Exp:", style = MaterialTheme.typography.bodySmall)
                            (1..5).forEach { lvl ->
                                FilterChip(
                                    selected = request.skillLevel == lvl,
                                    onClick = { vm.updateRequest { it.copy(skillLevel = lvl) } },
                                    label = { Text("$lvl") }
                                )
                            }
                        }
                        OutlinedButton(onClick = { vm.updateRequest { it.copy(seed = it.seed + 1L) } }) {
                            Text("🎲 Reseed")
                        }
                    }

                    if (program != null) {
                        Text(
                            text = "${program!!.styleName} · ${program!!.splitName} · ${weeks.size} weeks",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
        }

        if (weeks.isNotEmpty()) {
            item(key = "week_tabs") {
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    weeks.forEachIndexed { idx, w ->
                        FilterChip(
                            selected = idx == selectedWeekIdx,
                            onClick = { vm.selectWeek(idx) },
                            label = { Text(if (w.isDeload) "Week ${w.week} (Deload)" else "Week ${w.week}") }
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
                                    Surface(
                                        color = bg,
                                        shape = RoundedCornerShape(8.dp)
                                    ) {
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
                                    vm.launchGeneratedSession(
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
}
