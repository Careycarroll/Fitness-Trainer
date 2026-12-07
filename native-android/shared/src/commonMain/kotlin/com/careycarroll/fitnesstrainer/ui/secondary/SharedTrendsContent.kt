package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.domain.todayIsoDate
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import com.careycarroll.fitnesstrainer.ui.theme.AppColors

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
    var bwInput by remember { mutableStateOf("") }

    val exMap = remember(defs) { defs?.exercises?.associateBy { it.id } ?: emptyMap() }
    val landmarks = remember(defs) { defs?.landmarks ?: emptyMap() }
    val today = remember { todayIsoDate() }

    val completedSessionsCount = remember(sessions) { sessions.count { it.status == "completed" } }
    val prCount = remember(completedSets) { completedSets.count { it.isPr == 1 } }
    val totalTonnageDisp = remember(completedSets, unit) {
        completedSets.sumOf { s ->
            val wt = WorkoutLogic.kgToDisplay(s.weightKg ?: 0.0, unit)
            wt * (s.reps ?: 0)
        }
    }

    val weeklyCounts = remember(sessions, today) {
        val completedDates = sessions.filter { it.status == "completed" }.map { it.date }
        (5 downTo 0).map { weeksAgo ->
            val start = DateHelper.addDays(today, -(weeksAgo * 7 + 6))
            val end = DateHelper.addDays(today, -(weeksAgo * 7))
            val cnt = completedDates.count { it in start..end }
            "W-${weeksAgo}" to cnt
        }
    }

    val muscleSets = remember(completedSets, exMap, today) {
        val cutoff = DateHelper.addDays(today, -6)
        val counts = mutableMapOf<String, Double>()
        completedSets.filter { it.date >= cutoff }.forEach { s ->
            val ex = exMap[s.exerciseId] ?: return@forEach
            ex.primaryMuscles.forEach { m -> counts[m] = (counts[m] ?: 0.0) + 1.0 }
            ex.secondaryMuscles.forEach { m -> counts[m] = (counts[m] ?: 0.0) + 0.5 }
        }
        counts.entries.sortedByDescending { it.value }.take(10)
    }

    val top1Rms = remember(completedSets, exMap, unit) {
        val best = mutableMapOf<String, Double>()
        completedSets.forEach { s ->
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
            Row(modifier = Modifier.fillMaxWidth().padding(top = 4.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                TrendStatCard("Workouts", "$completedSessionsCount", Modifier.weight(1f))
                TrendStatCard("Sets", "${completedSets.size}", Modifier.weight(1f))
                TrendStatCard("PRs", "$prCount", Modifier.weight(1f))
            }
        }

        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("Weekly Completed Workouts (6 wks)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        Text(
                            "${WorkoutLogic.formatNum(totalTonnageDisp)} $unit",
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.primary
                        )
                    }
                    val maxBar = (weeklyCounts.maxOfOrNull { it.second } ?: 1).coerceAtLeast(1)
                    val barColor = MaterialTheme.colorScheme.primary
                    Canvas(modifier = Modifier.fillMaxWidth().height(110.dp)) {
                        val barW = size.width / (weeklyCounts.size * 1.7f)
                        val gap = (size.width - barW * weeklyCounts.size) / (weeklyCounts.size + 1)
                        weeklyCounts.forEachIndexed { idx, (_, cnt) ->
                            val h = (cnt.toFloat() / maxBar.toFloat()) * (size.height - 12f)
                            val x = gap + idx * (barW + gap)
                            val y = size.height - h
                            drawRoundRect(
                                color = if (cnt > 0) barColor else barColor.copy(alpha = 0.2f),
                                topLeft = Offset(x, y.coerceAtMost(size.height - 6f)),
                                size = Size(barW, h.coerceAtLeast(6f)),
                                cornerRadius = CornerRadius(8f, 8f)
                            )
                        }
                    }
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceAround) {
                        weeklyCounts.forEach { (lbl, cnt) ->
                            Text("$lbl ($cnt)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            }
        }

        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("7-Day Muscle Volume vs MRV", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    if (muscleSets.isEmpty()) {
                        Text("Complete sets in a workout to see muscle volume trends.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    } else {
                        muscleSets.forEach { (muscle, total) ->
                            val mrv = landmarks[muscle]?.mrv?.toFloat() ?: 20f
                            val progress = (total.toFloat() / mrv).coerceIn(0f, 1f)
                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text(muscle.replace('_', ' '), style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.SemiBold)
                                    Text("${WorkoutLogic.formatNum(total)} / ${mrv.toInt()} sets", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                LinearProgressIndicator(
                                    progress = { progress },
                                    color = if (total > mrv) AppColors.Error else MaterialTheme.colorScheme.primary,
                                    modifier = Modifier.fillMaxWidth().height(6.dp)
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
                        Text("Estimated 1RM Leaderboard", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                        top1Rms.forEach { (name, est) ->
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(name, style = MaterialTheme.typography.bodySmall, modifier = Modifier.weight(1f))
                                Text("${WorkoutLogic.formatNum(est)} $unit", style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
                            }
                        }
                    }
                }
            }
        }

        item {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Body Weight Tracker", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(
                            value = bwInput,
                            onValueChange = { bwInput = it },
                            label = { Text("Weight ($unit)") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        Button(
                            onClick = {
                                bwInput.toDoubleOrNull()?.takeIf { it > 0 }?.let {
                                    controller.logBodyWeight(it)
                                    bwInput = ""
                                }
                            }
                        ) { Text("Log") }
                    }
                    bodyMetrics.take(5).forEach { m ->
                        val disp = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(m.weightKg, unit))
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text(m.date, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Text("$disp $unit", style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }
        }

        item { Spacer(Modifier.height(24.dp)) }
    }
}

@Composable
private fun TrendStatCard(label: String, value: String, modifier: Modifier = Modifier) {
    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        shape = RoundedCornerShape(12.dp),
        modifier = modifier
    ) {
        Column(modifier = Modifier.padding(12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(value, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.ExtraBold, color = MaterialTheme.colorScheme.primary)
            Text(label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
