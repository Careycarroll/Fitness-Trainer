package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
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
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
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
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic

@Composable
fun TrendsScreen(
    vm: SecondaryViewModel,
    modifier: Modifier = Modifier
) {
    val weeklyVol by vm.weeklyVolume.collectAsStateWithLifecycle()
    val topLifts by vm.topLifts.collectAsStateWithLifecycle()
    val bodyMetrics by vm.bodyMetrics.collectAsStateWithLifecycle()
    val unit by vm.unit.collectAsStateWithLifecycle()

    var bwText by remember { mutableStateOf("") }

    LazyColumn(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item(key = "bw_card") {
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("⚖️ Body Weight", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(
                            value = bwText,
                            onValueChange = { bwText = it },
                            label = { Text("Weight ($unit)") },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        Button(onClick = {
                            bwText.toDoubleOrNull()?.let {
                                vm.logBodyWeight(it)
                                bwText = ""
                            }
                        }) { Text("Log") }
                    }
                    bodyMetrics.take(3).forEach { bm ->
                        val disp = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(bm.weightKg, unit))
                        Text("${bm.date}: $disp $unit", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
        }

        item(key = "vol_header") {
            Text("7-Day Muscle Volume (vs. MEV–MRV)", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
        }

        items(weeklyVol, key = { it.muscle }) { row ->
            val pct = (row.sets.toFloat() / row.landmark.mrv.coerceAtLeast(1)).coerceIn(0f, 1f)
            val barColor = when {
                row.sets > row.landmark.mrv -> Color(0xFFEF4444)
                row.sets >= row.landmark.mav -> Color(0xFFEAB308)
                row.sets >= row.landmark.mev -> Color(0xFF22C55E)
                else -> Color(0xFF64748B)
            }
            Card(
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
            ) {
                Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text(row.muscle.replaceFirstChar { it.uppercase() }, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                        Text("${row.sets} / ${row.landmark.mav}–${row.landmark.mrv} sets", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(8.dp)
                            .clip(RoundedCornerShape(999.dp))
                            .background(MaterialTheme.colorScheme.outline)
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth(pct)
                                .fillMaxHeight()
                                .clip(RoundedCornerShape(999.dp))
                                .background(barColor)
                        )
                    }
                }
            }
        }

        item(key = "lifts_header") {
            Text("🏆 Top Estimated 1RMs", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
        }

        if (topLifts.isEmpty()) {
            item(key = "no_lifts") {
                Text("Complete strength sets to track estimated 1RMs.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        } else {
            items(topLifts, key = { it.exerciseId }) { lift ->
                val e1rm = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(lift.bestEst1RmKg, unit))
                val bestW = WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(lift.bestWeightKg, unit))
                Card(
                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(10.dp),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text(lift.exerciseName, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                        Text("~$e1rm $unit (max $bestW)", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.primary)
                    }
                }
            }
        }

        item { Spacer(modifier = Modifier.height(24.dp)) }
    }
}
