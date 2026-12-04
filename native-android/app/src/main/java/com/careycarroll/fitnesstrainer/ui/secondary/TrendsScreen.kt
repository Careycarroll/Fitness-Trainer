package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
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
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.data.db.BodyMetricEntity
import com.careycarroll.fitnesstrainer.data.db.CompletedSetSummary
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.logger.ExercisePickerDialog
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonPrimitive
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.TemporalAdjusters
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

private val trendsJson = Json { ignoreUnknownKeys = true }

private fun formatMuscleLabel(tok: String): String =
    tok.replace('_', ' ').split(' ').joinToString(" ") { w -> w.replaceFirstChar { it.uppercase() } }

private fun decodeMuscles(raw: String): List<String> =
    runCatching { trendsJson.parseToJsonElement(raw).jsonArray.map { it.jsonPrimitive.content } }
        .getOrDefault(emptyList())

private fun cutoffDateFor(tf: TrendTimeframe, today: LocalDate = LocalDate.now()): String? =
    tf.days?.let { today.minusDays(it).toString() }

private fun weekStartOf(dateStr: String): String =
    runCatching {
        LocalDate.parse(dateStr).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).toString()
    }.getOrDefault(dateStr)

internal fun exerciseSeries(
    sets: List<CompletedSetSummary>,
    exerciseId: String,
    metric: String,
    unit: String,
    cutoff: String?
): List<Pair<String, Double>> {
    val byDate = linkedMapOf<String, MutableList<CompletedSetSummary>>()
    for (st in sets) {
        if (st.exerciseId != exerciseId) continue
        if (cutoff != null && st.date < cutoff) continue
        byDate.getOrPut(st.date) { mutableListOf() }.add(st)
    }
    return byDate.entries.sortedBy { it.key }.mapNotNull { (date, daySets) ->
        val value = when (metric) {
            "best_weight" -> daySets.mapNotNull { it.weightKg }.maxOrNull()?.let { WorkoutLogic.kgToDisplay(it, unit) }
            "volume" -> daySets.sumOf { s ->
                val w = s.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: 0.0
                w * (s.reps ?: 0)
            }
            "reps" -> daySets.sumOf { it.reps ?: 0 }.toDouble()
            else -> daySets.mapNotNull { s ->
                val w = s.weightKg ?: return@mapNotNull null
                val r = s.reps ?: return@mapNotNull null
                if (w <= 0.0 || r <= 0) null else WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(w, r), unit)
            }.maxOrNull()
        }
        value?.let { date to it }
    }
}

internal fun muscleWeeklySeries(
    sets: List<CompletedSetSummary>,
    exMap: Map<String, ExerciseEntity>,
    muscle: String,
    cutoff: String?
): List<Pair<String, Double>> {
    val byWeek = linkedMapOf<String, Double>()
    for (st in sets) {
        if (cutoff != null && st.date < cutoff) continue
        val ex = exMap[st.exerciseId] ?: continue
        val prim = decodeMuscles(ex.primaryMuscles)
        val sec = decodeMuscles(ex.secondaryMuscles)
        val credit = (if (muscle in prim) 1.0 else 0.0) + (if (muscle in sec) 0.5 else 0.0)
        if (credit > 0.0) {
            val wk = weekStartOf(st.date)
            byWeek[wk] = (byWeek[wk] ?: 0.0) + credit
        }
    }
    return byWeek.entries.sortedBy { it.key }.map { it.key to it.value }
}

internal fun trainingWeeklySeries(
    sets: List<CompletedSetSummary>,
    metric: String,
    unit: String,
    cutoff: String?
): List<Pair<String, Double>> {
    val byWeek = linkedMapOf<String, MutableList<CompletedSetSummary>>()
    for (st in sets) {
        if (cutoff != null && st.date < cutoff) continue
        byWeek.getOrPut(weekStartOf(st.date)) { mutableListOf() }.add(st)
    }
    return byWeek.entries.sortedBy { it.key }.map { (wk, wkSets) ->
        val value = when (metric) {
            "sets" -> wkSets.size.toDouble()
            "volume" -> wkSets.sumOf { s ->
                val w = s.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: 0.0
                w * (s.reps ?: 0)
            }
            else -> wkSets.map { it.date }.distinct().size.toDouble()
        }
        wk to value
    }
}

private fun weeklyStreakCount(sets: List<CompletedSetSummary>, today: LocalDate = LocalDate.now()): Int {
    val activeWeeks = sets.map { weekStartOf(it.date) }.toSet()
    var wk = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
    if (wk.toString() !in activeWeeks) {
        wk = wk.minusWeeks(1)
    }
    var streak = 0
    while (wk.toString() in activeWeeks) {
        streak += 1
        wk = wk.minusWeeks(1)
    }
    return streak
}

