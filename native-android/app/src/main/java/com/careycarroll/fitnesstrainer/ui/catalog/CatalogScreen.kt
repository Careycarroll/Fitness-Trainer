package com.careycarroll.fitnesstrainer.ui.catalog

import androidx.activity.compose.BackHandler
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Search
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
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.ui.home.LogHomeViewModel
import com.careycarroll.fitnesstrainer.ui.secondary.SecondaryViewModel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

private val catalogJson = Json { ignoreUnknownKeys = true }

private fun decodeStringList(raw: String): List<String> =
    runCatching { catalogJson.parseToJsonElement(raw).jsonArray.map { it.jsonPrimitive.content } }
        .getOrDefault(emptyList())

private fun formatToken(tok: String): String =
    tok.replace('_', ' ').replace('-', ' ')
        .split(' ')
        .joinToString(" ") { w -> w.replaceFirstChar { it.uppercase() } }

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
fun CatalogScreen(
    homeVm: LogHomeViewModel,
    secondaryVm: SecondaryViewModel,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val exercises by homeVm.exercises.collectAsStateWithLifecycle()
    val profiles by secondaryVm.equipmentProfiles.collectAsStateWithLifecycle()

    val activeProfile = profiles.firstOrNull { it.isActive == 1 } ?: profiles.firstOrNull()
    val ownedEquipment = remember(activeProfile?.tokensJson) {
        decodeStringList(activeProfile?.tokensJson ?: "[]").toSet()
    }

    var query by remember { mutableStateOf("") }
    var selectedMuscle by remember { mutableStateOf("") }
    var selectedPattern by remember { mutableStateOf("") }
    var selectedEquipment by remember { mutableStateOf("") }
    var selectedTracking by remember { mutableStateOf("") }
    var onlyMyGym by remember { mutableStateOf(false) }
    var activeFacet by remember { mutableStateOf<String?>(null) }

    var detailExercise by remember { mutableStateOf<ExerciseEntity?>(null) }
    var detailSteps by remember { mutableStateOf<List<String>>(emptyList()) }
    var instructionsMap by remember { mutableStateOf<Map<String, List<String>>?>(null) }

    val uniqueExercises = remember(exercises) {
        exercises
            .sortedBy { it.isCustom }
            .distinctBy { it.name.trim().lowercase() }
            .sortedBy { it.name.lowercase() }
    }

    val parsedMeta = remember(uniqueExercises) {
        uniqueExercises.associate { ex ->
            ex.id to Triple(
                decodeStringList(ex.primaryMuscles),
                decodeStringList(ex.secondaryMuscles),
                decodeStringList(ex.equipment)
            )
        }
    }

    val facets = remember(uniqueExercises, parsedMeta) {
        val muscles = sortedSetOf<String>()
        val patterns = sortedSetOf<String>()
        val equipment = sortedSetOf<String>()
        val trackingTypes = sortedSetOf<String>()
        for (ex in uniqueExercises) {
            ex.pattern?.takeIf { it.isNotBlank() }?.let { patterns.add(it) }
            ex.trackingType.takeIf { it.isNotBlank() }?.let { trackingTypes.add(it) }
            val (prim, sec, eq) = parsedMeta[ex.id] ?: continue
            muscles.addAll(prim)
            muscles.addAll(sec)
            equipment.addAll(eq)
        }
        listOf(muscles.toList(), patterns.toList(), equipment.toList(), trackingTypes.toList())
    }

    val filtered = remember(
        uniqueExercises, parsedMeta, query, selectedMuscle, selectedPattern,
        selectedEquipment, selectedTracking, onlyMyGym, ownedEquipment
    ) {
        val q = query.trim().lowercase()
        uniqueExercises.filter { ex ->
            val (prim, sec, eq) = parsedMeta[ex.id] ?: Triple(emptyList(), emptyList(), emptyList())
            val patternOk = selectedPattern.isEmpty() || ex.pattern == selectedPattern
            val trackingOk = selectedTracking.isEmpty() || ex.trackingType == selectedTracking
            val muscleOk = selectedMuscle.isEmpty() || selectedMuscle in prim || selectedMuscle in sec
            val eqOk = selectedEquipment.isEmpty() || selectedEquipment in eq
            val gymOk = !onlyMyGym || eq.all { it == "bodyweight" || it in ownedEquipment }
            val qOk = q.isEmpty() ||
                ex.name.lowercase().contains(q) ||
                (ex.pattern ?: "").lowercase().contains(q) ||
                prim.any { it.lowercase().contains(q) } ||
                eq.any { it.lowercase().contains(q) }
            patternOk && trackingOk && muscleOk && eqOk && gymOk && qOk
        }
    }

    val hasAnyFilter = query.isNotBlank() || selectedMuscle.isNotEmpty() || selectedPattern.isNotEmpty() ||
        selectedEquipment.isNotEmpty() || selectedTracking.isNotEmpty() || onlyMyGym

    LaunchedEffect(detailExercise?.id) {
        val exId = detailExercise?.id ?: return@LaunchedEffect
        val map = instructionsMap ?: withContext(Dispatchers.IO) {
            runCatching {
                val raw = context.assets.open("data/instructions.json").bufferedReader().use { it.readText() }
                val rootObj = catalogJson.parseToJsonElement(raw).jsonObject
                val entriesObj = rootObj["instructions"]?.jsonObject ?: rootObj
                entriesObj.mapValues { (_, v) ->
                    v.jsonObject["steps"]?.jsonArray?.map { it.jsonPrimitive.content } ?: emptyList()
                }
            }.getOrDefault(emptyMap())
        }.also { instructionsMap = it }
        detailSteps = map[exId] ?: emptyList()
    }

    if (detailExercise != null) {
        val ex = detailExercise!!
        val (prim, sec, eq) = parsedMeta[ex.id] ?: Triple(emptyList(), emptyList(), emptyList())
        BackHandler { detailExercise = null }
        Column(
            modifier = modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                IconButton(onClick = { detailExercise = null }) {
                    Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back to Catalog")
                }
                Text(
                    text = ex.name,
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f)
                )
            }

            ExerciseAnimationCard(
                exerciseId = ex.id,
                pattern = ex.pattern,
                primaryMuscles = prim
            )

            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        "${ex.pattern?.let(::formatToken) ?: "General"} · ${formatToken(ex.trackingType)} · Rest ${ex.defaultRestSec}s",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    if (prim.isNotEmpty() || sec.isNotEmpty()) {
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            prim.forEach { m ->
                                Surface(
                                    color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
                                    shape = RoundedCornerShape(6.dp)
                                ) {
                                    Text(
                                        formatToken(m),
                                        style = MaterialTheme.typography.labelSmall,
                                        color = MaterialTheme.colorScheme.primary,
                                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp)
                                    )
                                }
                            }
                            sec.forEach { m ->
                                Surface(
                                    color = MaterialTheme.colorScheme.surfaceVariant,
                                    shape = RoundedCornerShape(6.dp)
                                ) {
                                    Text(
                                        formatToken(m),
                                        style = MaterialTheme.typography.labelSmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp)
                                    )
                                }
                            }
                        }
                    }
                    Text(
                        "Equipment: ${if (eq.isNotEmpty()) eq.joinToString(", ", transform = ::formatToken) else "Bodyweight"}",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }

            Text("Instructions", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
            LazyColumn(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (detailSteps.isEmpty()) {
                    item { Text("No form instructions recorded.", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant) }
                } else {
                    items(detailSteps.indices.toList()) { idx ->
                        Card(
                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(
                                text = "${idx + 1}. ${detailSteps[idx]}",
                                style = MaterialTheme.typography.bodyMedium,
                                modifier = Modifier.padding(12.dp)
                            )
                        }
                    }
                }
                item { Spacer(modifier = Modifier.height(16.dp)) }
            }
        }
        return
    }

    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        OutlinedTextField(
            value = query,
            onValueChange = { query = it },
            placeholder = { Text("Search exercises, muscles, equipment…") },
            leadingIcon = { Icon(Icons.Default.Search, contentDescription = "Search") },
            trailingIcon = {
                if (query.isNotEmpty()) {
                    IconButton(onClick = { query = "" }) {
                        Icon(Icons.Default.Close, contentDescription = "Clear search")
                    }
                }
            },
            shape = RoundedCornerShape(24.dp),
            singleLine = true,
            modifier = Modifier.fillMaxWidth()
        )

        Row(
            modifier = Modifier.horizontalScroll(rememberScrollState()),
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
                onClick = { activeFacet = "Muscle" },
                label = { Text(if (selectedMuscle.isEmpty()) "Muscle ▾" else "Muscle: ${formatToken(selectedMuscle)}") }
            )
            FilterChip(
                selected = selectedPattern.isNotEmpty(),
                onClick = { activeFacet = "Pattern" },
                label = { Text(if (selectedPattern.isEmpty()) "Pattern ▾" else "Pattern: ${formatToken(selectedPattern)}") }
            )
            FilterChip(
                selected = selectedEquipment.isNotEmpty(),
                onClick = { activeFacet = "Equipment" },
                label = { Text(if (selectedEquipment.isEmpty()) "Equipment ▾" else "Equip: ${formatToken(selectedEquipment)}") }
            )
            FilterChip(
                selected = selectedTracking.isNotEmpty(),
                onClick = { activeFacet = "Type" },
                label = { Text(if (selectedTracking.isEmpty()) "Type ▾" else "Type: ${formatToken(selectedTracking)}") }
            )
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "Showing ${filtered.size} of ${uniqueExercises.size} exercises",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            if (hasAnyFilter) {
                TextButton(onClick = {
                    query = ""
                    selectedMuscle = ""
                    selectedPattern = ""
                    selectedEquipment = ""
                    selectedTracking = ""
                    onlyMyGym = false
                }) { Text("Reset") }
            }
        }

        LazyColumn(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            items(filtered, key = { it.id }) { ex ->
                val (prim, _, eq) = parsedMeta[ex.id] ?: Triple(emptyList(), emptyList(), emptyList())
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { detailExercise = ex }
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(ex.name, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        Text(
                            text = listOfNotNull(
                                ex.pattern?.let(::formatToken),
                                formatToken(ex.trackingType),
                                "Rest ${ex.defaultRestSec}s"
                            ).joinToString(" · "),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        if (prim.isNotEmpty() || eq.isNotEmpty()) {
                            FlowRow(
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                prim.take(3).forEach { m ->
                                    Surface(
                                        color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
                                        shape = RoundedCornerShape(6.dp)
                                    ) {
                                        Text(
                                            formatToken(m),
                                            style = MaterialTheme.typography.labelSmall,
                                            color = MaterialTheme.colorScheme.primary,
                                            modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                }
                                eq.take(3).forEach { e ->
                                    Surface(
                                        color = MaterialTheme.colorScheme.surfaceVariant,
                                        shape = RoundedCornerShape(6.dp)
                                    ) {
                                        Text(
                                            formatToken(e),
                                            style = MaterialTheme.typography.labelSmall,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                                            modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
            item { Spacer(modifier = Modifier.height(16.dp)) }
        }
    }

    if (activeFacet != null) {
        val (options, curVal, onPick) = when (activeFacet) {
            "Muscle" -> Triple(facets[0], selectedMuscle) { v: String -> selectedMuscle = v }
            "Pattern" -> Triple(facets[1], selectedPattern) { v: String -> selectedPattern = v }
            "Equipment" -> Triple(facets[2], selectedEquipment) { v: String -> selectedEquipment = v }
            else -> Triple(facets[3], selectedTracking) { v: String -> selectedTracking = v }
        }
        ModalBottomSheet(
            onDismissRequest = { activeFacet = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Filter by $activeFacet", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { activeFacet = null }) { Text("Done") }
                }
                HorizontalDivider()
                LazyColumn(
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(1f, fill = false),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    item {
                        OutlinedButton(
                            onClick = {
                                onPick("")
                                activeFacet = null
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(if (curVal.isEmpty()) "All $activeFacet ✓" else "All $activeFacet")
                        }
                    }
                    items(options) { opt ->
                        OutlinedButton(
                            onClick = {
                                onPick(opt)
                                activeFacet = null
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text(
                                text = if (curVal == opt) "${formatToken(opt)} ✓" else formatToken(opt),
                                fontWeight = if (curVal == opt) FontWeight.Bold else FontWeight.Medium
                            )
                        }
                    }
                }
            }
        }
    }
}
