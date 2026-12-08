package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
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
import androidx.compose.foundation.text.KeyboardOptions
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
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.ui.theme.AppColors

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun SharedTrendsContent(
    controller: SharedSecondaryController,
    defs: EngineDefs?,
    modifier: Modifier = Modifier
) {
    val completedSets by controller.completedSets.collectAsState()
    val sessions by controller.recentSessions.collectAsState()
    val bodyMetrics by controller.bodyMetrics.collectAsState()
    val unit by controller.unit.collectAsState()
    val customExercises by controller.customExercises.collectAsState()
    val timeframe by controller.trendTimeframe.collectAsState()
    val trendCards by controller.trendCards.collectAsState()
    val customPresets by controller.customTrendPresets.collectAsState()
    val landmarkOverrides by controller.landmarkOverrides.collectAsState()
    val knownMaxes by controller.knownMaxes.collectAsState()

    var bwInput by remember { mutableStateOf("") }
    var showAddCardSheet by remember { mutableStateOf(false) }
    var showPresetsSheet by remember { mutableStateOf(false) }
    var showLandmarksSheet by remember { mutableStateOf(false) }
    var showMaxesSheet by remember { mutableStateOf(false) }

    val allExercises = remember(defs, customExercises) {
        (customExercises + (defs?.exercises ?: emptyList())).distinctBy { it.id }
    }
    val exMap = remember(allExercises) { allExercises.associateBy { it.id } }
    val baseLandmarks = remember(defs) { defs?.landmarks ?: emptyMap() }
    val today = remember { todayIsoDate() }
    val cutoffDate = remember(timeframe, today) {
        timeframe.days?.let { DateHelper.addDays(today, -it) }
    }

    val filteredSets = remember(completedSets, cutoffDate) {
        if (cutoffDate == null) completedSets else completedSets.filter { it.date >= cutoffDate }
    }
    val filteredSessions = remember(sessions, cutoffDate) {
        val completed = sessions.filter { it.status == "completed" }
        if (cutoffDate == null) completed else completed.filter { it.date >= cutoffDate }
    }
    val prCount = remember(filteredSets) { filteredSets.count { it.isPr == 1 } }
    val totalTonnageDisp = remember(filteredSets, unit) {
        filteredSets.sumOf { s ->
            val wt = WorkoutLogic.kgToDisplay(s.weightKg ?: 0.0, unit)
            wt * (s.reps ?: 0)
        }
    }

    val weeklyCounts = remember(filteredSessions, today) {
        val completedDates = filteredSessions.map { it.date }
        (7 downTo 0).map { weeksAgo ->
            val start = DateHelper.addDays(today, -(weeksAgo * 7 + 6))
            val end = DateHelper.addDays(today, -(weeksAgo * 7))
            val cnt = completedDates.count { it in start..end }.toDouble()
            SharedTrendPoint(if (weeksAgo == 0) "Now" else "-${weeksAgo}w", cnt)
        }
    }

    val sessionCountsByDate = remember(sessions) {
        sessions.filter { it.status == "completed" }.groupingBy { it.date }.eachCount()
    }

    val muscleSets = remember(completedSets, exMap, today) {
        val cutoff = DateHelper.addDays(today, -6)
        val counts = mutableMapOf<String, Double>()
        completedSets.filter { it.date >= cutoff }.forEach { s ->
            val ex = exMap[s.exerciseId] ?: return@forEach
            ex.primaryMuscles.forEach { m -> counts[m] = (counts[m] ?: 0.0) + 1.0 }
            ex.secondaryMuscles.forEach { m -> counts[m] = (counts[m] ?: 0.0) + 0.5 }
        }
        counts.entries.sortedByDescending { it.value }.map { it.key to it.value }
    }

    val top1Rms = remember(filteredSets, exMap, unit) {
        val best = mutableMapOf<String, Double>()
        filteredSets.forEach { s ->
            val e1rm = WorkoutLogic.estimate1RmKg(s.weightKg ?: 0.0, s.reps ?: 0)
            if (e1rm > (best[s.exerciseId] ?: 0.0)) best[s.exerciseId] = e1rm
        }
        best.entries.sortedByDescending { it.value }.take(8).map { (id, kg) ->
            (exMap[id]?.name ?: id) to WorkoutLogic.kgToDisplay(kg, unit)
        }
    }

    LazyColumn(
        modifier = modifier.fillMaxSize().padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth().padding(top = 6.dp).horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                SharedTrendTimeframe.entries.forEach { tf ->
                    FilterChip(
                        selected = timeframe == tf,
                        onClick = { controller.setTrendTimeframe(tf) },
                        label = { Text(tf.label) }
                    )
                }
            }
        }

        item {
            Row(
                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Button(onClick = { showAddCardSheet = true }) {
                    Icon(Icons.Default.Add, contentDescription = null)
                    Text(" Card")
                }
                OutlinedButton(onClick = { showPresetsSheet = true }) { Text("Presets") }
                OutlinedButton(onClick = { showLandmarksSheet = true }) { Text("Landmarks") }
                OutlinedButton(onClick = { showMaxesSheet = true }) { Text("1RM Maxes") }
            }
        }

        item {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                TrendStatCard("Workouts", "${filteredSessions.size}", Modifier.weight(1f))
                TrendStatCard("Sets", "${filteredSets.size}", Modifier.weight(1f))
                TrendStatCard("PRs", "$prCount", Modifier.weight(1f))
                TrendStatCard("Tonnage", "${WorkoutLogic.formatNum(totalTonnageDisp / 1000.0)}k $unit", Modifier.weight(1f))
            }
        }

        items(trendCards, key = { it.id }) { card ->
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    when (card.type) {
                        SharedTrendCardType.TRAINING -> {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("Training Consistency", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                    listOf("bar", "line", "heatmap").forEach { st ->
                                        FilterChip(
                                            selected = (card.chartStyle == st || (card.chartStyle == "auto" && st == "bar")),
                                            onClick = { controller.updateTrendCardStyle(card.id, st) },
                                            label = { Text(st.replaceFirstChar { it.uppercase() }) }
                                        )
                                    }
                                    IconButton(onClick = { controller.removeTrendCard(card.id) }) {
                                        Icon(Icons.Default.Delete, contentDescription = "Remove card")
                                    }
                                }
                            }
                            when (card.chartStyle) {
                                "line" -> SharedLineChart(weeklyCounts, MaterialTheme.colorScheme.primary)
                                "heatmap" -> SharedConsistencyHeatmap(sessionCountsByDate, today, MaterialTheme.colorScheme.primary)
                                else -> SharedBarChart(weeklyCounts, MaterialTheme.colorScheme.primary)
                            }
                        }

                        SharedTrendCardType.MUSCLE -> {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("Weekly Muscle Sets (7d)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                    listOf("bars", "radar", "donut").forEach { st ->
                                        FilterChip(
                                            selected = (card.chartStyle == st || (card.chartStyle == "auto" && st == "bars")),
                                            onClick = { controller.updateTrendCardStyle(card.id, st) },
                                            label = { Text(st.replaceFirstChar { it.uppercase() }) }
                                        )
                                    }
                                    IconButton(onClick = { controller.removeTrendCard(card.id) }) {
                                        Icon(Icons.Default.Delete, contentDescription = "Remove card")
                                    }
                                }
                            }
                            when (card.chartStyle) {
                                "radar" -> SharedRadarChart(muscleSets, MaterialTheme.colorScheme.primary)
                                "donut" -> SharedDonutChart(muscleSets)
                                else -> {
                                    if (muscleSets.isEmpty()) {
                                        Text("Complete sets this week to see muscle volume vs MEV/MAV/MRV.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    } else {
                                        muscleSets.take(8).forEach { (muscle, count) ->
                                            val ov = landmarkOverrides[muscle]
                                            val lm = baseLandmarks[muscle]
                                            val mev = ov?.mev ?: lm?.mev ?: 6
                                            val mrv = (ov?.mrv ?: lm?.mrv ?: 20).coerceAtLeast(1)
                                            val frac = (count / mrv.toDouble()).toFloat().coerceIn(0f, 1f)
                                            val barCol = when {
                                                count < mev -> AppColors.Warn
                                                count > mrv -> MaterialTheme.colorScheme.error
                                                else -> AppColors.Success
                                            }
                                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                                    Text(muscle.replace('_', ' ').replaceFirstChar { it.uppercase() }, style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.SemiBold)
                                                    Text("${WorkoutLogic.formatNum(count)} / $mrv sets (MEV $mev)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                                }
                                                LinearProgressIndicator(progress = { frac }, color = barCol, modifier = Modifier.fillMaxWidth().height(6.dp))
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        SharedTrendCardType.MEASUREMENT -> {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("Body Weight ($unit)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                    listOf("line", "bar").forEach { st ->
                                        FilterChip(
                                            selected = (card.chartStyle == st || (card.chartStyle == "auto" && st == "line")),
                                            onClick = { controller.updateTrendCardStyle(card.id, st) },
                                            label = { Text(st.replaceFirstChar { it.uppercase() }) }
                                        )
                                    }
                                    IconButton(onClick = { controller.removeTrendCard(card.id) }) {
                                        Icon(Icons.Default.Delete, contentDescription = "Remove card")
                                    }
                                }
                            }
                            val bwPoints = remember(bodyMetrics, cutoffDate, unit) {
                                bodyMetrics
                                    .filter { cutoffDate == null || it.date >= cutoffDate }
                                    .sortedBy { it.date }
                                    .map { bm ->
                                        SharedTrendPoint(bm.date.takeLast(5), WorkoutLogic.kgToDisplay(bm.weightKg, unit))
                                    }
                            }
                            if (card.chartStyle == "bar") {
                                SharedBarChart(bwPoints, MaterialTheme.colorScheme.primary, " $unit")
                            } else {
                                SharedLineChart(bwPoints, MaterialTheme.colorScheme.primary, " $unit")
                            }
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                OutlinedTextField(
                                    value = bwInput,
                                    onValueChange = { bwInput = it },
                                    placeholder = { Text("Log weight ($unit)") },
                                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                                    singleLine = true,
                                    modifier = Modifier.weight(1f)
                                )
                                Button(onClick = {
                                    bwInput.toDoubleOrNull()?.takeIf { it > 0 }?.let {
                                        controller.logBodyWeight(it)
                                        bwInput = ""
                                    }
                                }) { Text("Save") }
                            }
                        }

                        SharedTrendCardType.EXERCISE -> {
                            val exName = exMap[card.exerciseId]?.name ?: card.exerciseId
                            val points = remember(filteredSets, card.exerciseId, card.metric, unit) {
                                filteredSets
                                    .filter { it.exerciseId == card.exerciseId }
                                    .groupBy { it.date }
                                    .entries
                                    .sortedBy { it.key }
                                    .mapNotNull { (d, daySets) ->
                                        val valDisp = when (card.metric) {
                                            "weight" -> daySets.maxOfOrNull { WorkoutLogic.kgToDisplay(it.weightKg ?: 0.0, unit) }
                                            "volume" -> daySets.sumOf { WorkoutLogic.kgToDisplay(it.weightKg ?: 0.0, unit) * (it.reps ?: 0) }
                                            else -> daySets.maxOfOrNull { WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(it.weightKg ?: 0.0, it.reps ?: 0), unit) }
                                        } ?: return@mapNotNull null
                                        SharedTrendPoint(d.takeLast(5), valDisp)
                                    }
                            }
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(exName, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                    Text("Metric: ${card.metric.uppercase()}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                    listOf("line", "bar").forEach { st ->
                                        FilterChip(
                                            selected = (card.chartStyle == st || (card.chartStyle == "auto" && st == "line")),
                                            onClick = { controller.updateTrendCardStyle(card.id, st) },
                                            label = { Text(st.replaceFirstChar { it.uppercase() }) }
                                        )
                                    }
                                    IconButton(onClick = { controller.removeTrendCard(card.id) }) {
                                        Icon(Icons.Default.Delete, contentDescription = "Remove card")
                                    }
                                }
                            }
                            if (card.chartStyle == "bar") {
                                SharedBarChart(points, MaterialTheme.colorScheme.primary, " $unit")
                            } else {
                                SharedLineChart(points, MaterialTheme.colorScheme.primary, " $unit")
                            }
                        }
                    }
                }
            }
        }

        if (top1Rms.isNotEmpty()) {
            item {
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Top Estimated 1RMs", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        HorizontalDivider()
                        top1Rms.forEach { (name, valDisp) ->
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(name, style = MaterialTheme.typography.bodySmall, modifier = Modifier.weight(1f))
                                Text("${WorkoutLogic.formatNum(valDisp)} $unit", style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                            }
                        }
                    }
                }
            }
        }

        item { Spacer(Modifier.height(24.dp)) }
    }

    if (showAddCardSheet) {
        var cardType by remember { mutableStateOf(SharedTrendCardType.EXERCISE) }
        var exQuery by remember { mutableStateOf("") }
        var selectedExId by remember { mutableStateOf(allExercises.firstOrNull()?.id ?: "barbell-back-squat") }
        var metric by remember { mutableStateOf("e1rm") }
        ModalBottomSheet(onDismissRequest = { showAddCardSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("Add Trend Card", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf(
                        SharedTrendCardType.EXERCISE to "Exercise",
                        SharedTrendCardType.MUSCLE to "Muscle Volume",
                        SharedTrendCardType.TRAINING to "Consistency",
                        SharedTrendCardType.MEASUREMENT to "Body Weight"
                    ).forEach { (t, lbl) ->
                        FilterChip(selected = cardType == t, onClick = { cardType = t }, label = { Text(lbl) })
                    }
                }
                if (cardType == SharedTrendCardType.EXERCISE) {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("e1rm" to "Est 1RM", "weight" to "Max Weight", "volume" to "Volume").forEach { (m, lbl) ->
                            FilterChip(selected = metric == m, onClick = { metric = m }, label = { Text(lbl) })
                        }
                    }
                    OutlinedTextField(
                        value = exQuery,
                        onValueChange = { exQuery = it },
                        placeholder = { Text("Search exercise…") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    val matches = remember(allExercises, exQuery) {
                        val q = exQuery.trim().lowercase()
                        allExercises.filter { q.isEmpty() || it.name.lowercase().contains(q) }.take(15)
                    }
                    matches.forEach { ex ->
                        FilterChip(
                            selected = selectedExId == ex.id,
                            onClick = { selectedExId = ex.id },
                            label = { Text(ex.name) }
                        )
                    }
                }
                Button(
                    onClick = {
                        controller.addTrendCard(
                            type = cardType,
                            exerciseId = selectedExId,
                            metric = if (cardType == SharedTrendCardType.EXERCISE) metric else "auto"
                        )
                        showAddCardSheet = false
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Add Card") }
            }
        }
    }

    if (showPresetsSheet) {
        var presetName by remember { mutableStateOf("") }
        ModalBottomSheet(onDismissRequest = { showPresetsSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Trend Layouts & Presets", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                OutlinedButton(
                    onClick = {
                        controller.applyTrendPreset(
                            listOf(
                                SharedTrendCardConfig("p_tr", SharedTrendCardType.TRAINING, metric = "workouts", chartStyle = "heatmap"),
                                SharedTrendCardConfig("p_mu", SharedTrendCardType.MUSCLE, metric = "sets", chartStyle = "radar"),
                                SharedTrendCardConfig("p_bw", SharedTrendCardType.MEASUREMENT, metric = "weight", chartStyle = "line")
                            )
                        )
                        showPresetsSheet = false
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Overview (Heatmap + Radar + Weight)") }
                OutlinedButton(
                    onClick = {
                        controller.applyTrendPreset(
                            listOf(
                                SharedTrendCardConfig("p_sq", SharedTrendCardType.EXERCISE, exerciseId = "barbell-back-squat", metric = "e1rm"),
                                SharedTrendCardConfig("p_bp", SharedTrendCardType.EXERCISE, exerciseId = "barbell-bench-press", metric = "e1rm"),
                                SharedTrendCardConfig("p_dl", SharedTrendCardType.EXERCISE, exerciseId = "conventional-deadlift", metric = "e1rm")
                            )
                        )
                        showPresetsSheet = false
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Strength Big 3 (Squat / Bench / Deadlift)") }
                if (customPresets.isNotEmpty()) {
                    HorizontalDivider()
                    Text("Saved Presets", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
                    customPresets.forEach { cp ->
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            OutlinedButton(
                                onClick = {
                                    controller.applyTrendPreset(cp.cards)
                                    showPresetsSheet = false
                                },
                                modifier = Modifier.weight(1f)
                            ) { Text(cp.name) }
                            IconButton(onClick = { controller.deleteCustomTrendPreset(cp.id) }) {
                                Icon(Icons.Default.Delete, contentDescription = "Delete preset")
                            }
                        }
                    }
                }
                HorizontalDivider()
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = presetName,
                        onValueChange = { presetName = it },
                        placeholder = { Text("Save current layout as…") },
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    Button(onClick = {
                        if (presetName.isNotBlank()) {
                            controller.saveCustomTrendPreset(presetName)
                            presetName = ""
                        }
                    }) { Text("Save") }
                }
            }
        }
    }

    if (showLandmarksSheet) {
        val muscles = (baseLandmarks.keys + landmarkOverrides.keys).distinct().sorted()
        ModalBottomSheet(onDismissRequest = { showLandmarksSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Volume Landmarks (MEV / MRV)", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = controller::resetLandmarkOverrides) { Text("Reset") }
                }
                LazyColumn(modifier = Modifier.heightIn(max = 360.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(muscles) { m ->
                        val ov = landmarkOverrides[m]
                        val defLm = baseLandmarks[m]
                        val cur = ov ?: SharedMuscleLandmark(
                            mv = defLm?.mv ?: 4,
                            mev = defLm?.mev ?: 6,
                            mav = defLm?.mav ?: 14,
                            mrv = defLm?.mrv ?: 20
                        )
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(m.replace('_', ' ').replaceFirstChar { it.uppercase() }, fontWeight = FontWeight.SemiBold)
                                Text("MEV ${cur.mev} · MRV ${cur.mrv}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                OutlinedButton(onClick = { controller.saveLandmarkOverride(m, cur.copy(mrv = (cur.mrv - 2).coerceAtLeast(cur.mev + 2))) }) { Text("-2 MRV") }
                                OutlinedButton(onClick = { controller.saveLandmarkOverride(m, cur.copy(mrv = cur.mrv + 2)) }) { Text("+2 MRV") }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showMaxesSheet) {
        var maxQuery by remember { mutableStateOf("") }
        var maxExId by remember { mutableStateOf(allExercises.firstOrNull()?.id ?: "") }
        var maxValStr by remember { mutableStateOf("") }
        ModalBottomSheet(onDismissRequest = { showMaxesSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Known 1RM Maxes ($unit)", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                knownMaxes.forEach { km ->
                    val disp = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(km.valueLb * 0.45359237, unit))
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Text("${km.exerciseName}: $disp $unit", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
                        IconButton(onClick = { controller.deleteKnownMax(km.exerciseId) }) {
                            Icon(Icons.Default.Delete, contentDescription = "Delete max")
                        }
                    }
                }
                HorizontalDivider()
                OutlinedTextField(
                    value = maxQuery,
                    onValueChange = { maxQuery = it },
                    placeholder = { Text("Search exercise…") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                val exMatches = remember(allExercises, maxQuery) {
                    val q = maxQuery.trim().lowercase()
                    allExercises.filter { q.isEmpty() || it.name.lowercase().contains(q) }.take(8)
                }
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    exMatches.forEach { ex ->
                        FilterChip(selected = maxExId == ex.id, onClick = { maxExId = ex.id }, label = { Text(ex.name) })
                    }
                }
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = maxValStr,
                        onValueChange = { maxValStr = it },
                        placeholder = { Text("1RM ($unit)") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    Button(onClick = {
                        val v = maxValStr.toDoubleOrNull() ?: return@Button
                        val ex = exMap[maxExId] ?: return@Button
                        val lb = if (unit == "kg") v / 0.45359237 else v
                        controller.saveKnownMax(ex.id, ex.name, lb)
                        maxValStr = ""
                    }) { Text("Save") }
                }
            }
        }
    }
}

@Composable
private fun TrendStatCard(label: String, value: String, modifier: Modifier = Modifier) {
    Card(
        modifier = modifier,
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
    ) {
        Column(modifier = Modifier.padding(10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(value, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
            Text(label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
