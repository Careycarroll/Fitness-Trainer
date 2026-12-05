package com.careycarroll.fitnesstrainer.ui.logger

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import kotlin.math.max

data class TargetGroupOption(val blockId: String?, val label: String)

private val EXERCISE_SEARCH_ALIASES: Map<String, List<String>> = mapOf(
    "ghd" to listOf("glute-ham", "glute ham"),
    "ghr" to listOf("glute-ham", "glute ham"),
    "rdl" to listOf("romanian deadlift"),
    "sldl" to listOf("stiff-leg deadlift", "stiff leg deadlift"),
    "ohp" to listOf("overhead press", "military press", "shoulder press"),
    "cgbp" to listOf("close-grip bench", "close grip bench"),
    "bss" to listOf("bulgarian split squat"),
    "db" to listOf("dumbbell"),
    "bb" to listOf("barbell"),
    "kb" to listOf("kettlebell"),
    "ez" to listOf("ez-bar", "ez bar"),
    "t2b" to listOf("toes-to-bar", "toes to bar"),
    "hspu" to listOf("handstand push-up", "handstand pushup"),
    "tgu" to listOf("turkish get-up", "turkish get up"),
    "bw" to listOf("bodyweight"),
    "ab wheel" to listOf("ab-wheel", "ab wheel", "rollout"),
    "skullcrusher" to listOf("skull crusher", "lying triceps extension"),
    "skull crusher" to listOf("skull crusher", "lying triceps extension"),
    "pec deck" to listOf("pec deck", "machine fly", "chest fly")
)

private fun matchesSingleTerm(ex: ExerciseEntity, term: String): Boolean {
    if (term.isEmpty()) return true
    val name = ex.name.lowercase()
    val eq = ex.equipment.lowercase()
    val prim = ex.primaryMuscles.lowercase()
    val sec = ex.secondaryMuscles.lowercase()
    val pat = (ex.pattern ?: "").lowercase()
    if (name.contains(term) || prim.contains(term) || sec.contains(term) || eq.contains(term) || pat.contains(term)) {
        return true
    }
    val aliases = EXERCISE_SEARCH_ALIASES[term] ?: return false
    return aliases.any { alias -> name.contains(alias) || eq.contains(alias) || ex.id.lowercase().contains(alias) }
}

private val QUERY_TOKEN_REGEX = Regex(""""([^"]+)"|(\S+)""")

internal fun matchesExerciseQuery(ex: ExerciseEntity, rawQuery: String): Boolean {
    val q = rawQuery.trim()
    if (q.isEmpty()) return true

    if (q.startsWith("/") && q.endsWith("/") && q.length > 2) {
        val pattern = q.substring(1, q.length - 1)
        val regex = runCatching { Regex(pattern, RegexOption.IGNORE_CASE) }.getOrNull() ?: return false
        val haystack = "${ex.name} ${ex.primaryMuscles} ${ex.secondaryMuscles} ${ex.equipment} ${ex.pattern ?: ""}"
        return regex.containsMatchIn(haystack)
    }

    val orClauses = q.split(Regex("""\s*\|\s*|\s+OR\s+"""))
    return orClauses.any { clause ->
        val tokens = QUERY_TOKEN_REGEX.findAll(clause)
            .map { m -> (m.groupValues[1].ifEmpty { m.groupValues[2] }).trim() }
            .filter { it.isNotEmpty() && it != "AND" }
            .toList()
        if (tokens.isEmpty()) return@any false
        tokens.all { tok ->
            if ((tok.startsWith("-") || tok.startsWith("!")) && tok.length > 1) {
                !matchesSingleTerm(ex, tok.substring(1).lowercase())
            } else {
                matchesSingleTerm(ex, tok.lowercase())
            }
        }
    }
}

private val BIG_LIFT_IDS = listOf(
    "back-squat", "front-squat",
    "bench-press", "barbell-bench-press", "incline-bench-press", "incline-barbell-bench-press",
    "deadlift", "conventional-deadlift", "romanian-deadlift", "sumo-deadlift", "trap-bar-deadlift",
    "overhead-press", "barbell-overhead-press",
    "barbell-row", "pendlay-row", "bent-over-barbell-row",
    "pull-up", "chin-up", "dip", "chest-dip",
    "hip-thrust", "barbell-hip-thrust",
    "leg-press", "lat-pulldown", "seated-cable-row"
)

private val COMPOUND_PATTERNS = setOf(
    "squat", "hinge", "horizontal_push", "vertical_push", "horizontal_pull", "vertical_pull"
)