internal fun measurementSeries(
    metrics: List<BodyMetricEntity>,
    metric: String,
    unit: String,
    cutoff: String?
): List<Pair<String, Double>> {
    return metrics
        .filter { cutoff == null || it.date >= cutoff }
        .sortedBy { it.date }
        .mapNotNull { bm ->
            val v = if (metric == "body_fat") bm.bodyFatPct else bm.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) }
            v?.let { bm.date to it }
        }
}

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
fun TrendsScreen(
    vm: SecondaryViewModel,
    modifier: Modifier = Modifier
) {
    val trendCards by vm.trendCards.collectAsStateWithLifecycle()
    val customTrendPresets by vm.customTrendPresets.collectAsStateWithLifecycle()
    val timeframe by vm.trendTimeframe.collectAsStateWithLifecycle()
    val completedSets by vm.allCompletedSets.collectAsStateWithLifecycle()
    val weeklyVol by vm.weeklyVolume.collectAsStateWithLifecycle()
    val bodyMetrics by vm.bodyMetrics.collectAsStateWithLifecycle()
    val exercises by vm.exercisesList.collectAsStateWithLifecycle()
    val landmarks by vm.landmarks.collectAsStateWithLifecycle()
    val unit by vm.unit.collectAsStateWithLifecycle()
    val addByChart by vm.trendAddByChart.collectAsStateWithLifecycle()

    var showAddDialog by remember { mutableStateOf(false) }
    var showPresetsSheet by remember { mutableStateOf(false) }
    var editingCard by remember { mutableStateOf<TrendCardConfig?>(null) }
    var inspectingCard by remember { mutableStateOf<TrendCardConfig?>(null) }
    var pickingExerciseForCard by remember { mutableStateOf<TrendCardConfig?>(null) }

    val exMap = remember(exercises) { exercises.associateBy { it.id } }
    val cutoff = remember(timeframe) { cutoffDateFor(timeframe) }

    Box(modifier = modifier.fillMaxSize()) {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item(key = "trends_controls") {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    FilterChip(
                        selected = false,
                        onClick = { showPresetsSheet = true },
                        label = { Text("Presets ▾") }
                    )
                    TrendTimeframe.entries.forEach { tf ->
                        FilterChip(
                            selected = timeframe == tf,
                            onClick = { vm.setTrendTimeframe(tf) },
                            label = { Text(tf.label) }
                        )
                    }
                }
            }

        if (trendCards.isEmpty()) {
            item(key = "empty_trends") {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text("No trend cards pinned yet.", style = MaterialTheme.typography.bodyMedium)
                        Button(onClick = { showAddDialog = true }) { Text("+ Add Chart") }
                    }
                }
            }
        } else {
            items(trendCards, key = { it.id }) { card ->
                when (card.type) {
                    TrendCardType.EXERCISE -> ExerciseTrendCard(
                        card = card,
                        exName = exMap[card.exerciseId]?.name ?: card.exerciseId,
                        exMap = exMap,
                        sets = completedSets,
                        unit = unit,
                        cutoff = cutoff,
                        onInspect = { inspectingCard = card },
                        onEdit = { editingCard = card }
                    )

                    TrendCardType.MUSCLE -> MuscleTrendCard(
                        card = card,
                        weeklyVol = weeklyVol,
                        sets = completedSets,
                        exMap = exMap,
                        landmarks = landmarks,
                        cutoff = cutoff,
                        onInspect = { inspectingCard = card },
                        onEdit = { editingCard = card }
                    )

                    TrendCardType.TRAINING -> TrainingTrendCard(
                        card = card,
                        sets = completedSets,
                        unit = unit,
                        cutoff = cutoff,
                        onInspect = { inspectingCard = card },
                        onEdit = { editingCard = card }
                    )

                    TrendCardType.MEASUREMENT -> MeasurementTrendCard(
                        card = card,
                        bodyMetrics = bodyMetrics,
                        unit = unit,
                        cutoff = cutoff,
                        onLog = { wt, bf -> vm.logBodyMetric(wt, bf) },
                        onInspect = { inspectingCard = card },
                        onEdit = { editingCard = card }
                    )
                }
            }
        }

        item { Spacer(modifier = Modifier.height(76.dp)) }
        }

        FloatingActionButton(
            onClick = { showAddDialog = true },
            containerColor = MaterialTheme.colorScheme.primary,
            contentColor = MaterialTheme.colorScheme.onPrimary,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(16.dp)
        ) {
            Icon(Icons.Default.Add, contentDescription = "Add Chart")
        }
    }

    if (showPresetsSheet) {
        var newPresetName by remember { mutableStateOf("") }
        ModalBottomSheet(
            onDismissRequest = { showPresetsSheet = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Trend Presets", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { showPresetsSheet = false }) { Text("Done") }
                }
                HorizontalDivider()
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    OutlinedTextField(
                        value = newPresetName,
                        onValueChange = { newPresetName = it },
                        placeholder = { Text("Save current charts as…") },
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    Button(
                        onClick = {
                            if (newPresetName.isNotBlank()) {
                                vm.saveCurrentAsTrendPreset(newPresetName)
                                newPresetName = ""
                            }
                        }
                    ) { Text("Save") }
                }
                if (customTrendPresets.isNotEmpty()) {
                    Text("My Presets", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                    customTrendPresets.forEach { preset ->
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            OutlinedButton(
                                onClick = {
                                    vm.applyCustomTrendPreset(preset)
                                    showPresetsSheet = false
                                },
                                modifier = Modifier.weight(1f)
                            ) {
                                Text("${preset.name} (${preset.cards.size} charts)", fontWeight = FontWeight.SemiBold)
                            }
                            IconButton(onClick = { vm.deleteCustomTrendPreset(preset.id) }) {
                                Icon(Icons.Default.Delete, contentDescription = "Delete preset")
                            }
                        }
                    }
                    HorizontalDivider()
                }
                TrendPreset.entries.forEach { preset ->
                    OutlinedButton(
                        onClick = {
                            vm.applyTrendPreset(preset)
                            showPresetsSheet = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = Modifier.padding(vertical = 2.dp)
                        ) {
                            Text(preset.label, fontWeight = FontWeight.SemiBold)
                            Text(
                                preset.subtitle,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }
            }
        }
    }

    if (showAddDialog) {
        var selectedAddChartStyle by remember { mutableStateOf("line") }
        ModalBottomSheet(onDismissRequest = { showAddDialog = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Add Chart", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                        FilterChip(
                            selected = !addByChart,
                            onClick = { vm.setTrendAddByChart(false) },
                            label = { Text("By Data") }
                        )
                        FilterChip(
                            selected = addByChart,
                            onClick = { vm.setTrendAddByChart(true) },
                            label = { Text("By Chart") }
                        )
                        TextButton(onClick = { showAddDialog = false }) { Text("Done") }
                    }
                }
                HorizontalDivider()
                if (!addByChart) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        AddChartTile(TrendCardType.EXERCISE, Modifier.weight(1f)) {
                            vm.addTrendCard(TrendCardType.EXERCISE)
                            showAddDialog = false
                        }
                        AddChartTile(TrendCardType.MUSCLE, Modifier.weight(1f)) {
                            vm.addTrendCard(TrendCardType.MUSCLE)
                            showAddDialog = false
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        AddChartTile(TrendCardType.TRAINING, Modifier.weight(1f)) {
                            vm.addTrendCard(TrendCardType.TRAINING)
                            showAddDialog = false
                        }
                        AddChartTile(TrendCardType.MEASUREMENT, Modifier.weight(1f)) {
                            vm.addTrendCard(TrendCardType.MEASUREMENT)
                            showAddDialog = false
                        }
                    }
                } else {
                    Text("1. Choose Chart Type", style = MaterialTheme.typography.labelMedium)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf(
                            "line" to "📈 Line",
                            "area" to "⛰️ Area",
                            "bar" to "📊 Bar",
                            "combo" to "📉 Combo",
                            "waterfall" to "🌊 Waterfall",
                            "box" to "📦 Box/Range",
                            "scatter" to "🔵 Scatter",
                            "bubble" to "🫧 Bubble",
                            "corr_matrix" to "🧮 Matrix",
                            "sparklines" to "⚡ Sparklines",
                            "dumbbell" to "↔️ Slope",
                            "stacked" to "📶 Stacked",
                            "waffle" to "🧇 Waffle",
                            "histogram" to "📶 Histogram",
                            "donut" to "🍩 Donut",
                            "bullet" to "🎯 Bullet",
                            "radar" to "🕸️ Radar",
                            "rose" to "🌹 Rose",
                            "pareto" to "📐 Pareto",
                            "lollipop" to "🍭 Lollipop",
                            "heatmap" to "🟩 Heatmap"
                        ).forEach { (styleKey, styleLabel) ->
                            FilterChip(
                                selected = selectedAddChartStyle == styleKey,
                                onClick = { selectedAddChartStyle = styleKey },
                                label = { Text(styleLabel) }
                            )
                        }
                    }
                    Text("2. Choose Data", style = MaterialTheme.typography.labelMedium)
                    when (selectedAddChartStyle) {
                        "combo" -> {
                            AddDataOptionTile("🏋️", "1RM vs Volume", "Bars (Vol) + Line (1RM)", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "combo", metric = "e1rm")
                                showAddDialog = false
                            }
                        }
                        "waterfall" -> {
                            AddDataOptionTile("🏋️", "Session Gains", "Est. 1RM +/- deltas", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "waterfall", metric = "e1rm")
                                showAddDialog = false
                            }
                        }
                        "box" -> {
                            AddDataOptionTile("🏋️", "Top vs Backoff Spread", "Min / Median / Max Weight", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "box", metric = "best_weight")
                                showAddDialog = false
                            }
                        }
                        "bubble" -> {
                            AddDataOptionTile("🏋️", "Reps × Weight × Vol", "3-variable set bubbles", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "bubble", metric = "best_weight")
                                showAddDialog = false
                            }
                        }
                        "corr_matrix" -> {
                            AddDataOptionTile("🏋️", "Metric Correlation Grid", "Weight, Reps, Vol, 1RM", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "corr_matrix", metric = "e1rm")
                                showAddDialog = false
                            }
                        }
                        "sparklines" -> {
                            AddDataOptionTile("🏋️", "Top Lifts Sparklines", "6-lift mini dashboard", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "sparklines", metric = "e1rm")
                                showAddDialog = false
                            }
                        }
                        "dumbbell" -> {
                            AddDataOptionTile("🏋️", "Start → Now Slope", "Timeframe lift progress", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "dumbbell", metric = "e1rm")
                                showAddDialog = false
                            }
                        }
                        "waffle" -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                AddDataOptionTile("🔥", "Rep Ranges %", "10×10 grid", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "waffle", metric = "rep_ranges")
                                    showAddDialog = false
                                }
                                AddDataOptionTile("🔥", "RIR Zones %", "10×10 grid", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "waffle", metric = "rir_zones")
                                    showAddDialog = false
                                }
                            }
                        }
                        "histogram" -> {
                            AddDataOptionTile("🔥", "% of 1RM Intensity", "Set distribution by load", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "histogram", metric = "intensity")
                                showAddDialog = false
                            }
                        }
                        "bullet" -> {
                            AddDataOptionTile("💪", "Muscle Landmarks", "7d Sets vs MEV/MAV/MRV", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.MUSCLE, chartStyle = "bullet", muscle = "all", metric = "sets")
                                showAddDialog = false
                            }
                        }
                        "rose" -> {
                            AddDataOptionTile("💪", "Nightingale Muscle Rose", "Polar wedges vs MAV", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.MUSCLE, chartStyle = "rose", muscle = "all", metric = "sets")
                                showAddDialog = false
                            }
                        }
                        "pareto" -> {
                            AddDataOptionTile("💪", "80/20 Muscle Drivers", "Sorted sets + cumulative %", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.MUSCLE, chartStyle = "pareto", muscle = "all", metric = "sets")
                                showAddDialog = false
                            }
                        }
                        "lollipop" -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                AddDataOptionTile("💪", "Muscle Weekly", "Stems + dots", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.MUSCLE, chartStyle = "lollipop", muscle = "chest", metric = "sets")
                                    showAddDialog = false
                                }
                                AddDataOptionTile("🔥", "Workouts / wk", "Stems + dots", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "lollipop", metric = "workouts")
                                    showAddDialog = false
                                }
                            }
                        }
                        "scatter" -> {
                            AddDataOptionTile("🏋️", "Exercise Correlation", "Weight / 1RM vs Reps", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = "scatter", metric = "e1rm")
                                showAddDialog = false
                            }
                        }
                        "stacked" -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                AddDataOptionTile("🔥", "Rep Ranges / wk", "1–5 / 6–12 / 13+", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "stacked", metric = "rep_ranges")
                                    showAddDialog = false
                                }
                                AddDataOptionTile("🔥", "RIR Zones / wk", "0–1 / 2 / 3+ RIR", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "stacked", metric = "rir_zones")
                                    showAddDialog = false
                                }
                            }
                        }
                        "radar" -> {
                            AddDataOptionTile("💪", "Muscle Balance", "7d Sets vs MAV Target", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.MUSCLE, chartStyle = "radar", muscle = "all", metric = "sets")
                                showAddDialog = false
                            }
                        }
                        "donut" -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                AddDataOptionTile("🔥", "Rep Ranges", "1–5 / 6–12 / 13+", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "donut", metric = "rep_ranges")
                                    showAddDialog = false
                                }
                                AddDataOptionTile("🔥", "RIR Zones", "0–1 / 2 / 3+ RIR", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "donut", metric = "rir_zones")
                                    showAddDialog = false
                                }
                            }
                        }
                        "heatmap" -> {
                            AddDataOptionTile("🔥", "12-Week Consistency", "Daily training activity", Modifier.fillMaxWidth()) {
                                vm.addTrendCard(TrendCardType.TRAINING, chartStyle = "heatmap", metric = "consistency")
                                showAddDialog = false
                            }
                        }
                        else -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                AddDataOptionTile("🏋️", "Exercise", "Est. 1RM", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.EXERCISE, chartStyle = selectedAddChartStyle, metric = "e1rm")
                                    showAddDialog = false
                                }
                                AddDataOptionTile("💪", "Muscle", "Weekly sets", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.MUSCLE, chartStyle = selectedAddChartStyle, metric = "sets", muscle = "chest")
                                    showAddDialog = false
                                }
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                AddDataOptionTile("🔥", "Training", "Workouts / wk", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.TRAINING, chartStyle = selectedAddChartStyle, metric = "workouts")
                                    showAddDialog = false
                                }
                                AddDataOptionTile("⚖️", "Bodyweight", "Body metric", Modifier.weight(1f)) {
                                    vm.addTrendCard(TrendCardType.MEASUREMENT, chartStyle = selectedAddChartStyle, metric = "weight")
                                    showAddDialog = false
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    editingCard?.let { card ->
        ChartOptionsDialog(
            card = card,
            exName = exMap[card.exerciseId]?.name ?: card.exerciseId,
            muscles = landmarks.keys.sorted(),
            onPickExercise = {
                editingCard = null
                pickingExerciseForCard = card
            },
            onUpdate = { updated ->
                vm.updateTrendCard(updated)
                editingCard = updated
            },
            onRemove = {
                vm.removeTrendCard(card.id)
                editingCard = null
            },
            onDismiss = { editingCard = null }
        )
    }

    inspectingCard?.let { card ->
        ChartInspectDialog(
            card = card,
            exName = exMap[card.exerciseId]?.name ?: card.exerciseId,
            exMap = exMap,
            sets = completedSets,
            weeklyVol = weeklyVol,
            bodyMetrics = bodyMetrics,
            landmarks = landmarks,
            unit = unit,
            cutoff = cutoff,
            onEdit = {
                inspectingCard = null
                editingCard = card
            },
            onDismiss = { inspectingCard = null }
        )
    }

    pickingExerciseForCard?.let { card ->
        val exercisePointCounts = remember(completedSets, cutoff) {
            val datesByEx = hashMapOf<String, MutableSet<String>>()
            for (st in completedSets) {
                if (cutoff != null && st.date < cutoff) continue
                datesByEx.getOrPut(st.exerciseId) { hashSetOf() }.add(st.date)
            }
            datesByEx.mapValues { it.value.size }
        }
        ExercisePickerDialog(
            title = "Select Exercise",
            exercises = exercises,
            dataPointCounts = exercisePointCounts,
            onDismiss = { pickingExerciseForCard = null },
            onPick = { ex, _ ->
                val updated = card.copy(exerciseId = ex.id)
                vm.updateTrendCard(updated)
                pickingExerciseForCard = null
            }
        )
    }
}

