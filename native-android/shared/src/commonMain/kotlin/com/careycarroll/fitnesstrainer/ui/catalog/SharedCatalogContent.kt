package com.careycarroll.fitnesstrainer.ui.catalog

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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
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
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.ui.secondary.SharedSecondaryController

private fun formatCatalogToken(tok: String): String =
    tok.replace('_', ' ').replaceFirstChar { it.uppercase() }

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun SharedCatalogContent(
    controller: SharedSecondaryController,
    baseExercises: List<EngineExerciseDef>,
    instructionsById: Map<String, List<String>> = emptyMap(),
    modifier: Modifier = Modifier
) {
    val customExercises by controller.customExercises.collectAsState()
    val profiles by controller.equipmentProfiles.collectAsState()
    val completedSets by controller.completedSets.collectAsState()
    val unit by controller.unit.collectAsState()
    val activeProfile = profiles.firstOrNull { it.isActive } ?: profiles.firstOrNull()
    val ownedEquipment = remember(activeProfile?.available) {
        activeProfile?.available?.toSet().orEmpty()
    }

    val allExercises = remember(baseExercises, customExercises) {
        (customExercises + baseExercises)
            .distinctBy { it.id }
            .sortedBy { it.name.lowercase() }
    }

    var query by remember { mutableStateOf("") }
    var selectedMuscle by remember { mutableStateOf("") }
    var selectedEquipment by remember { mutableStateOf("") }
    var selectedPattern by remember { mutableStateOf("") }
    var onlyMyGym by remember { mutableStateOf(false) }
    var activeFacet by remember { mutableStateOf<String?>(null) }

    var detailExercise by remember { mutableStateOf<EngineExerciseDef?>(null) }
    var showCreateCustom by remember { mutableStateOf(false) }

    val musclesList = remember(allExercises) {
        allExercises.flatMap { it.primaryMuscles + it.secondaryMuscles }.distinct().sorted()
    }
    val equipmentList = remember(allExercises) {
        allExercises.flatMap { it.equipment }.distinct().sorted()
    }
    val patternsList = remember(allExercises) {
        allExercises.map { it.pattern }.filter { it.isNotBlank() }.distinct().sorted()
    }

    val filtered = remember(allExercises, query, selectedMuscle, selectedEquipment, selectedPattern, onlyMyGym, ownedEquipment) {
        val q = query.trim().lowercase()
        allExercises.filter { ex ->
            val qOk = q.isEmpty() ||
                ex.name.lowercase().contains(q) ||
                ex.primaryMuscles.any { it.lowercase().contains(q) } ||
                ex.equipment.any { it.lowercase().contains(q) }
            val mOk = selectedMuscle.isEmpty() || selectedMuscle in ex.primaryMuscles || selectedMuscle in ex.secondaryMuscles
            val eOk = selectedEquipment.isEmpty() || selectedEquipment in ex.equipment
            val pOk = selectedPattern.isEmpty() || ex.pattern == selectedPattern
            val gOk = !onlyMyGym || ex.equipment.isEmpty() || ex.equipment.all { it == "bodyweight" || it in ownedEquipment }
            qOk && mOk && eOk && pOk && gOk
        }
    }

    val hasAnyFilter = query.isNotBlank() || selectedMuscle.isNotEmpty() || selectedEquipment.isNotEmpty() || selectedPattern.isNotEmpty() || onlyMyGym

    Column(
        modifier = modifier.fillMaxSize().padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                placeholder = { Text("Search ${allExercises.size} exercises…") },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            Button(onClick = { showCreateCustom = true }) {
                Icon(Icons.Default.Add, contentDescription = "Custom")
                Text(" Custom")
            }
        }

        Row(
            modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            FilterChip(
                selected = onlyMyGym,
                onClick = { onlyMyGym = !onlyMyGym },
                label = { Text("My Gym") }
            )
            FilterChip(
                selected = selectedMuscle.isNotEmpty(),
                onClick = { activeFacet = "muscle" },
                label = { Text(if (selectedMuscle.isEmpty()) "Muscle" else formatCatalogToken(selectedMuscle)) }
            )
            FilterChip(
                selected = selectedEquipment.isNotEmpty(),
                onClick = { activeFacet = "equipment" },
                label = { Text(if (selectedEquipment.isEmpty()) "Equipment" else formatCatalogToken(selectedEquipment)) }
            )
            FilterChip(
                selected = selectedPattern.isNotEmpty(),
                onClick = { activeFacet = "pattern" },
                label = { Text(if (selectedPattern.isEmpty()) "Pattern" else formatCatalogToken(selectedPattern)) }
            )
            if (hasAnyFilter) {
                TextButton(onClick = {
                    query = ""
                    selectedMuscle = ""
                    selectedEquipment = ""
                    selectedPattern = ""
                    onlyMyGym = false
                }) { Text("Clear") }
            }
        }

        Text("${filtered.size} matching exercises", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)

        LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.weight(1f)) {
            items(filtered.take(120), key = { it.id }) { ex ->
                val isCustom = ex.id.startsWith("custom:")
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                    modifier = Modifier.fillMaxWidth().clickable { detailExercise = ex }
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(12.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text(ex.name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                if (isCustom) {
                                    Surface(color = MaterialTheme.colorScheme.primary.copy(alpha = 0.16f), shape = RoundedCornerShape(4.dp)) {
                                        Text("Custom", color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.labelSmall, modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp))
                                    }
                                }
                            }
                            Text(
                                "${ex.primaryMuscles.joinToString(", ") { formatCatalogToken(it) }} · ${ex.equipment.joinToString(", ") { formatCatalogToken(it) }.ifEmpty { "Bodyweight" }}",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        if (isCustom) {
                            IconButton(onClick = { controller.deleteCustomExercise(ex.id) }) {
                                Icon(Icons.Default.Delete, contentDescription = "Delete custom exercise")
                            }
                        }
                    }
                }
            }
        }
    }

    activeFacet?.let { facet ->
        val options = when (facet) {
            "muscle" -> musclesList
            "equipment" -> equipmentList
            else -> patternsList
        }
        val current = when (facet) {
            "muscle" -> selectedMuscle
            "equipment" -> selectedEquipment
            else -> selectedPattern
        }
        ModalBottomSheet(onDismissRequest = { activeFacet = null }) {
            Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp)) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Filter by ${facet.replaceFirstChar { it.uppercase() }}", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = {
                        when (facet) {
                            "muscle" -> selectedMuscle = ""
                            "equipment" -> selectedEquipment = ""
                            else -> selectedPattern = ""
                        }
                        activeFacet = null
                    }) { Text("All") }
                }
                HorizontalDivider()
                LazyColumn(modifier = Modifier.heightIn(max = 360.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    items(options) { opt ->
                        OutlinedButton(
                            onClick = {
                                when (facet) {
                                    "muscle" -> selectedMuscle = opt
                                    "equipment" -> selectedEquipment = opt
                                    else -> selectedPattern = opt
                                }
                                activeFacet = null
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(
                                formatCatalogToken(opt),
                                fontWeight = if (opt == current) FontWeight.Bold else FontWeight.Normal
                            )
                        }
                    }
                }
            }
        }
    }

    detailExercise?.let { ex ->
        val steps = instructionsById[ex.id].orEmpty()
        val uriHandler = LocalUriHandler.current
        val substitutes = remember(allExercises, ex.id) {
            allExercises.filter { cand ->
                cand.id != ex.id &&
                    cand.pattern == ex.pattern &&
                    (ex.primaryMuscles.isEmpty() || cand.primaryMuscles.any { it in ex.primaryMuscles })
            }.take(8)
        }
        val exHistory = remember(completedSets, ex.id) {
            completedSets.filter { it.exerciseId == ex.id }
        }
        val best1RmKg = remember(exHistory) {
            exHistory.maxOfOrNull { WorkoutLogic.estimate1RmKg(it.weightKg ?: 0.0, it.reps ?: 0) } ?: 0.0
        }
        ModalBottomSheet(onDismissRequest = { detailExercise = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text(ex.name, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                    TextButton(onClick = { detailExercise = null }) { Text("Done") }
                }
                HorizontalDivider()
                Text("Primary Muscles: ${ex.primaryMuscles.joinToString(", ") { formatCatalogToken(it) }.ifEmpty { "None" }}", style = MaterialTheme.typography.bodySmall)
                if (ex.secondaryMuscles.isNotEmpty()) {
                    Text("Secondary Muscles: ${ex.secondaryMuscles.joinToString(", ") { formatCatalogToken(it) }}", style = MaterialTheme.typography.bodySmall)
                }
                Text("Equipment: ${ex.equipment.joinToString(", ") { formatCatalogToken(it) }.ifEmpty { "Bodyweight" }}", style = MaterialTheme.typography.bodySmall)
                Text("Pattern: ${formatCatalogToken(ex.pattern)} · Tracking: ${formatCatalogToken(ex.trackingType)}", style = MaterialTheme.typography.bodySmall)
                OutlinedButton(
                    onClick = { uriHandler.openUri(WorkoutLogic.youtubeFormSearchUrl(ex.name)) },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Watch Form on YouTube") }
                if (substitutes.isNotEmpty()) {
                    HorizontalDivider()
                    Text("Substitutes (tap to inspect)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        substitutes.forEach { sub ->
                            FilterChip(
                                selected = false,
                                onClick = { detailExercise = sub },
                                label = { Text(sub.name) }
                            )
                        }
                    }
                }
                HorizontalDivider()
                Text("History & PRs", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                if (exHistory.isEmpty()) {
                    Text("No completed sets logged for this exercise yet.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    if (best1RmKg > 0.0) {
                        Text(
                            "Best Est 1RM: ${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(best1RmKg, unit))} $unit",
                            style = MaterialTheme.typography.bodySmall,
                            fontWeight = FontWeight.SemiBold,
                            color = MaterialTheme.colorScheme.primary
                        )
                    }
                    exHistory.groupBy { it.date }.entries.take(5).forEach { (d, daySets) ->
                        val top = daySets.maxByOrNull { it.weightKg ?: 0.0 } ?: daySets.first()
                        val w = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(top.weightKg, unit)).ifEmpty { "0" }
                        val prTag = if (daySets.any { it.isPr == 1 }) " · PR!" else ""
                        Text("$d: ${daySets.size} sets · top $w $unit × ${top.reps ?: 0}$prTag", style = MaterialTheme.typography.bodySmall)
                    }
                }
                if (steps.isNotEmpty()) {
                    HorizontalDivider()
                    Text("Instructions", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    steps.forEachIndexed { idx, s ->
                        Text("${idx + 1}. $s", style = MaterialTheme.typography.bodySmall)
                    }
                }
                Spacer(Modifier.height(8.dp))
            }
        }
    }

    if (showCreateCustom) {
        var name by remember { mutableStateOf("") }
        var selMuscles by remember { mutableStateOf(setOf("chest")) }
        var selEquip by remember { mutableStateOf(setOf("barbell")) }
        var selPattern by remember { mutableStateOf("push") }
        var selTracking by remember { mutableStateOf("weight_reps") }
        ModalBottomSheet(onDismissRequest = { showCreateCustom = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("Create Custom Exercise", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Exercise Name") },
                    placeholder = { Text("e.g. Cable Crossover Under") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Text("Primary Muscles", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("chest", "back", "shoulders", "quads", "hamstrings", "glutes", "biceps", "triceps", "core", "calves", "forearms", "full_body").forEach { m ->
                        FilterChip(
                            selected = m in selMuscles,
                            onClick = { selMuscles = if (m in selMuscles && selMuscles.size > 1) selMuscles - m else selMuscles + m },
                            label = { Text(formatCatalogToken(m)) }
                        )
                    }
                }
                Text("Equipment", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("barbell", "dumbbell", "cable", "machine", "kettlebell", "bodyweight", "bands").forEach { eq ->
                        FilterChip(
                            selected = eq in selEquip,
                            onClick = { selEquip = if (eq in selEquip && selEquip.size > 1) selEquip - eq else selEquip + eq },
                            label = { Text(formatCatalogToken(eq)) }
                        )
                    }
                }
                Text("Movement Pattern", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("push", "pull", "squat", "hinge", "isolation", "core", "conditioning").forEach { p ->
                        FilterChip(selected = selPattern == p, onClick = { selPattern = p }, label = { Text(formatCatalogToken(p)) })
                    }
                }
                Text("Tracking Type", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("weight_reps", "time", "reps_only", "distance").forEach { t ->
                        FilterChip(selected = selTracking == t, onClick = { selTracking = t }, label = { Text(formatCatalogToken(t)) })
                    }
                }
                Button(
                    onClick = {
                        if (name.isNotBlank()) {
                            controller.addCustomExercise(name, selMuscles.toList(), selEquip.toList(), selPattern, selTracking)
                            showCreateCustom = false
                        }
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Save Custom Exercise") }
            }
        }
    }
}