private fun exercisePriorityScore(ex: ExerciseEntity): Int {
    val bigIdx = BIG_LIFT_IDS.indexOf(ex.id)
    if (bigIdx >= 0) return 1000 - bigIdx
    val eq = ex.equipment.lowercase()
    if (ex.warmupRequired == 1 || (eq.contains("barbell") && ex.unilateral == 0)) return 200
    if (ex.unilateral == 0 && ex.pattern in COMPOUND_PATTERNS) return 100
    return 0
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ExercisePickerDialog(
    title: String,
    exercises: List<ExerciseEntity>,
    targetOptions: List<TargetGroupOption> = emptyList(),
    dataPointCounts: Map<String, Int>? = null,
    onDismiss: () -> Unit,
    onPick: (ExerciseEntity, String?) -> Unit
) {
    var query by remember { mutableStateOf("") }
    var activeMuscle by remember { mutableStateOf("all") }
    var selectedTargetBlockId by remember { mutableStateOf<String?>(null) }
    var targetMenuOpen by remember { mutableStateOf(false) }

    val chips = listOf("all", "big", "chest", "lats", "quads", "hamstrings", "glutes", "shoulders", "biceps", "triceps", "abs")
    val uniqueExercises = remember(exercises) {
        exercises
            .sortedBy { it.isCustom }
            .distinctBy { it.name.trim().lowercase() }
            .sortedWith(compareByDescending<ExerciseEntity> { exercisePriorityScore(it) }.thenBy { it.name.lowercase() })
    }
    val filtered = remember(uniqueExercises, query, activeMuscle, dataPointCounts) {
        val q = query.trim().lowercase()
        uniqueExercises.filter { ex ->
            val muscleMatch = when (activeMuscle) {
                "all" -> true
                "big" -> exercisePriorityScore(ex) >= 200
                else -> ex.primaryMuscles.lowercase().contains(activeMuscle) ||
                    ex.secondaryMuscles.lowercase().contains(activeMuscle)
            }
            val qMatch = matchesExerciseQuery(ex, q)
            muscleMatch && qMatch
        }.let { list ->
            if (dataPointCounts != null) {
                list.sortedWith(
                    compareByDescending<ExerciseEntity> { dataPointCounts[it.id] ?: 0 }
                        .thenByDescending { exercisePriorityScore(it) }
                        .thenBy { it.name.lowercase() }
                )
            } else if (q.isNotEmpty()) {
                list.sortedWith(
                    compareByDescending<ExerciseEntity> { if (it.name.lowercase().startsWith(q)) 1 else 0 }
                        .thenByDescending { exercisePriorityScore(it) }
                        .thenBy { it.name.lowercase() }
                )
            } else {
                list
            }
        }.take(60)
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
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
                Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                TextButton(onClick = onDismiss) { Text("Done") }
            }

            if (targetOptions.isNotEmpty()) {
                val curLabel = targetOptions.find { it.blockId == selectedTargetBlockId }?.label ?: "New standalone exercise"
                Box {
                    OutlinedButton(onClick = { targetMenuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                        Text("Add as: $curLabel", maxLines = 1)
                    }
                    DropdownMenu(expanded = targetMenuOpen, onDismissRequest = { targetMenuOpen = false }) {
                        targetOptions.forEach { opt ->
                            DropdownMenuItem(
                                text = { Text(opt.label) },
                                onClick = {
                                    selectedTargetBlockId = opt.blockId
                                    targetMenuOpen = false
                                }
                            )
                        }
                    }
                }
            }

            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                placeholder = { Text("Search, -exclude, OR, /regex/…") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )

            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                chips.forEach { c ->
                    FilterChip(
                        selected = activeMuscle == c,
                        onClick = { activeMuscle = c },
                        label = {
                            Text(
                                when (c) {
                                    "all" -> "All"
                                    "big" -> "★ Big Lifts"
                                    else -> c
                                }
                            )
                        }
                    )
                }
            }

            LazyColumn(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f, fill = false),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                items(filtered, key = { it.id }) { ex ->
                    val ptCount = dataPointCounts?.get(ex.id) ?: 0
                    val isEnabled = dataPointCounts == null || ptCount > 0
                    OutlinedButton(
                        onClick = { onPick(ex, selectedTargetBlockId) },
                        enabled = isEnabled,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = Modifier.padding(vertical = 2.dp)
                        ) {
                            val isBig = exercisePriorityScore(ex) >= 500
                            Text(if (isBig) "★ ${ex.name}" else ex.name, fontWeight = FontWeight.SemiBold)
                            val countPrefix = if (dataPointCounts != null) {
                                if (ptCount == 1) "1 pt · " else "$ptCount pts · "
                            } else ""
                            Text(
                                "${countPrefix}${ex.trackingType} · ${ex.pattern ?: "general"}",
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun NoteEditorDialog(
    title: String,
    initialNote: String,
    placeholder: String = "Enter note…",
    onDismiss: () -> Unit,
    onSave: (String) -> Unit
) {
    var text by remember { mutableStateOf(initialNote) }
    Dialog(onDismissRequest = onDismiss) {
        Card(
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("📝 $title", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = onDismiss) { Text("✕") }
                }
                OutlinedTextField(
                    value = text,
                    onValueChange = { text = it },
                    placeholder = { Text(placeholder) },
                    minLines = 3,
                    maxLines = 6,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.End
                ) {
                    TextButton(onClick = { onSave("") }) { Text("Clear") }
                    Spacer(modifier = Modifier.width(6.dp))
                    Button(onClick = { onSave(text) }) { Text("Save") }
                }
            }
        }
    }
}

@Composable
fun PlateLoaderDialog(
    initialWeight: Double,
    unit: String,
    onDismiss: () -> Unit,
    onApplyWeight: ((Double) -> Unit)? = null
) {
    val defaultBar = if (unit == "kg") 20.0 else 45.0
    val plates = remember(unit) {
        if (unit == "kg") listOf(20.0, 15.0, 10.0, 5.0, 2.5, 1.25)
        else listOf(45.0, 35.0, 25.0, 10.0, 5.0, 2.5)
    }
    var weightText by remember { mutableStateOf(WorkoutLogic.formatNum(if (initialWeight > 0) initialWeight else defaultBar)) }
    var barWeight by remember { mutableDoubleStateOf(defaultBar) }
    val targetWeight = weightText.toDoubleOrNull() ?: barWeight
    val result = remember(targetWeight, barWeight, plates) {
        WorkoutLogic.computePlateLoad(targetWeight, barWeight, plates)
    }

    Dialog(onDismissRequest = onDismiss) {
        Card(
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("🏋️ Plate Calculator", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = onDismiss) { Text("✕") }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = weightText,
                        onValueChange = { weightText = it },
                        label = { Text("Total ($unit)") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    OutlinedButton(onClick = { weightText = WorkoutLogic.formatNum(barWeight) }) {
                        Text("↺ Bar (${WorkoutLogic.formatNum(barWeight)})")
                    }
                }

                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    plates.forEach { p ->
                        OutlinedButton(
                            onClick = {
                                val next = max(barWeight, targetWeight + p * 2.0)
                                weightText = WorkoutLogic.formatNum(next)
                            }
                        ) {
                            Text("+${WorkoutLogic.formatNum(p)}")
                        }
                    }
                }

                Surface(
                    color = MaterialTheme.colorScheme.surfaceVariant,
                    shape = RoundedCornerShape(10.dp),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        modifier = Modifier.padding(12.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        if (result.achievable) {
                            Text(
                                text = if (result.perSide.isEmpty()) "Bar only (${WorkoutLogic.formatNum(barWeight)} $unit)" else "Per side: ${result.formatted}",
                                style = MaterialTheme.typography.bodyMedium,
                                fontWeight = FontWeight.Bold
                            )
                            Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                                result.perSide.reversed().forEach { pc ->
                                    repeat(pc.count) {
                                        PlateDisc(pc.plate, unit)
                                    }
                                }
                                Box(
                                    modifier = Modifier
                                        .width(48.dp)
                                        .height(10.dp)
                                        .background(MaterialTheme.colorScheme.outline)
                                )
                                result.perSide.forEach { pc ->
                                    repeat(pc.count) {
                                        PlateDisc(pc.plate, unit)
                                    }
                                }
                            }
                        } else {
                            Text(result.reason, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
                        }
                    }
                }

                if (onApplyWeight != null) {
                    Button(
                        onClick = { onApplyWeight(targetWeight) },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text("✓ Use ${WorkoutLogic.formatNum(targetWeight)} $unit on Set")
                    }
                }
            }
        }
    }
}

@Composable
private fun PlateDisc(plate: Double, unit: String) {
    val color = when {
        unit == "lb" && plate >= 45.0 -> Color(0xFF2563EB)
        unit == "lb" && plate >= 35.0 -> Color(0xFFD97706)
        unit == "lb" && plate >= 25.0 -> Color(0xFF16A34A)
        unit == "kg" && plate >= 20.0 -> Color(0xFF2563EB)
        unit == "kg" && plate >= 15.0 -> Color(0xFFD97706)
        else -> Color(0xFF64748B)
    }
    val h = when {
        plate >= 35.0 || (unit == "kg" && plate >= 15.0) -> 42.dp
        plate >= 25.0 || (unit == "kg" && plate >= 10.0) -> 34.dp
        else -> 24.dp
    }
    Box(
        modifier = Modifier
            .width(14.dp)
            .height(h)
            .clip(RoundedCornerShape(3.dp))
            .background(color),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = WorkoutLogic.formatNum(plate),
            color = Color.White,
            style = MaterialTheme.typography.labelSmall
        )
    }
}
