package com.careycarroll.fitnesstrainer.ui.secondary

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
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.AlertDialog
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
import androidx.compose.ui.graphics.Color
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
    val addByChart by controller.trendAddByChart.collectAsState()

    var bwInput by remember { mutableStateOf("") }
    var showAddCardSheet by remember { mutableStateOf(false) }
    var showPresetsSheet by remember { mutableStateOf(false) }
    var showLandmarksSheet by remember { mutableStateOf(false) }
    var showMaxesSheet by remember { mutableStateOf(false) }
    var editingCard by remember { mutableStateOf<SharedTrendCardConfig?>(null) }
    var inspectingCard by remember { mutableStateOf<SharedTrendCardConfig?>(null) }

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

    val weeklyTonnage = remember(filteredSets, today, unit) {
        (7 downTo 0).map { weeksAgo ->
            val start = DateHelper.addDays(today, -(weeksAgo * 7 + 6))
            val end = DateHelper.addDays(today, -(weeksAgo * 7))
            val ton = filteredSets.filter { it.date in start..end }.sumOf { s ->
                WorkoutLogic.kgToDisplay(s.weightKg ?: 0.0, unit) * (s.reps ?: 0)
            }
            SharedTrendPoint(if (weeksAgo == 0) "Now" else "-${weeksAgo}w", ton)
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
            val w = WorkoutLogic.effectiveSetWeight("working", s.rir, hasParent = false)
            ex.primaryMuscles.forEach { m -> counts[m] = (counts[m] ?: 0.0) + w }
            ex.secondaryMuscles.forEach { m -> counts[m] = (counts[m] ?: 0.0) + 0.5 * w }
        }
        counts.entries.sortedByDescending { it.value }.map { it.key to it.value }
    }

    val weeklyVolRows = remember(muscleSets, landmarkOverrides, baseLandmarks) {
        muscleSets.map { (m, cnt) ->
            val ov = landmarkOverrides[m]
            val lm = baseLandmarks[m]
            val merged = ov ?: SharedMuscleLandmark(
                mv = lm?.mv ?: 4,
                mev = lm?.mev ?: 6,
                mav = lm?.mav ?: 14,
                mrv = lm?.mrv ?: 20
            )
            SharedMuscleVolumeRow(muscle = m, sets = cnt.toInt(), landmark = merged)
        }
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
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
                modifier = Modifier.fillMaxWidth().clickable { inspectingCard = card }
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    when (card.type) {
                        SharedTrendCardType.TRAINING -> {
                            val resolved = if (card.chartStyle == "auto") {
                                if (card.metric == "rep_ranges" || card.metric == "rir_zones") "donut" else "bar"
                            } else card.chartStyle
                            val titleText = when (card.metric) {
                                "tonnage" -> "Weekly Tonnage ($unit)"
                                "rep_ranges" -> "Rep Ranges Breakdown"
                                "rir_zones" -> "RIR Effort Zones"
                                "intensity_hist" -> "Intensity (% 1RM) Histogram"
                                else -> "Training Consistency"
                            }
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(titleText, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                    Text("Tap card to inspect · ${resolved.replaceFirstChar { it.uppercase() }}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                IconButton(onClick = { editingCard = card }) {
                                    Icon(Icons.Default.Edit, contentDescription = "Chart options")
                                }
                            }
                            if (card.metric == "intensity_hist" || resolved == "histogram") {
                                SharedIntensityHistogramChart(completedSets, cutoffDate)
                            } else if (resolved == "heatmap") {
                                SharedConsistencyHeatmap(sessionCountsByDate, today, MaterialTheme.colorScheme.primary)
                            } else if (card.metric == "rep_ranges" || card.metric == "rir_zones") {
                                val isRir = card.metric == "rir_zones"
                                val slices = remember(filteredSets, isRir) {
                                    if (isRir) {
                                        var h = 0; var m = 0; var l = 0
                                        filteredSets.forEach { s ->
                                            val r = s.rir ?: return@forEach
                                            when { r <= 1.0 -> h++; r <= 2.5 -> m++; else -> l++ }
                                        }
                                        listOf("RIR 0-1" to h.toDouble(), "RIR 2" to m.toDouble(), "RIR 3+" to l.toDouble()).filter { it.second > 0 }
                                    } else {
                                        var st = 0; var hy = 0; var en = 0
                                        filteredSets.forEach { s ->
                                            val r = s.reps ?: return@forEach
                                            when { r <= 5 -> st++; r <= 12 -> hy++; else -> en++ }
                                        }
                                        listOf("1-5 Str" to st.toDouble(), "6-12 Hyp" to hy.toDouble(), "13+ End" to en.toDouble()).filter { it.second > 0 }
                                    }
                                }
                                when (resolved) {
                                    "stacked" -> {
                                        val wkBuckets = remember(completedSets, isRir, cutoffDate) { weeklyZoneBuckets(completedSets, isRir, cutoffDate) }
                                        val lbls = if (isRir) listOf("RIR 0-1", "RIR 2", "RIR 3+") else listOf("1-5 Str", "6-12 Hyp", "13+ End")
                                        SharedStackedBarChart(wkBuckets, lbls, listOf(Color(0xFFEF4444), Color(0xFFF0B429), Color(0xFF2EAD6B)))
                                    }
                                    "waffle" -> SharedWaffleChart(slices)
                                    "lollipop" -> SharedLollipopChart(slices.map { SharedTrendPoint(it.first, it.second) })
                                    else -> SharedDonutChart(slices)
                                }
                            } else {
                                val pts = if (card.metric == "tonnage") weeklyTonnage else weeklyCounts
                                when (resolved) {
                                    "line" -> SharedLineChart(pts, MaterialTheme.colorScheme.primary)
                                    "area" -> SharedLineChart(pts, MaterialTheme.colorScheme.primary, fillArea = true)
                                    "lollipop" -> SharedLollipopChart(pts)
                                    else -> SharedBarChart(pts, MaterialTheme.colorScheme.primary)
                                }
                            }
                        }

                        SharedTrendCardType.MUSCLE -> {
                            val resolved = if (card.chartStyle == "auto") "bars" else card.chartStyle
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("Weekly Muscle Sets (7d)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                    Text("Tap card to inspect · ${resolved.replaceFirstChar { it.uppercase() }}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                IconButton(onClick = { editingCard = card }) {
                                    Icon(Icons.Default.Edit, contentDescription = "Chart options")
                                }
                            }
                            when (resolved) {
                                "rings" -> SharedMuscleRingsGrid(weeklyVolRows)
                                "radar" -> SharedRadarChart(muscleSets, MaterialTheme.colorScheme.primary)
                                "bullet" -> SharedBulletMuscleChart(weeklyVolRows)
                                "rose" -> SharedNightingaleRoseChart(weeklyVolRows)
                                "pareto" -> SharedParetoChart(muscleSets.map { formatMuscleShort(it.first) to it.second })
                                "donut" -> SharedDonutChart(muscleSets)
                                else -> {
                                    if (muscleSets.isEmpty()) {
                                        Text("Complete sets this week to see muscle volume vs MV/MEV/MAV/MRV.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    } else {
                                        muscleSets.take(8).forEach { (muscle, count) ->
                                            val ov = landmarkOverrides[muscle]
                                            val lm = baseLandmarks[muscle]
                                            val mv = ov?.mv ?: lm?.mv ?: 4
                                            val mev = ov?.mev ?: lm?.mev ?: 6
                                            val mav = ov?.mav ?: lm?.mav ?: 14
                                            val mrv = (ov?.mrv ?: lm?.mrv ?: 20).coerceAtLeast(1)
                                            val frac = (count / mrv.toDouble()).toFloat().coerceIn(0f, 1f)
                                            val barCol = when {
                                                count < mev -> AppColors.Warn
                                                count > mrv -> MaterialTheme.colorScheme.error
                                                else -> AppColors.Success
                                            }
                                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                                    Text(formatMuscleShort(muscle), style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.SemiBold)
                                                    Text("${WorkoutLogic.formatNum(count)} / $mrv sets (MV $mv · MEV $mev · MAV $mav)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                                }
                                                LinearProgressIndicator(progress = { frac }, color = barCol, modifier = Modifier.fillMaxWidth().height(6.dp))
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        SharedTrendCardType.MEASUREMENT -> {
                            val resolved = if (card.chartStyle == "auto") "line" else card.chartStyle
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("Body Weight ($unit)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                    Text("Tap card to inspect · ${resolved.replaceFirstChar { it.uppercase() }}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                IconButton(onClick = { editingCard = card }) {
                                    Icon(Icons.Default.Edit, contentDescription = "Chart options")
                                }
                            }
                            val bwPoints = remember(bodyMetrics, cutoffDate, unit) {
                                bodyMetrics
                                    .filter { cutoffDate == null || it.date >= cutoffDate }
                                    .sortedBy { it.date }
                                    .map { bm -> SharedTrendPoint(bm.date, WorkoutLogic.kgToDisplay(bm.weightKg, unit)) }
                            }
                            when (resolved) {
                                "bar" -> SharedBarChart(bwPoints, MaterialTheme.colorScheme.primary, " $unit")
                                "area" -> SharedLineChart(bwPoints, MaterialTheme.colorScheme.primary, " $unit", fillArea = true)
                                else -> SharedLineChart(bwPoints, MaterialTheme.colorScheme.primary, " $unit")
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
                            val resolved = if (card.chartStyle == "auto") "line" else card.chartStyle
                            val points = remember(completedSets, card.exerciseId, card.metric, unit, cutoffDate) {
                                exerciseSeries(completedSets, card.exerciseId, card.metric, unit, cutoffDate)
                            }
                            val overlayMetric = card.overlayMetric?.takeIf { it != card.metric }
                            val overlayPoints = remember(completedSets, card.exerciseId, overlayMetric, unit, cutoffDate) {
                                if (overlayMetric != null) exerciseSeries(completedSets, card.exerciseId, overlayMetric, unit, cutoffDate) else emptyList()
                            }
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(exName, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                                    val sub = exerciseMetricLabel(card.metric, unit) +
                                        (overlayMetric?.let { " + ${exerciseMetricLabel(it, unit)}" } ?: "") +
                                        " · ${resolved.replaceFirstChar { it.uppercase() }}"
                                    Text(sub, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                IconButton(onClick = { editingCard = card }) {
                                    Icon(Icons.Default.Edit, contentDescription = "Chart options")
                                }
                            }
                            when (resolved) {
                                "sparklines" -> SharedSparklineTableChart(completedSets, exMap, unit, cutoffDate)
                                "dumbbell" -> SharedDumbbellSlopeChart(completedSets, exMap, unit, cutoffDate)
                                "combo" -> {
                                    val barMetric = overlayMetric ?: if (card.metric == "volume") "e1rm" else "volume"
                                    val barPts = remember(completedSets, card.exerciseId, barMetric, unit, cutoffDate) {
                                        exerciseSeries(completedSets, card.exerciseId, barMetric, unit, cutoffDate)
                                    }
                                    SharedComboTrendChart(points, barPts, exerciseMetricLabel(card.metric, unit), exerciseMetricLabel(barMetric, unit))
                                }
                                "waterfall" -> SharedWaterfallChart(points)
                                "box" -> SharedBoxRangeChart(completedSets, card.exerciseId, card.metric, unit, cutoffDate)
                                "bubble" -> SharedBubbleTrendChart(completedSets, card.exerciseId, unit, cutoffDate)
                                "corr_matrix" -> SharedCorrelationMatrixChart(completedSets, card.exerciseId, unit, cutoffDate)
                                "lollipop" -> SharedLollipopChart(points)
                                "scatter" -> {
                                    val xMetric = overlayMetric ?: if (card.metric == "reps") "best_weight" else "reps"
                                    val xPts = remember(completedSets, card.exerciseId, xMetric, unit, cutoffDate) {
                                        exerciseSeries(completedSets, card.exerciseId, xMetric, unit, cutoffDate).associate { it.label to it.value }
                                    }
                                    val pairs = remember(points, xPts) { points.mapNotNull { pt -> xPts[pt.label]?.let { x -> x to pt.value } } }
                                    SharedScatterChart(pairs, exerciseMetricLabel(xMetric, unit), exerciseMetricLabel(card.metric, unit), MaterialTheme.colorScheme.primary)
                                }
                                "bar" -> SharedBarChart(points, MaterialTheme.colorScheme.primary, " $unit")
                                "area" -> SharedLineChart(
                                    points, MaterialTheme.colorScheme.primary, " $unit",
                                    fillArea = true, overlayPoints = overlayPoints,
                                    primaryLabel = exerciseMetricLabel(card.metric, unit),
                                    overlayLabel = overlayMetric?.let { exerciseMetricLabel(it, unit) }
                                )
                                else -> SharedLineChart(
                                    points, MaterialTheme.colorScheme.primary, " $unit",
                                    fillArea = false, overlayPoints = overlayPoints,
                                    primaryLabel = exerciseMetricLabel(card.metric, unit),
                                    overlayLabel = overlayMetric?.let { exerciseMetricLabel(it, unit) }
                                )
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
        val setCountByEx = remember(completedSets) { completedSets.groupingBy { it.exerciseId }.eachCount() }
        val sessionCountByEx = remember(completedSets) {
            completedSets.groupBy { it.exerciseId }.mapValues { (_, list) -> list.map { it.date }.distinct().size }
        }
        val sortedCandidates = remember(allExercises, setCountByEx) {
            val knownIds = allExercises.map { it.id }.toSet()
            val extra = setCountByEx.keys.filter { it !in knownIds }.map { id -> id to id }
            (allExercises.map { it.id to it.name } + extra).sortedWith(
                compareByDescending<Pair<String, String>> { setCountByEx[it.first] ?: 0 }
                    .thenBy { it.second.lowercase() }
            )
        }
        var cardType by remember { mutableStateOf(SharedTrendCardType.EXERCISE) }
        var exQuery by remember { mutableStateOf("") }
        var selectedExId by remember { mutableStateOf(sortedCandidates.firstOrNull()?.first ?: "barbell-back-squat") }
        var metric by remember { mutableStateOf("e1rm") }
        var chartStyle by remember { mutableStateOf("auto") }
        ModalBottomSheet(onDismissRequest = { showAddCardSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Add Trend Card", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        FilterChip(selected = !addByChart, onClick = { controller.setTrendAddByChart(false) }, label = { Text("By Data") })
                        FilterChip(selected = addByChart, onClick = { controller.setTrendAddByChart(true) }, label = { Text("By Chart") })
                    }
                }
                if (addByChart) {
                    Text("Pick Visualization", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    val chartCatalog = listOf(
                        Triple("line", SharedTrendCardType.EXERCISE, "Line (e1RM)"),
                        Triple("area", SharedTrendCardType.EXERCISE, "Area Trend"),
                        Triple("combo", SharedTrendCardType.EXERCISE, "Combo (Line + Bars)"),
                        Triple("scatter", SharedTrendCardType.EXERCISE, "Scatter Correlation"),
                        Triple("waterfall", SharedTrendCardType.EXERCISE, "Waterfall Deltas"),
                        Triple("box", SharedTrendCardType.EXERCISE, "Box Range"),
                        Triple("bubble", SharedTrendCardType.EXERCISE, "Bubble Volume"),
                        Triple("corr_matrix", SharedTrendCardType.EXERCISE, "Correlation Matrix"),
                        Triple("lollipop", SharedTrendCardType.EXERCISE, "Lollipop"),
                        Triple("sparklines", SharedTrendCardType.EXERCISE, "Sparklines Table"),
                        Triple("dumbbell", SharedTrendCardType.EXERCISE, "Dumbbell Slope"),
                        Triple("radar", SharedTrendCardType.MUSCLE, "Muscle Radar"),
                        Triple("bullet", SharedTrendCardType.MUSCLE, "Muscle Bullet"),
                        Triple("rose", SharedTrendCardType.MUSCLE, "Nightingale Rose"),
                        Triple("pareto", SharedTrendCardType.MUSCLE, "Muscle Pareto"),
                        Triple("rings", SharedTrendCardType.MUSCLE, "Muscle Rings"),
                        Triple("heatmap", SharedTrendCardType.TRAINING, "Activity Heatmap"),
                        Triple("histogram", SharedTrendCardType.TRAINING, "Intensity Histogram"),
                        Triple("waffle", SharedTrendCardType.TRAINING, "Rep Zone Waffle"),
                        Triple("stacked", SharedTrendCardType.TRAINING, "Stacked Zones"),
                        Triple("donut", SharedTrendCardType.TRAINING, "Zone Donut")
                    )
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        chartCatalog.forEach { (st, tp, lbl) ->
                            FilterChip(
                                selected = chartStyle == st && cardType == tp,
                                onClick = {
                                    chartStyle = st
                                    cardType = tp
                                    if (st in setOf("waffle", "stacked", "donut")) metric = "rep_ranges"
                                    else if (st == "histogram") metric = "intensity_hist"
                                },
                                label = { Text(lbl) }
                            )
                        }
                    }
                } else {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf(
                            SharedTrendCardType.EXERCISE to "Exercise",
                            SharedTrendCardType.MUSCLE to "Muscle Volume",
                            SharedTrendCardType.TRAINING to "Consistency / Zones",
                            SharedTrendCardType.MEASUREMENT to "Body Weight"
                        ).forEach { (t, lbl) ->
                            FilterChip(selected = cardType == t, onClick = { cardType = t }, label = { Text(lbl) })
                        }
                    }
                }
                if (cardType == SharedTrendCardType.EXERCISE) {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("e1rm" to "Est 1RM", "best_weight" to "Best Weight", "volume" to "Volume", "reps" to "Reps", "rir" to "RIR").forEach { (m, lbl) ->
                            FilterChip(selected = metric == m, onClick = { metric = m }, label = { Text(lbl) })
                        }
                    }
                    OutlinedTextField(value = exQuery, onValueChange = { exQuery = it }, placeholder = { Text("Search exercise…") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    val matches = remember(sortedCandidates, exQuery) {
                        val q = exQuery.trim().lowercase()
                        sortedCandidates.filter { q.isEmpty() || it.second.lowercase().contains(q) }.take(20)
                    }
                    matches.forEach { (id, name) ->
                        val sc = setCountByEx[id] ?: 0
                        val dc = sessionCountByEx[id] ?: 0
                        FilterChip(
                            selected = selectedExId == id,
                            onClick = { selectedExId = id },
                            label = { Text(if (sc > 0) "$name ($dc d · $sc sets)" else "$name (0)") }
                        )
                    }
                } else if (cardType == SharedTrendCardType.TRAINING && !addByChart) {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("workouts" to "Workouts", "tonnage" to "Tonnage", "rep_ranges" to "Rep Ranges", "rir_zones" to "RIR Zones", "intensity_hist" to "Intensity %").forEach { (m, lbl) ->
                            FilterChip(selected = metric == m, onClick = { metric = m }, label = { Text(lbl) })
                        }
                    }
                }
                Button(
                    onClick = {
                        controller.addTrendCard(
                            type = cardType,
                            exerciseId = selectedExId,
                            metric = if (cardType == SharedTrendCardType.EXERCISE || cardType == SharedTrendCardType.TRAINING) metric else "auto",
                            chartStyle = chartStyle
                        )
                        showAddCardSheet = false
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Add Card") }
            }
        }
    }

    editingCard?.let { cur ->
        val styles = when (cur.type) {
            SharedTrendCardType.EXERCISE -> listOf("auto", "line", "area", "bar", "lollipop", "waterfall", "combo", "scatter", "box", "bubble", "corr_matrix", "sparklines", "dumbbell")
            SharedTrendCardType.MUSCLE -> listOf("auto", "bars", "rings", "radar", "bullet", "rose", "pareto", "donut")
            SharedTrendCardType.TRAINING -> listOf("auto", "bar", "line", "area", "lollipop", "heatmap", "donut", "waffle", "stacked", "histogram")
            SharedTrendCardType.MEASUREMENT -> listOf("auto", "line", "area", "bar")
        }
        ModalBottomSheet(onDismissRequest = { editingCard = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Chart Options", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    TextButton(onClick = { editingCard = null }) { Text("Done") }
                }
                if (cur.type == SharedTrendCardType.EXERCISE) {
                    Text("Primary Metric", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("e1rm" to "Est 1RM", "best_weight" to "Best Weight", "volume" to "Volume", "reps" to "Reps", "rir" to "RIR").forEach { (m, lbl) ->
                            FilterChip(
                                selected = cur.metric == m,
                                onClick = {
                                    controller.updateTrendCard(cur.id) { it.copy(metric = m, overlayMetric = if (it.overlayMetric == m) null else it.overlayMetric) }
                                    editingCard = cur.copy(metric = m)
                                },
                                label = { Text(lbl) }
                            )
                        }
                    }
                    Text("Overlay Correlation Metric", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        FilterChip(
                            selected = cur.overlayMetric == null,
                            onClick = {
                                controller.updateTrendCard(cur.id) { it.copy(overlayMetric = null) }
                                editingCard = cur.copy(overlayMetric = null)
                            },
                            label = { Text("None") }
                        )
                        listOf("e1rm" to "Est 1RM", "best_weight" to "Best Weight", "volume" to "Volume", "reps" to "Reps", "rir" to "RIR")
                            .filter { it.first != cur.metric }
                            .forEach { (m, lbl) ->
                                FilterChip(
                                    selected = cur.overlayMetric == m,
                                    onClick = {
                                        controller.updateTrendCard(cur.id) { it.copy(overlayMetric = m) }
                                        editingCard = cur.copy(overlayMetric = m)
                                    },
                                    label = { Text(lbl) }
                                )
                            }
                    }
                } else if (cur.type == SharedTrendCardType.TRAINING) {
                    Text("Metric", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("workouts" to "Workouts", "tonnage" to "Tonnage", "rep_ranges" to "Rep Ranges", "rir_zones" to "RIR Zones", "intensity_hist" to "Intensity %").forEach { (m, lbl) ->
                            FilterChip(
                                selected = cur.metric == m,
                                onClick = {
                                    controller.updateTrendCard(cur.id) { it.copy(metric = m) }
                                    editingCard = cur.copy(metric = m)
                                },
                                label = { Text(lbl) }
                            )
                        }
                    }
                }
                Text("Chart Style", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    styles.forEach { st ->
                        FilterChip(
                            selected = cur.chartStyle == st,
                            onClick = {
                                controller.updateTrendCardStyle(cur.id, st)
                                editingCard = cur.copy(chartStyle = st)
                            },
                            label = { Text(st.replace('_', ' ').replaceFirstChar { it.uppercase() }) }
                        )
                    }
                }
                OutlinedButton(
                    onClick = {
                        controller.removeTrendCard(cur.id)
                        editingCard = null
                    },
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.error),
                    modifier = Modifier.fillMaxWidth()
                ) { Text("Remove Chart", color = MaterialTheme.colorScheme.error) }
            }
        }
    }

    inspectingCard?.let { card ->
        val title = when (card.type) {
            SharedTrendCardType.EXERCISE -> exMap[card.exerciseId]?.name ?: card.exerciseId
            SharedTrendCardType.MUSCLE -> "Weekly Muscle Volume (7d)"
            SharedTrendCardType.TRAINING -> "Training Breakdown"
            SharedTrendCardType.MEASUREMENT -> "Body Weight ($unit)"
        }
        val rows: List<Pair<String, String>> = remember(card, completedSets, filteredSessions, bodyMetrics, muscleSets, cutoffDate, unit) {
            when (card.type) {
                SharedTrendCardType.EXERCISE -> {
                    val prim = exerciseSeries(completedSets, card.exerciseId, card.metric, unit, cutoffDate)
                    val ov = card.overlayMetric?.takeIf { it != card.metric }?.let { om ->
                        exerciseSeries(completedSets, card.exerciseId, om, unit, cutoffDate).associate { it.label to it.value }
                    }.orEmpty()
                    prim.reversed().map { pt ->
                        val ovTxt = ov[pt.label]?.let { " · ${WorkoutLogic.formatNum(it)}" } ?: ""
                        pt.label to "${WorkoutLogic.formatNum(pt.value)}$ovTxt"
                    }
                }
                SharedTrendCardType.MUSCLE -> muscleSets.map { (m, c) -> formatMuscleShort(m) to "${WorkoutLogic.formatNum(c)} sets" }
                SharedTrendCardType.MEASUREMENT -> bodyMetrics.filter { cutoffDate == null || it.date >= cutoffDate }.sortedByDescending { it.date }.map { it.date to "${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(it.weightKg, unit))} $unit" }
                SharedTrendCardType.TRAINING -> weeklyCounts.reversed().map { it.label to "${it.value.toInt()} workouts" }
            }
        }
        AlertDialog(
            onDismissRequest = { inspectingCard = null },
            title = { Text(title) },
            text = {
                if (rows.isEmpty()) {
                    Text("No data points in this timeframe.")
                } else {
                    LazyColumn(modifier = Modifier.heightIn(max = 320.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        items(rows) { (lbl, valTxt) ->
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(lbl, style = MaterialTheme.typography.bodySmall)
                                Text(valTxt, style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { inspectingCard = null }) { Text("Close") } }
        )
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
                    OutlinedTextField(value = presetName, onValueChange = { presetName = it }, placeholder = { Text("Save current layout as…") }, singleLine = true, modifier = Modifier.weight(1f))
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
        ModalBottomSheet(onDismissRequest = { showLandmarksSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Volume Landmarks", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Row {
                        TextButton(onClick = controller::resetLandmarkOverrides) { Text("Reset All") }
                        TextButton(onClick = { showLandmarksSheet = false }) { Text("Done") }
                    }
                }
                VolumeLandmarksEditorCard(controller = controller)
            }
        }
    }

    if (showMaxesSheet) {
        var maxQuery by remember { mutableStateOf("") }
        var maxExId by remember { mutableStateOf(allExercises.firstOrNull()?.id ?: "") }
        var maxValStr by remember { mutableStateOf("") }
        var maxRepsStr by remember { mutableStateOf("1") }
        ModalBottomSheet(onDismissRequest = { showMaxesSheet = false }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp).padding(bottom = 28.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Known Rep Maxes ($unit)", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                knownMaxes.forEach { km ->
                    val disp = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(km.valueLb * 0.45359237, unit))
                    val rmTag = "${km.atReps}RM"
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Text("${km.exerciseName}: $disp $unit ($rmTag)", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
                        IconButton(onClick = { controller.deleteKnownMax(km.exerciseId) }) {
                            Icon(Icons.Default.Delete, contentDescription = "Delete max")
                        }
                    }
                }
                HorizontalDivider()
                OutlinedTextField(value = maxQuery, onValueChange = { maxQuery = it }, placeholder = { Text("Search exercise…") }, singleLine = true, modifier = Modifier.fillMaxWidth())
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
                    OutlinedTextField(value = maxValStr, onValueChange = { maxValStr = it }, placeholder = { Text("Weight ($unit)") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal), singleLine = true, modifier = Modifier.weight(1.2f))
                    OutlinedTextField(value = maxRepsStr, onValueChange = { maxRepsStr = it.filter { ch -> ch.isDigit() } }, placeholder = { Text("RM") }, label = { Text("Reps") }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true, modifier = Modifier.weight(0.7f))
                    Button(onClick = {
                        val v = maxValStr.toDoubleOrNull() ?: return@Button
                        val ex = exMap[maxExId] ?: return@Button
                        val lb = if (unit == "kg") v / 0.45359237 else v
                        val atReps = maxRepsStr.toIntOrNull()?.coerceAtLeast(1) ?: 1
                        controller.saveKnownMax(ex.id, ex.name, lb, atReps)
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