@Composable
private fun AddChartTile(
    type: TrendCardType,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    Surface(
        color = MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(10.dp),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = modifier.clickable(onClick = onClick)
    ) {
        Column(
            modifier = Modifier.padding(vertical = 18.dp, horizontal = 8.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Text(type.icon, style = MaterialTheme.typography.headlineSmall)
            Text(type.label, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
private fun AddDataOptionTile(
    icon: String,
    title: String,
    subtitle: String,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    Surface(
        color = MaterialTheme.colorScheme.surfaceVariant,
        shape = RoundedCornerShape(10.dp),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = modifier.clickable(onClick = onClick)
    ) {
        Column(
            modifier = Modifier.padding(vertical = 12.dp, horizontal = 10.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text(icon, style = MaterialTheme.typography.titleLarge)
            Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
            Text(subtitle, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun TrendCardHeader(
    title: String,
    badge: String,
    onEdit: () -> Unit
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            title,
            style = MaterialTheme.typography.titleSmall,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f)
        )
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Surface(
                color = MaterialTheme.colorScheme.surfaceVariant,
                shape = RoundedCornerShape(6.dp)
            ) {
                Text(
                    badge,
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp)
                )
            }
            IconButton(onClick = onEdit) {
                Icon(Icons.Default.MoreVert, contentDescription = "Chart options")
            }
        }
    }
}

internal fun exerciseMetricLabel(metric: String, unit: String): String = when (metric) {
    "best_weight" -> "Best $unit"
    "volume" -> "Volume"
    "reps" -> "Reps"
    else -> "Est. 1RM"
}

@Composable
private fun ExerciseTrendCard(
    card: TrendCardConfig,
    exName: String,
    exMap: Map<String, ExerciseEntity>,
    sets: List<CompletedSetSummary>,
    unit: String,
    cutoff: String?,
    onInspect: () -> Unit,
    onEdit: () -> Unit
) {
    val points = remember(sets, card.exerciseId, card.metric, unit, cutoff) {
        exerciseSeries(sets, card.exerciseId, card.metric, unit, cutoff)
    }
    val overlayMetric = card.overlayMetric?.takeIf { it != card.metric }
    val overlayPoints = remember(sets, card.exerciseId, overlayMetric, unit, cutoff) {
        if (overlayMetric != null) exerciseSeries(sets, card.exerciseId, overlayMetric, unit, cutoff) else emptyList()
    }
    val metricLabel = exerciseMetricLabel(card.metric, unit)
    val overlayLabel = overlayMetric?.let { exerciseMetricLabel(it, unit) }
    val headerMetric = if (overlayLabel != null) "$metricLabel vs $overlayLabel" else metricLabel
    val unitSuffix = when (card.metric) {
        "reps" -> "reps"
        else -> unit
    }
    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = Modifier.clickable(onClick = onInspect)
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            TrendCardHeader("🏋️ $exName", headerMetric, onEdit)
            if (points.isEmpty()) {
                Text(
                    "No completed sets for $exName in this timeframe.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            } else {
                val latest = WorkoutLogic.formatNum(points.last().second)
                val best = WorkoutLogic.formatNum(points.maxOf { it.second })
                val summaryText = if (overlayPoints.isNotEmpty() && overlayLabel != null) {
                    val ovSuffix = if (overlayMetric == "reps") "reps" else unit
                    val ovLatest = WorkoutLogic.formatNum(overlayPoints.last().second)
                    "$metricLabel: $latest $unitSuffix · $overlayLabel: $ovLatest $ovSuffix"
                } else {
                    "Latest: $latest $unitSuffix · Best: $best $unitSuffix"
                }
                Text(
                    summaryText,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                val resolvedStyle = if (card.chartStyle == "auto") "line" else card.chartStyle
                when (resolvedStyle) {
                    "sparklines" -> SparklineTableChart(sets = sets, exMap = exMap, unit = unit, cutoff = cutoff)
                    "dumbbell" -> DumbbellSlopeChart(sets = sets, exMap = exMap, unit = unit, cutoff = cutoff)
                    "combo" -> {
                        val barMetric = card.overlayMetric?.takeIf { it != card.metric } ?: if (card.metric == "volume") "e1rm" else "volume"
                        val barPts = remember(sets, card.exerciseId, barMetric, unit, cutoff) {
                            exerciseSeries(sets, card.exerciseId, barMetric, unit, cutoff)
                        }
                        ComboTrendChart(
                            linePoints = points,
                            barPoints = barPts,
                            lineLabel = metricLabel,
                            barLabel = exerciseMetricLabel(barMetric, unit)
                        )
                    }
                    "waterfall" -> WaterfallChart(points = points)
                    "box" -> BoxRangeChart(sets = sets, exerciseId = card.exerciseId, metric = card.metric, unit = unit, cutoff = cutoff)
                    "bubble" -> BubbleTrendChart(sets = sets, exerciseId = card.exerciseId, unit = unit, cutoff = cutoff)
                    "corr_matrix" -> CorrelationMatrixChart(sets = sets, exerciseId = card.exerciseId, unit = unit, cutoff = cutoff)
                    "lollipop" -> LollipopChart(points = points)
                    "scatter" -> {
                        val xMetric = card.overlayMetric?.takeIf { it != card.metric }
                            ?: if (card.metric == "reps") "best_weight" else "reps"
                        val yMetric = card.metric
                        val scatterPts = remember(sets, card.exerciseId, xMetric, yMetric, unit, cutoff) {
                            sets.filter { it.exerciseId == card.exerciseId && (cutoff == null || it.date >= cutoff) }
                                .mapNotNull { st ->
                                    val x = setMetricValue(st, xMetric, unit) ?: return@mapNotNull null
                                    val y = setMetricValue(st, yMetric, unit) ?: return@mapNotNull null
                                    x to y
                                }
                        }
                        if (scatterPts.isEmpty()) {
                            Text(
                                "No sets with both metrics in this timeframe.",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        } else {
                            ScatterTrendChart(
                                points = scatterPts,
                                xLabel = exerciseMetricLabel(xMetric, unit),
                                yLabel = exerciseMetricLabel(yMetric, unit)
                            )
                        }
                    }
                    "bar" -> if (overlayPoints.isEmpty()) BarTrendChart(points = points) else LineTrendChart(
                        points = points,
                        fillArea = false,
                        overlayPoints = overlayPoints,
                        primaryLabel = metricLabel,
                        overlayLabel = overlayLabel
                    )
                    else -> LineTrendChart(
                        points = points,
                        fillArea = resolvedStyle == "area",
                        overlayPoints = overlayPoints,
                        primaryLabel = metricLabel,
                        overlayLabel = overlayLabel
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun MuscleTrendCard(
    card: TrendCardConfig,
    weeklyVol: List<MuscleVolumeRow>,
    sets: List<CompletedSetSummary>,
    exMap: Map<String, ExerciseEntity>,
    landmarks: Map<String, MuscleLandmark>,
    cutoff: String?,
    onInspect: () -> Unit,
    onEdit: () -> Unit
) {
    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = Modifier.clickable(onClick = onInspect)
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (card.muscle == "all") {
                val styleTitle = when (card.chartStyle) {
                    "radar" -> "🕸️ Muscle Balance (7d)" to "vs. MAV Target"
                    "bullet" -> "🎯 Muscle Landmarks (7d)" to "MEV–MAV–MRV"
                    "rose" -> "🌹 Muscle Rose (7d)" to "vs. MAV Target"
                    "pareto" -> "📐 Muscle Pareto (7d)" to "80/20 Volume"
                    else -> "💪 Sets per Muscle (7d)" to "vs. MEV–MRV"
                }
                TrendCardHeader(styleTitle.first, styleTitle.second, onEdit)
                if (weeklyVol.isEmpty()) {
                    Text("No muscle landmarks loaded.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else when (card.chartStyle) {
                    "radar" -> MuscleRadarChart(weeklyVol = weeklyVol)
                    "bullet" -> BulletMuscleChart(weeklyVol = weeklyVol)
                    "rose" -> NightingaleRoseChart(weeklyVol = weeklyVol)
                    "pareto" -> ParetoChart(items = weeklyVol.map { formatMuscleShort(it.muscle) to it.sets.toDouble() })
                    else -> {
                    FlowRow(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        weeklyVol.forEach { row ->
                            val pct = (row.sets.toFloat() / row.landmark.mrv.coerceAtLeast(1)).coerceIn(0f, 1f)
                            val ringColor = when {
                                row.sets > row.landmark.mrv -> Color(0xFFEF4444)
                                row.sets >= row.landmark.mav -> Color(0xFFEAB308)
                                row.sets >= row.landmark.mev -> Color(0xFF22C55E)
                                row.sets > 0 -> Color(0xFF38BDF8)
                                else -> Color(0xFF64748B)
                            }
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier.padding(horizontal = 2.dp)
                            ) {
                                Box(contentAlignment = Alignment.Center, modifier = Modifier.size(50.dp)) {
                                    val trackColor = MaterialTheme.colorScheme.outline
                                    Canvas(modifier = Modifier.fillMaxSize()) {
                                        drawArc(
                                            color = trackColor,
                                            startAngle = -90f,
                                            sweepAngle = 360f,
                                            useCenter = false,
                                            style = Stroke(width = 5.dp.toPx(), cap = StrokeCap.Round)
                                        )
                                        if (pct > 0f) {
                                            drawArc(
                                                color = ringColor,
                                                startAngle = -90f,
                                                sweepAngle = 360f * pct,
                                                useCenter = false,
                                                style = Stroke(width = 5.dp.toPx(), cap = StrokeCap.Round)
                                            )
                                        }
                                    }
                                    Text("${row.sets}", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
                                }
                                Text(
                                    formatMuscleLabel(row.muscle),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    maxLines = 1
                                )
                            }
                        }
                    }
                }
                }
            } else {
                val points = remember(sets, exMap, card.muscle, cutoff) {
                    muscleWeeklySeries(sets, exMap, card.muscle, cutoff)
                }
                val lm = landmarks[card.muscle]
                TrendCardHeader("💪 ${formatMuscleLabel(card.muscle)}", "Weekly Sets", onEdit)
                if (points.isEmpty()) {
                    Text(
                        "No logged sets for ${formatMuscleLabel(card.muscle)} in this timeframe.",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                } else {
                    if (lm != null) {
                        Text(
                            "MEV ${lm.mev} · MAV ${lm.mav} · MRV ${lm.mrv} sets/wk",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    val resolvedStyle = if (card.chartStyle == "auto") "bar" else card.chartStyle
                    when (resolvedStyle) {
                        "line" -> LineTrendChart(points = points, fillArea = false)
                        "area" -> LineTrendChart(points = points, fillArea = true)
                        "lollipop" -> LollipopChart(points = points)
                        else -> BarTrendChart(points = points, maxValueHint = lm?.mrv?.toDouble())
                    }
                }
            }
        }
    }
}

@Composable
private fun TrainingTrendCard(
    card: TrendCardConfig,
    sets: List<CompletedSetSummary>,
    unit: String,
    cutoff: String?,
    onInspect: () -> Unit,
    onEdit: () -> Unit
) {
    val isRepRanges = card.metric == "rep_ranges"
    val isRirZones = card.metric == "rir_zones"
    val isIntensity = card.metric == "intensity" || card.chartStyle == "histogram"
    val isConsistency = card.metric == "consistency" || card.chartStyle == "heatmap"

    val points = remember(sets, card.metric, unit, cutoff) {
        if (isRepRanges) {
            var s = 0; var h = 0; var e = 0
            for (st in sets) {
                if (cutoff != null && st.date < cutoff) continue
                val r = st.reps ?: continue
                when {
                    r <= 5 -> s++
                    r <= 12 -> h++
                    else -> e++
                }
            }
            listOf("1-5 Str" to s.toDouble(), "6-12 Hyp" to h.toDouble(), "13+ End" to e.toDouble()).filter { it.second > 0 }
        } else if (isRirZones) {
            var hard = 0; var mod = 0; var light = 0
            for (st in sets) {
                if (cutoff != null && st.date < cutoff) continue
                val rir = st.rir ?: continue
                when {
                    rir <= 1.0 -> hard++
                    rir <= 2.5 -> mod++
                    else -> light++
                }
            }
            listOf("RIR 0-1" to hard.toDouble(), "RIR 2" to mod.toDouble(), "RIR 3+" to light.toDouble()).filter { it.second > 0 }
        } else {
            trainingWeeklySeries(sets, card.metric, unit, cutoff)
        }
    }
    val streak = remember(sets) { weeklyStreakCount(sets) }
    val metricLabel = when (card.metric) {
        "sets" -> "Sets / wk"
        "volume" -> "Volume ($unit)"
        "rep_ranges" -> "Rep Ranges"
        "rir_zones" -> "RIR Zones"
        "intensity" -> "% 1RM Intensity"
        "consistency" -> "Consistency"
        else -> "Workouts / wk"
    }
    val today = remember { LocalDate.now() }
    val monday = remember(today) { today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)) }
    val activeThisWeek = remember(sets, monday) {
        val start = monday.toString()
        sets.filter { it.date >= start }.map { it.date }.toSet()
    }
    val dayLetters = listOf("M", "T", "W", "T", "F", "S", "S")

    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = Modifier.clickable(onClick = onInspect)
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            TrendCardHeader("🔥 Training Consistency", metricLabel, onEdit)
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    "Streak: ${streak}w · This week: ${activeThisWeek.size} workouts",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                dayLetters.forEachIndexed { idx, letter ->
                    val dStr = monday.plusDays(idx.toLong()).toString()
                    val active = dStr in activeThisWeek
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(30.dp)
                            .clip(CircleShape)
                            .background(if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceVariant)
                    ) {
                        Text(
                            letter,
                            style = MaterialTheme.typography.labelSmall,
                            fontWeight = FontWeight.Bold,
                            color = if (active) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
            if (isConsistency) {
                ConsistencyHeatmapChart(sets = sets)
            } else if (isIntensity) {
                IntensityHistogramChart(sets = sets, cutoff = cutoff)
            } else if (card.chartStyle == "stacked" && (isRepRanges || isRirZones)) {
                val stackedWeeks = remember(sets, card.metric, cutoff) {
                    weeklyZoneBuckets(sets, isRirZones, cutoff)
                }
                if (stackedWeeks.isEmpty()) {
                    Text("No completed sets in this timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    val labels = if (isRirZones) listOf("RIR 0–1", "RIR 2", "RIR 3+") else listOf("1–5 Str", "6–12 Hyp", "13+ End")
                    val colors = listOf(Color(0xFFEF4444), Color(0xFFF0B429), Color(0xFF2EAD6B))
                    StackedBarChart(weeks = stackedWeeks, seriesLabels = labels, colors = colors)
                }
            } else if (points.isNotEmpty()) {
                val resolvedStyle = if (card.chartStyle == "auto") {
                    if (isRepRanges || isRirZones) "donut" else "bar"
                } else {
                    card.chartStyle
                }
                when (resolvedStyle) {
                    "donut" -> DonutBreakdownChart(slices = points)
                    "waffle" -> WaffleChart(slices = points)
                    "lollipop" -> LollipopChart(points = points)
                    "line" -> LineTrendChart(points = points, fillArea = false)
                    "area" -> LineTrendChart(points = points, fillArea = true)
                    else -> BarTrendChart(points = points)
                }
            }
        }
    }
}

@Composable
private fun MeasurementTrendCard(
    card: TrendCardConfig,
    bodyMetrics: List<BodyMetricEntity>,
    unit: String,
    cutoff: String?,
    onLog: (Double?, Double?) -> Unit,
    onInspect: () -> Unit,
    onEdit: () -> Unit
) {
    val isBf = card.metric == "body_fat"
    val points = remember(bodyMetrics, card.metric, unit, cutoff) {
        measurementSeries(bodyMetrics, card.metric, unit, cutoff)
    }
    var inputText by remember(card.metric) { mutableStateOf("") }

    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = Modifier.clickable(onClick = onInspect)
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            TrendCardHeader(
                if (isBf) "⚖️ Body Fat %" else "⚖️ Body Weight",
                if (isBf) "%" else unit,
                onEdit
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                OutlinedTextField(
                    value = inputText,
                    onValueChange = { inputText = it },
                    label = { Text(if (isBf) "Body Fat (%)" else "Weight ($unit)") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
                Button(onClick = {
                    val v = inputText.toDoubleOrNull()
                    if (v != null && v > 0) {
                        if (isBf) onLog(null, v) else onLog(v, null)
                        inputText = ""
                    }
                }) { Text("Log") }
            }
            if (points.isNotEmpty()) {
                val latest = WorkoutLogic.formatNum(points.last().second)
                Text(
                    "Latest: $latest ${if (isBf) "%" else unit}",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                val resolvedStyle = if (card.chartStyle == "auto") "line" else card.chartStyle
                if (resolvedStyle == "bar") {
                    BarTrendChart(points = points)
                } else {
                    LineTrendChart(points = points, fillArea = resolvedStyle == "area")
                }
            }
        }
    }
}

@Composable
internal fun LineTrendChart(
    points: List<Pair<String, Double>>,
    fillArea: Boolean = false,
    overlayPoints: List<Pair<String, Double>> = emptyList(),
    primaryLabel: String? = null,
    overlayLabel: String? = null
) {
    val lineColor = MaterialTheme.colorScheme.primary
    val overlayColor = Color(0xFFF0B429)
    val gridColor = MaterialTheme.colorScheme.outline
    val minVal = points.minOf { it.second }
    val maxVal = points.maxOf { it.second }
    val span = (maxVal - minVal).takeIf { it > 0.0 } ?: 1.0
    val hasOverlay = overlayPoints.isNotEmpty()
    val ovMin = if (hasOverlay) overlayPoints.minOf { it.second } else 0.0
    val ovMax = if (hasOverlay) overlayPoints.maxOf { it.second } else 0.0
    val ovSpan = (ovMax - ovMin).takeIf { it > 0.0 } ?: 1.0
    val overlayByDate = remember(overlayPoints) { overlayPoints.toMap() }

    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(110.dp)
                .padding(vertical = 6.dp)
        ) {
            drawLine(gridColor, Offset(0f, 0f), Offset(size.width, 0f), strokeWidth = 1f)
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)

            if (points.size == 1) {
                drawCircle(lineColor, radius = 6.dp.toPx(), center = Offset(size.width / 2f, size.height / 2f))
                if (hasOverlay) {
                    drawCircle(overlayColor, radius = 4.dp.toPx(), center = Offset(size.width / 2f, size.height / 2f))
                }
                return@Canvas
            }

            val path = Path()
            val coords = points.mapIndexed { idx, (_, v) ->
                val x = (idx.toFloat() / (points.size - 1).coerceAtLeast(1)) * size.width
                val y = size.height - (((v - minVal) / span).toFloat() * size.height)
                Offset(x, y)
            }
            coords.forEachIndexed { idx, pt ->
                if (idx == 0) path.moveTo(pt.x, pt.y) else path.lineTo(pt.x, pt.y)
            }
            if (fillArea && coords.size >= 2) {
                val areaPath = Path().apply {
                    addPath(path)
                    lineTo(coords.last().x, size.height)
                    lineTo(coords.first().x, size.height)
                    close()
                }
                drawPath(areaPath, color = lineColor.copy(alpha = 0.2f))
            }
            drawPath(path, color = lineColor, style = Stroke(width = 2.5.dp.toPx(), cap = StrokeCap.Round))
            coords.forEach { pt ->
                drawCircle(lineColor, radius = 3.5.dp.toPx(), center = pt)
            }

            if (hasOverlay) {
                val ovCoords = points.mapIndexedNotNull { idx, (date, _) ->
                    overlayByDate[date]?.let { v ->
                        val x = (idx.toFloat() / (points.size - 1).coerceAtLeast(1)) * size.width
                        val y = size.height - (((v - ovMin) / ovSpan).toFloat() * size.height)
                        Offset(x, y)
                    }
                }
                if (ovCoords.size >= 2) {
                    val ovPath = Path()
                    ovCoords.forEachIndexed { idx, pt ->
                        if (idx == 0) ovPath.moveTo(pt.x, pt.y) else ovPath.lineTo(pt.x, pt.y)
                    }
                    drawPath(ovPath, color = overlayColor, style = Stroke(width = 2.5.dp.toPx(), cap = StrokeCap.Round))
                }
                ovCoords.forEach { pt ->
                    drawCircle(overlayColor, radius = 3.5.dp.toPx(), center = pt)
                }
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(points.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            if (!hasOverlay) {
                Text(
                    "Min ${WorkoutLogic.formatNum(minVal)} · Max ${WorkoutLogic.formatNum(maxVal)}",
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            Text(points.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        if (hasOverlay) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(top = 2.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Canvas(modifier = Modifier.size(8.dp)) { drawCircle(lineColor) }
                    Text(
                        "${primaryLabel ?: "Primary"}: ${WorkoutLogic.formatNum(minVal)}–${WorkoutLogic.formatNum(maxVal)}",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Canvas(modifier = Modifier.size(8.dp)) { drawCircle(overlayColor) }
                    Text(
                        "${overlayLabel ?: "Overlay"}: ${WorkoutLogic.formatNum(ovMin)}–${WorkoutLogic.formatNum(ovMax)}",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
    }
}

private fun setMetricValue(st: CompletedSetSummary, metric: String, unit: String): Double? = when (metric) {
    "best_weight" -> st.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) }
    "reps" -> st.reps?.toDouble()
    "volume" -> {
        val w = st.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: return null
        val r = st.reps ?: return null
        w * r
    }
    else -> {
        val w = st.weightKg ?: return null
        val r = st.reps ?: return null
        if (w <= 0.0 || r <= 0) null else WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(w, r), unit)
    }
}

private fun weeklyZoneBuckets(
    sets: List<CompletedSetSummary>,
    isRir: Boolean,
    cutoff: String?
): List<Pair<String, List<Double>>> {
    val byWeek = linkedMapOf<String, IntArray>()
    for (st in sets) {
        if (cutoff != null && st.date < cutoff) continue
        val bucket = if (isRir) {
            val rir = st.rir ?: continue
            when {
                rir <= 1.0 -> 0
                rir <= 2.5 -> 1
                else -> 2
            }
        } else {
            val r = st.reps ?: continue
            when {
                r <= 5 -> 0
                r <= 12 -> 1
                else -> 2
            }
        }
        val wk = weekStartOf(st.date)
        byWeek.getOrPut(wk) { IntArray(3) }[bucket]++
    }
    return byWeek.entries.sortedBy { it.key }.takeLast(12).map { (wk, arr) ->
        wk to listOf(arr[0].toDouble(), arr[1].toDouble(), arr[2].toDouble())
    }
}

@Composable
internal fun ScatterTrendChart(
    points: List<Pair<Double, Double>>,
    xLabel: String,
    yLabel: String
) {
    val dotColor = MaterialTheme.colorScheme.primary
    val trendColor = Color(0xFFF0B429)
    val gridColor = MaterialTheme.colorScheme.outline
    val xMin = points.minOf { it.first }
    val xMax = points.maxOf { it.first }
    val yMin = points.minOf { it.second }
    val yMax = points.maxOf { it.second }
    val xSpan = (xMax - xMin).takeIf { it > 0.0 } ?: 1.0
    val ySpan = (yMax - yMin).takeIf { it > 0.0 } ?: 1.0

    val pearson = remember(points) {
        if (points.size < 3) null else {
            val mx = points.sumOf { it.first } / points.size
            val my = points.sumOf { it.second } / points.size
            var num = 0.0; var dx2 = 0.0; var dy2 = 0.0
            for ((x, y) in points) {
                val dx = x - mx; val dy = y - my
                num += dx * dy; dx2 += dx * dx; dy2 += dy * dy
            }
            val denom = sqrt(dx2 * dy2)
            if (denom > 1e-9) (num / denom) to (num / dx2 to (my - (num / dx2) * mx)) else null
        }
    }

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(120.dp)
                .padding(6.dp)
        ) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            drawLine(gridColor, Offset(0f, 0f), Offset(0f, size.height), strokeWidth = 1f)
            drawLine(gridColor.copy(alpha = 0.4f), Offset(0f, size.height / 2f), Offset(size.width, size.height / 2f), strokeWidth = 1f)

            pearson?.second?.let { (slope, intercept) ->
                val y0 = slope * xMin + intercept
                val y1 = slope * xMax + intercept
                val py0 = size.height - (((y0 - yMin) / ySpan).toFloat().coerceIn(0f, 1f) * size.height)
                val py1 = size.height - (((y1 - yMin) / ySpan).toFloat().coerceIn(0f, 1f) * size.height)
                drawLine(
                    color = trendColor.copy(alpha = 0.85f),
                    start = Offset(0f, py0),
                    end = Offset(size.width, py1),
                    strokeWidth = 2.dp.toPx(),
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 8f), 0f)
                )
            }

            points.forEach { (x, y) ->
                val px = (((x - xMin) / xSpan).toFloat() * size.width)
                val py = size.height - (((y - yMin) / ySpan).toFloat() * size.height)
                drawCircle(dotColor.copy(alpha = 0.35f), radius = 6.dp.toPx(), center = Offset(px, py))
                drawCircle(dotColor, radius = 3.dp.toPx(), center = Offset(px, py))
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(
                "$xLabel: ${WorkoutLogic.formatNum(xMin)}–${WorkoutLogic.formatNum(xMax)}",
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            pearson?.first?.let { r ->
                val rStr = ((r * 100).roundToInt() / 100.0).toString()
                Text(
                    "r = $rStr (${points.size} sets)",
                    style = MaterialTheme.typography.labelSmall,
                    fontWeight = FontWeight.SemiBold,
                    color = trendColor
                )
            }
            Text(
                "$yLabel: ${WorkoutLogic.formatNum(yMin)}–${WorkoutLogic.formatNum(yMax)}",
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun StackedBarChart(
    weeks: List<Pair<String, List<Double>>>,
    seriesLabels: List<String>,
    colors: List<Color>
) {
    val gridColor = MaterialTheme.colorScheme.outline
    val maxTotal = weeks.maxOfOrNull { it.second.sum() }?.takeIf { it > 0.0 } ?: 1.0

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(104.dp)
                .padding(vertical = 4.dp)
        ) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            val slotW = size.width / weeks.size.coerceAtLeast(1)
            val barW = (slotW * 0.58f).coerceAtMost(28.dp.toPx())
            weeks.forEachIndexed { idx, (_, segs) ->
                val left = idx * slotW + (slotW - barW) / 2f
                var yBottom = size.height
                segs.forEachIndexed { sIdx, v ->
                    if (v > 0.0) {
                        val h = ((v / maxTotal).toFloat() * size.height).coerceAtLeast(2.dp.toPx())
                        val top = (yBottom - h).coerceAtLeast(0f)
                        drawRect(
                            color = colors.getOrElse(sIdx) { gridColor },
                            topLeft = Offset(left, top),
                            size = Size(barW, yBottom - top)
                        )
                        yBottom = top
                    }
                }
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(weeks.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Peak: ${maxTotal.roundToInt()} sets/wk", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(weeks.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            seriesLabels.forEachIndexed { idx, lbl ->
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Canvas(modifier = Modifier.size(8.dp)) { drawCircle(colors.getOrElse(idx) { gridColor }) }
                    Text(lbl, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun MuscleRadarChart(weeklyVol: List<MuscleVolumeRow>) {
    val axes = remember(weeklyVol) {
        weeklyVol.sortedByDescending { it.landmark.mav }.take(7)
    }
    if (axes.size < 3) {
        Text("Need at least 3 muscle groups for Radar view.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val primary = MaterialTheme.colorScheme.primary
    val gridColor = MaterialTheme.colorScheme.outline

    Column(verticalArrangement = Arrangement.spacedBy(8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Canvas(
            modifier = Modifier
                .size(180.dp)
                .padding(8.dp)
        ) {
            val cx = size.width / 2f
            val cy = size.height / 2f
            val rMax = size.minDimension / 2f
            val n = axes.size

            // 3 concentric guide rings (33%, 66%, 100% MAV)
            listOf(0.33f, 0.66f, 1f).forEach { frac ->
                val ringPath = Path()
                for (i in 0 until n) {
                    val angle = -PI / 2.0 + (2.0 * PI * i / n)
                    val x = cx + (rMax * frac * cos(angle)).toFloat()
                    val y = cy + (rMax * frac * sin(angle)).toFloat()
                    if (i == 0) ringPath.moveTo(x, y) else ringPath.lineTo(x, y)
                }
                ringPath.close()
                drawPath(ringPath, color = gridColor.copy(alpha = 0.6f), style = Stroke(width = 1.dp.toPx()))
            }

            // Spokes + data polygon
            val dataPath = Path()
            val pts = axes.mapIndexed { i, row ->
                val angle = -PI / 2.0 + (2.0 * PI * i / n)
                val sx = cx + (rMax * cos(angle)).toFloat()
                val sy = cy + (rMax * sin(angle)).toFloat()
                drawLine(gridColor.copy(alpha = 0.5f), Offset(cx, cy), Offset(sx, sy), strokeWidth = 1.dp.toPx())

                val ratio = (row.sets.toFloat() / row.landmark.mav.coerceAtLeast(1)).coerceIn(0.05f, 1.15f)
                val px = cx + (rMax * (ratio / 1.15f) * cos(angle)).toFloat()
                val py = cy + (rMax * (ratio / 1.15f) * sin(angle)).toFloat()
                Offset(px, py)
            }
            pts.forEachIndexed { idx, pt ->
                if (idx == 0) dataPath.moveTo(pt.x, pt.y) else dataPath.lineTo(pt.x, pt.y)
            }
            dataPath.close()
            drawPath(dataPath, color = primary.copy(alpha = 0.25f))
            drawPath(dataPath, color = primary, style = Stroke(width = 2.5.dp.toPx()))
            pts.forEach { pt -> drawCircle(primary, radius = 3.5.dp.toPx(), center = pt) }
        }
        FlowRow(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            axes.forEach { row ->
                Text(
                    "${formatMuscleLabel(row.muscle)}: ${row.sets}/${row.landmark.mav}",
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}

@Composable
internal fun ConsistencyHeatmapChart(sets: List<CompletedSetSummary>) {
    val primary = MaterialTheme.colorScheme.primary
    val emptyCol = MaterialTheme.colorScheme.surfaceVariant
    val setsByDate = remember(sets) { sets.groupingBy { it.date }.eachCount() }
    val weeks = 12
    val today = LocalDate.now()
    val thisMonday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
    val startMonday = thisMonday.minusWeeks((weeks - 1).toLong())

    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(92.dp)
        ) {
            val gap = 4.dp.toPx()
            val cellW = ((size.width - gap * (weeks - 1)) / weeks).coerceAtMost(22.dp.toPx())
            val cellH = ((size.height - gap * 6) / 7f).coerceAtMost(cellW)
            val totalW = weeks * cellW + (weeks - 1) * gap
            val startX = (size.width - totalW) / 2f
            for (w in 0 until weeks) {
                for (d in 0..6) {
                    val dt = startMonday.plusWeeks(w.toLong()).plusDays(d.toLong())
                    val count = setsByDate[dt.toString()] ?: 0
                    val color = when {
                        dt.isAfter(today) -> emptyCol.copy(alpha = 0.25f)
                        count == 0 -> emptyCol
                        count <= 5 -> primary.copy(alpha = 0.35f)
                        count <= 12 -> primary.copy(alpha = 0.65f)
                        else -> primary
                    }
                    drawRoundRect(
                        color = color,
                        topLeft = Offset(startX + w * (cellW + gap), d * (cellH + gap)),
                        size = Size(cellW, cellH),
                        cornerRadius = CornerRadius(3.dp.toPx(), 3.dp.toPx())
                    )
                }
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(startMonday.toString(), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Last 12 weeks (sets/day)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(today.toString(), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun DonutBreakdownChart(slices: List<Pair<String, Double>>) {
    val total = slices.sumOf { it.second }.takeIf { it > 0.0 } ?: return
    val palette = listOf(
        MaterialTheme.colorScheme.primary,
        MaterialTheme.colorScheme.tertiary,
        MaterialTheme.colorScheme.secondary,
        Color(0xFFF0B429),
        Color(0xFF3FB950)
    )
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Canvas(modifier = Modifier.size(92.dp)) {
            var startAngle = -90f
            slices.forEachIndexed { idx, (_, v) ->
                val sweep = (v / total).toFloat() * 360f
                drawArc(
                    color = palette[idx % palette.size],
                    startAngle = startAngle,
                    sweepAngle = sweep,
                    useCenter = false,
                    style = Stroke(width = 16.dp.toPx(), cap = StrokeCap.Butt)
                )
                startAngle += sweep
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.weight(1f)) {
            slices.forEachIndexed { idx, (label, v) ->
                val pct = ((v / total) * 100.0).roundToInt()
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(
                        modifier = Modifier
                            .size(10.dp)
                            .clip(CircleShape)
                            .background(palette[idx % palette.size])
                    )
                    Text(
                        text = "$label · $pct% (${WorkoutLogic.formatNum(v)})",
                        style = MaterialTheme.typography.bodySmall
                    )
                }
            }
        }
    }
}

@Composable
internal fun BarTrendChart(
    points: List<Pair<String, Double>>,
    maxValueHint: Double? = null
) {
    val barColor = MaterialTheme.colorScheme.primary
    val gridColor = MaterialTheme.colorScheme.outline
    val maxVal = maxOf(points.maxOf { it.second }, maxValueHint ?: 0.0).takeIf { it > 0.0 } ?: 1.0

    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(96.dp)
                .padding(vertical = 4.dp)
        ) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            val slotW = size.width / points.size.coerceAtLeast(1)
            val barW = (slotW * 0.58f).coerceAtMost(28.dp.toPx())
            points.forEachIndexed { idx, (_, v) ->
                val h = ((v / maxVal).toFloat() * size.height).coerceAtLeast(3.dp.toPx())
                val left = idx * slotW + (slotW - barW) / 2f
                drawRoundRect(
                    color = barColor,
                    topLeft = Offset(left, size.height - h),
                    size = Size(barW, h),
                    cornerRadius = CornerRadius(4.dp.toPx(), 4.dp.toPx())
                )
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(points.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Peak: ${(maxVal * 10.0).roundToInt() / 10.0}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(points.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
private fun ChartOptionsDialog(
    card: TrendCardConfig,
    exName: String,
    muscles: List<String>,
    onPickExercise: () -> Unit,
    onUpdate: (TrendCardConfig) -> Unit,
    onRemove: () -> Unit,
    onDismiss: () -> Unit
) {
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text("${card.type.icon} ${card.type.label} Options", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                TextButton(onClick = onDismiss) { Text("Done") }
            }
            HorizontalDivider()

                when (card.type) {
                    TrendCardType.EXERCISE -> {
                        OutlinedButton(onClick = onPickExercise, modifier = Modifier.fillMaxWidth()) {
                            Text("Exercise: $exName", maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        Text("Metric", style = MaterialTheme.typography.labelMedium)
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            listOf(
                                "e1rm" to "🏋️ Est. 1RM",
                                "best_weight" to "⚖️ Best Weight",
                                "volume" to "📦 Volume",
                                "reps" to "🔁 Reps"
                            ).forEach { (k, lbl) ->
                                FilterChip(
                                    selected = card.metric == k,
                                    onClick = {
                                        val nextOverlay = if (card.overlayMetric == k) null else card.overlayMetric
                                        onUpdate(card.copy(metric = k, overlayMetric = nextOverlay))
                                    },
                                    label = { Text(lbl) }
                                )
                            }
                        }
                        Text("Overlay Metric (Correlation)", style = MaterialTheme.typography.labelMedium)
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            FilterChip(
                                selected = card.overlayMetric == null,
                                onClick = { onUpdate(card.copy(overlayMetric = null)) },
                                label = { Text("🚫 None") }
                            )
                            listOf(
                                "e1rm" to "🏋️ Est. 1RM",
                                "best_weight" to "⚖️ Best Weight",
                                "volume" to "📦 Volume",
                                "reps" to "🔁 Reps"
                            )
                                .filter { (k, _) -> k != card.metric }
                                .forEach { (k, lbl) ->
                                    FilterChip(
                                        selected = card.overlayMetric == k,
                                        onClick = { onUpdate(card.copy(overlayMetric = k)) },
                                        label = { Text(lbl) }
                                    )
                                }
                        }
                    }

                    TrendCardType.MUSCLE -> {
                        Text("Muscle Group", style = MaterialTheme.typography.labelMedium)
                        Row(
                            modifier = Modifier.horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            FilterChip(
                                selected = card.muscle == "all",
                                onClick = { onUpdate(card.copy(muscle = "all")) },
                                label = { Text("💪 All (7d)") }
                            )
                            muscles.forEach { m ->
                                FilterChip(
                                    selected = card.muscle == m,
                                    onClick = { onUpdate(card.copy(muscle = m)) },
                                    label = { Text(formatMuscleLabel(m)) }
                                )
                            }
                        }
                    }

                    TrendCardType.TRAINING -> {
                        Text("Metric", style = MaterialTheme.typography.labelMedium)
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            listOf(
                                "workouts" to "🔥 Workouts / wk",
                                "sets" to "🔢 Sets / wk",
                                "volume" to "📦 Volume / wk",
                                "rep_ranges" to "📊 Rep Ranges",
                                "rir_zones" to "🎯 RIR Zones",
                                "intensity" to "⚡ Intensity %",
                                "consistency" to "🟩 12w Heatmap"
                            ).forEach { (k, lbl) ->
                                FilterChip(selected = card.metric == k, onClick = { onUpdate(card.copy(metric = k)) }, label = { Text(lbl) })
                            }
                        }
                    }

                    TrendCardType.MEASUREMENT -> {
                        Text("Measurement", style = MaterialTheme.typography.labelMedium)
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            FilterChip(selected = card.metric != "body_fat", onClick = { onUpdate(card.copy(metric = "weight")) }, label = { Text("⚖️ Bodyweight") })
                            FilterChip(selected = card.metric == "body_fat", onClick = { onUpdate(card.copy(metric = "body_fat")) }, label = { Text("📏 Body Fat %") })
                        }
                    }
                }

                val styleOptions = when (card.type) {
                    TrendCardType.TRAINING -> buildList {
                        add("auto" to "✨ Auto")
                        add("bar" to "📊 Bar")
                        add("line" to "📈 Line")
                        add("area" to "⛰️ Area")
                        add("lollipop" to "🍭 Lollipop")
                        add("donut" to "🍩 Donut")
                        if (card.metric == "rep_ranges" || card.metric == "rir_zones") {
                            add("stacked" to "📶 Stacked")
                            add("waffle" to "🧇 Waffle")
                        }
                        add("histogram" to "📶 Histogram")
                        add("heatmap" to "🟩 Heatmap")
                    }
                    TrendCardType.MUSCLE -> if (card.muscle == "all") listOf(
                        "auto" to "✨ Auto (Rings)",
                        "bullet" to "🎯 Bullet",
                        "radar" to "🕸️ Radar",
                        "rose" to "🌹 Rose",
                        "pareto" to "📐 Pareto"
                    ) else listOf(
                        "auto" to "✨ Auto",
                        "bar" to "📊 Bar",
                        "line" to "📈 Line",
                        "area" to "⛰️ Area",
                        "lollipop" to "🍭 Lollipop"
                    )
                    TrendCardType.EXERCISE -> listOf(
                        "auto" to "✨ Auto",
                        "line" to "📈 Line",
                        "area" to "⛰️ Area",
                        "bar" to "📊 Bar",
                        "combo" to "📉 Combo",
                        "waterfall" to "🌊 Waterfall",
                        "box" to "📦 Box/Range",
                        "scatter" to "🔵 Scatter",
                        "bubble" to "🫧 Bubble",
                        "corr_matrix" to "🧮 Matrix",
                        "lollipop" to "🍭 Lollipop",
                        "sparklines" to "⚡ Sparklines",
                        "dumbbell" to "↔️ Slope"
                    )
                    else -> listOf(
                        "auto" to "✨ Auto",
                        "line" to "📈 Line",
                        "area" to "⛰️ Area",
                        "bar" to "📊 Bar"
                    )
                }
                if (styleOptions.isNotEmpty()) {
                    Text("Chart Style", style = MaterialTheme.typography.labelMedium)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        styleOptions.forEach { (k, lbl) ->
                            FilterChip(
                                selected = card.chartStyle == k,
                                onClick = { onUpdate(card.copy(chartStyle = k)) },
                                label = { Text(lbl) }
                            )
                        }
                    }
                }

                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                    TextButton(onClick = onRemove) {
                        Text("Remove Chart", color = MaterialTheme.colorScheme.error)
                    }
                }
            }
        }
    }
