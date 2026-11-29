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
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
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

    var styleMenuOpen by remember { mutableStateOf(false) }
    var profileMenuOpen by remember { mutableStateOf(false) }

    val loadedDefs = defs
    if (loadedDefs == null) {
        Column(modifier = modifier.fillMaxSize().padding(16.dp)) {
            Text("Loading planner definitions…", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        return
    }

    if (showWodMode) {
        LazyColumn(
            modifier = modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item(key = "wod_header") {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("WOD & CrossFit Benchmarks", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                        Text(
                            "Launch classic Girl & Hero WODs directly into the Workout Logger with pre-configured timers.",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
            items(loadedDefs.benchmarks, key = { it.id }) { bm ->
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
                            Column(modifier = Modifier.weight(1f)) {
                                Text(bm.name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                Text(
                                    "${bm.category} · ${bm.blockType.uppercase()}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                            Button(onClick = { vm.launchBenchmark(bm, onOpenSession) }) {
                                Text("▶ Start")
                            }
                        }
                        Text(bm.description, style = MaterialTheme.typography.bodySmall)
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
                    Text("Mesocycle Planner", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)

                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(modifier = Modifier.weight(1f)) {
                            OutlinedButton(onClick = { styleMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                                Text("Style: ${curStyle?.name ?: "Select"}", maxLines = 1)
                            }
                            DropdownMenu(expanded = styleMenuOpen, onDismissRequest = { styleMenuOpen = false }) {
                                loadedDefs.styles.forEach { st ->
                                    DropdownMenuItem(
                                        text = { Text(st.name) },
                                        onClick = {
                                            styleMenuOpen = false
                                            vm.updateRequest { it.copy(styleId = st.id) }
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

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text("Days:", style = MaterialTheme.typography.bodySmall)
                            listOf(2, 3, 4, 5, 6).forEach { d ->
                                FilterChip(
                                    selected = request.daysPerWeek == d,
                                    onClick = { vm.updateRequest { it.copy(daysPerWeek = d) } },
                                    label = { Text("$d") }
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
