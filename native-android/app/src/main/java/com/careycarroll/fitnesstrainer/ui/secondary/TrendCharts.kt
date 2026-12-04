package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.careycarroll.fitnesstrainer.data.db.BodyMetricEntity
import com.careycarroll.fitnesstrainer.data.db.CompletedSetSummary
import com.careycarroll.fitnesstrainer.data.db.ExerciseEntity
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

internal fun formatMuscleShort(tok: String): String =
    tok.replace('_', ' ').split(' ').joinToString(" ") { w -> w.replaceFirstChar { it.uppercase() } }

@Composable
internal fun BulletMuscleChart(weeklyVol: List<MuscleVolumeRow>) {
    val primary = MaterialTheme.colorScheme.primary
    val surfaceVar = MaterialTheme.colorScheme.surfaceVariant
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        weeklyVol.take(10).forEach { row ->
            val maxAxis = (row.landmark.mrv * 1.15f).coerceAtLeast(10f)
            val barColor = when {
                row.sets > row.landmark.mrv -> Color(0xFFEF4444)
                row.sets >= row.landmark.mav -> Color(0xFF22C55E)
                row.sets >= row.landmark.mev -> primary
                else -> Color(0xFF38BDF8)
            }
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text(
                    formatMuscleShort(row.muscle),
                    style = MaterialTheme.typography.labelSmall,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.width(82.dp)
                )
                Canvas(
                    modifier = Modifier
                        .weight(1f)
                        .height(16.dp)
                ) {
                    val mrvX = (row.landmark.mrv / maxAxis) * size.width
                    val mavX = (row.landmark.mav / maxAxis) * size.width
                    val mevX = (row.landmark.mev / maxAxis) * size.width
                    val valX = ((row.sets.toFloat() / maxAxis) * size.width).coerceAtMost(size.width)

                    // Background MV..MRV zones
                    drawRoundRect(surfaceVar, Offset.Zero, size, CornerRadius(4.dp.toPx(), 4.dp.toPx()))
                    drawRect(Color(0xFF22C55E).copy(alpha = 0.18f), Offset(mevX, 0f), Size((mavX - mevX).coerceAtLeast(0f), size.height))
                    drawRect(Color(0xFFEAB308).copy(alpha = 0.16f), Offset(mavX, 0f), Size((mrvX - mavX).coerceAtLeast(0f), size.height))

                    // Actual bar
                    if (valX > 0f) {
                        drawRoundRect(
                            color = barColor,
                            topLeft = Offset(0f, size.height * 0.22f),
                            size = Size(valX, size.height * 0.56f),
                            cornerRadius = CornerRadius(3.dp.toPx(), 3.dp.toPx())
                        )
                    }
                    // MAV target tick
                    drawLine(Color.White.copy(alpha = 0.85f), Offset(mavX, 1f), Offset(mavX, size.height - 1f), strokeWidth = 2.dp.toPx())
                }
                Text(
                    "${row.sets}/${row.landmark.mav}",
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.width(38.dp)
                )
            }
        }
        Text(
            "Shaded: MEV–MAV (green), MAV–MRV (amber) · Tick = MAV target",
            style = MaterialTheme.typography.labelSmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun NightingaleRoseChart(weeklyVol: List<MuscleVolumeRow>) {
    val slices = remember(weeklyVol) { weeklyVol.sortedByDescending { it.sets }.take(8) }
    if (slices.isEmpty()) return
    val primary = MaterialTheme.colorScheme.primary
    val gridColor = MaterialTheme.colorScheme.outline

    Column(verticalArrangement = Arrangement.spacedBy(8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Canvas(modifier = Modifier.size(170.dp).padding(6.dp)) {
            val cx = size.width / 2f
            val cy = size.height / 2f
            val rMax = size.minDimension / 2f
            drawCircle(gridColor.copy(alpha = 0.35f), radius = rMax * 0.5f, style = Stroke(1.dp.toPx()))
            drawCircle(gridColor.copy(alpha = 0.45f), radius = rMax, style = Stroke(1.dp.toPx()))

            val sweep = 360f / slices.size
            slices.forEachIndexed { idx, row ->
                val ratio = (row.sets.toFloat() / row.landmark.mav.coerceAtLeast(1)).coerceIn(0.08f, 1.1f)
                val r = rMax * (ratio / 1.1f)
                val col = when {
                    row.sets > row.landmark.mrv -> Color(0xFFEF4444)
                    row.sets >= row.landmark.mav -> Color(0xFF22C55E)
                    row.sets >= row.landmark.mev -> primary
                    else -> Color(0xFF38BDF8)
                }
                drawArc(
                    color = col.copy(alpha = 0.78f),
                    startAngle = -90f + idx * sweep,
                    sweepAngle = sweep - 2f,
                    useCenter = true,
                    topLeft = Offset(cx - r, cy - r),
                    size = Size(r * 2f, r * 2f)
                )
            }
        }
        FlowRow(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            slices.forEach { row ->
                Text(
                    "${formatMuscleShort(row.muscle)}: ${row.sets}/${row.landmark.mav}",
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}

@Composable
internal fun ParetoChart(items: List<Pair<String, Double>>) {
    val sorted = remember(items) { items.filter { it.second > 0.0 }.sortedByDescending { it.second }.take(8) }
    if (sorted.isEmpty()) {
        Text("No non-zero data for Pareto view.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val total = sorted.sumOf { it.second }.takeIf { it > 0.0 } ?: 1.0
    val maxVal = sorted.first().second.takeIf { it > 0.0 } ?: 1.0
    val barColor = MaterialTheme.colorScheme.primary
    val lineColor = Color(0xFFF0B429)
    val gridColor = MaterialTheme.colorScheme.outline

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(110.dp).padding(vertical = 4.dp)) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            val slotW = size.width / sorted.size
            val barW = (slotW * 0.55f).coerceAtMost(28.dp.toPx())
            var cum = 0.0
            val cumPts = mutableListOf<Offset>()
            sorted.forEachIndexed { idx, (_, v) ->
                val h = ((v / maxVal).toFloat() * size.height).coerceAtLeast(3.dp.toPx())
                val left = idx * slotW + (slotW - barW) / 2f
                drawRoundRect(barColor, Offset(left, size.height - h), Size(barW, h), CornerRadius(3.dp.toPx(), 3.dp.toPx()))
                cum += v
                val cy = size.height - ((cum / total).toFloat() * size.height)
                cumPts.add(Offset(idx * slotW + slotW / 2f, cy))
            }
            if (cumPts.size >= 2) {
                val p = Path()
                cumPts.forEachIndexed { i, pt -> if (i == 0) p.moveTo(pt.x, pt.y) else p.lineTo(pt.x, pt.y) }
                drawPath(p, lineColor, style = Stroke(2.dp.toPx(), cap = StrokeCap.Round))
            }
            cumPts.forEach { pt -> drawCircle(lineColor, 3.dp.toPx(), pt) }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("Top: ${sorted.first().first} (${sorted.first().second.roundToInt()})", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Gold = Cumulative %", style = MaterialTheme.typography.labelSmall, color = lineColor)
        }
    }
}

@Composable
internal fun IntensityHistogramChart(
    sets: List<CompletedSetSummary>,
    cutoff: String?
) {
    val buckets = remember(sets, cutoff) {
        val max1RmByEx = hashMapOf<String, Double>()
        for (st in sets) {
            val w = st.weightKg ?: continue
            val r = st.reps ?: continue
            if (w <= 0.0 || r <= 0) continue
            val est = WorkoutLogic.estimate1RmKg(w, r)
            val prev = max1RmByEx[st.exerciseId] ?: 0.0
            if (est > prev) max1RmByEx[st.exerciseId] = est
        }
        val counts = IntArray(5)
        for (st in sets) {
            if (cutoff != null && st.date < cutoff) continue
            val w = st.weightKg ?: continue
            val max1Rm = max1RmByEx[st.exerciseId]?.takeIf { it > 0.0 } ?: continue
            val pct = (w / max1Rm) * 100.0
            val idx = when {
                pct < 60.0 -> 0
                pct < 70.0 -> 1
                pct < 80.0 -> 2
                pct < 90.0 -> 3
                else -> 4
            }
            counts[idx]++
        }
        val labels = listOf("<60%", "60–70", "70–80", "80–90", "90%+")
        labels.indices.map { i -> labels[i] to counts[i].toDouble() }
    }
    val total = buckets.sumOf { it.second }.roundToInt()
    if (total == 0) {
        Text("No weighted working sets in this timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val barColor = MaterialTheme.colorScheme.primary
    val maxVal = buckets.maxOf { it.second }.takeIf { it > 0.0 } ?: 1.0

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(96.dp).padding(vertical = 4.dp)) {
            val slotW = size.width / buckets.size
            val barW = (slotW * 0.62f).coerceAtMost(36.dp.toPx())
            buckets.forEachIndexed { idx, (_, v) ->
                val h = ((v / maxVal).toFloat() * size.height).coerceAtLeast(if (v > 0) 4.dp.toPx() else 0f)
                val left = idx * slotW + (slotW - barW) / 2f
                if (h > 0f) {
                    drawRoundRect(barColor, Offset(left, size.height - h), Size(barW, h), CornerRadius(4.dp.toPx(), 4.dp.toPx()))
                }
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceAround) {
            buckets.forEach { (lbl, cnt) ->
                Text("$lbl (${cnt.roundToInt()})", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun WaffleChart(slices: List<Pair<String, Double>>) {
    val total = slices.sumOf { it.second }.takeIf { it > 0.0 } ?: return
    val colors = listOf(Color(0xFFEF4444), Color(0xFFF0B429), Color(0xFF2EAD6B), Color(0xFF3B82F6))
    val cells = remember(slices) {
        val list = mutableListOf<Color>()
        slices.forEachIndexed { idx, (_, v) ->
            val count = ((v / total) * 100.0).roundToInt()
            repeat(count) { if (list.size < 100) list.add(colors[idx % colors.size]) }
        }
        while (list.size < 100) list.add(colors[(slices.size - 1).coerceAtLeast(0) % colors.size])
        list
    }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
            for (r in 0 until 10) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                    for (c in 0 until 10) {
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(10.dp)
                                .clip(RoundedCornerShape(2.dp))
                                .background(cells[r * 10 + c])
                        )
                    }
                }
            }
        }
        FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            slices.forEachIndexed { idx, (lbl, v) ->
                val pct = ((v / total) * 100.0).roundToInt()
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Canvas(modifier = Modifier.size(8.dp)) { drawCircle(colors[idx % colors.size]) }
                    Text("$lbl $pct%", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
internal fun ComboTrendChart(
    linePoints: List<Pair<String, Double>>,
    barPoints: List<Pair<String, Double>>,
    lineLabel: String,
    barLabel: String
) {
    val lineColor = MaterialTheme.colorScheme.primary
    val barColor = Color(0xFFF0B429).copy(alpha = 0.45f)
    val gridColor = MaterialTheme.colorScheme.outline
    val minL = linePoints.minOf { it.second }
    val maxL = linePoints.maxOf { it.second }
    val spanL = (maxL - minL).takeIf { it > 0.0 } ?: 1.0
    val maxB = barPoints.maxOfOrNull { it.second }?.takeIf { it > 0.0 } ?: 1.0
    val barByDate = remember(barPoints) { barPoints.toMap() }

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(115.dp).padding(vertical = 6.dp)) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            val slotW = size.width / linePoints.size.coerceAtLeast(1)
            val barW = (slotW * 0.5f).coerceAtMost(24.dp.toPx())
            val coords = mutableListOf<Offset>()
            linePoints.forEachIndexed { idx, (date, v) ->
                val bv = barByDate[date] ?: 0.0
                if (bv > 0.0) {
                    val bh = ((bv / maxB).toFloat() * size.height * 0.85f).coerceAtLeast(3.dp.toPx())
                    val left = idx * slotW + (slotW - barW) / 2f
                    drawRoundRect(barColor, Offset(left, size.height - bh), Size(barW, bh), CornerRadius(3.dp.toPx(), 3.dp.toPx()))
                }
                val x = if (linePoints.size == 1) size.width / 2f else idx * slotW + slotW / 2f
                val y = size.height - (((v - minL) / spanL).toFloat() * size.height)
                coords.add(Offset(x, y))
            }
            if (coords.size >= 2) {
                val path = Path()
                coords.forEachIndexed { i, pt -> if (i == 0) path.moveTo(pt.x, pt.y) else path.lineTo(pt.x, pt.y) }
                drawPath(path, lineColor, style = Stroke(2.5.dp.toPx(), cap = StrokeCap.Round))
            }
            coords.forEach { pt -> drawCircle(lineColor, 3.5.dp.toPx(), pt) }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(linePoints.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("$lineLabel (line) vs $barLabel (bars)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(linePoints.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
internal fun WaterfallChart(points: List<Pair<String, Double>>) {
    if (points.size < 2) {
        Text("Need at least 2 sessions for Waterfall deltas.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val recent = points.takeLast(12)
    val deltas = remember(recent) {
        recent.zipWithNext { a, b -> b.first to (b.second - a.second) }
    }
    val maxAbs = deltas.maxOf { kotlin.math.abs(it.second) }.takeIf { it > 0.0 } ?: 1.0
    val gridColor = MaterialTheme.colorScheme.outline

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(100.dp).padding(vertical = 4.dp)) {
            val midY = size.height / 2f
            drawLine(gridColor, Offset(0f, midY), Offset(size.width, midY), strokeWidth = 1f)
            val slotW = size.width / deltas.size
            val barW = (slotW * 0.58f).coerceAtMost(26.dp.toPx())
            deltas.forEachIndexed { idx, (_, d) ->
                val h = ((kotlin.math.abs(d) / maxAbs).toFloat() * (size.height / 2f)).coerceAtLeast(if (d != 0.0) 3.dp.toPx() else 1.dp.toPx())
                val left = idx * slotW + (slotW - barW) / 2f
                val col = if (d >= 0.0) Color(0xFF2EAD6B) else Color(0xFFEF4444)
                val top = if (d >= 0.0) midY - h else midY
                drawRoundRect(col, Offset(left, top), Size(barW, h), CornerRadius(3.dp.toPx(), 3.dp.toPx()))
            }
        }
        val net = recent.last().second - recent.first().second
        val sign = if (net >= 0) "+" else ""
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(deltas.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Net: $sign${WorkoutLogic.formatNum(net)}", style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.SemiBold)
            Text(deltas.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
internal fun BoxRangeChart(
    sets: List<CompletedSetSummary>,
    exerciseId: String,
    metric: String,
    unit: String,
    cutoff: String?
) {
    val sessions = remember(sets, exerciseId, metric, unit, cutoff) {
        val byDate = linkedMapOf<String, MutableList<Double>>()
        for (st in sets) {
            if (st.exerciseId != exerciseId) continue
            if (cutoff != null && st.date < cutoff) continue
            val v = when (metric) {
                "reps" -> st.reps?.toDouble()
                else -> st.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) }
            } ?: continue
            byDate.getOrPut(st.date) { mutableListOf() }.add(v)
        }
        byDate.entries.sortedBy { it.key }.takeLast(12).map { (d, vals) ->
            val sorted = vals.sorted()
            val min = sorted.first()
            val max = sorted.last()
            val med = sorted[sorted.size / 2]
            Triple(d, min to max, med)
        }
    }
    if (sessions.isEmpty()) {
        Text("No sets in this timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val gMin = sessions.minOf { it.second.first }
    val gMax = sessions.maxOf { it.second.second }
    val span = (gMax - gMin).takeIf { it > 0.0 } ?: 1.0
    val primary = MaterialTheme.colorScheme.primary
    val gridColor = MaterialTheme.colorScheme.outline

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(104.dp).padding(vertical = 6.dp)) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            val slotW = size.width / sessions.size
            sessions.forEachIndexed { idx, (_, range, med) ->
                val cx = idx * slotW + slotW / 2f
                val yMin = size.height - (((range.first - gMin) / span).toFloat() * size.height)
                val yMax = size.height - (((range.second - gMin) / span).toFloat() * size.height)
                val yMed = size.height - (((med - gMin) / span).toFloat() * size.height)
                drawLine(primary.copy(alpha = 0.7f), Offset(cx, yMax), Offset(cx, yMin), strokeWidth = 2.5.dp.toPx())
                drawCircle(primary.copy(alpha = 0.4f), 3.dp.toPx(), Offset(cx, yMin))
                drawCircle(primary.copy(alpha = 0.4f), 3.dp.toPx(), Offset(cx, yMax))
                drawCircle(Color(0xFFF0B429), 4.5.dp.toPx(), Offset(cx, yMed))
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(sessions.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Range ${WorkoutLogic.formatNum(gMin)}–${WorkoutLogic.formatNum(gMax)} (dot = median)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(sessions.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
internal fun BubbleTrendChart(
    sets: List<CompletedSetSummary>,
    exerciseId: String,
    unit: String,
    cutoff: String?
) {
    val bubbles = remember(sets, exerciseId, unit, cutoff) {
        sets.filter { it.exerciseId == exerciseId && (cutoff == null || it.date >= cutoff) }
            .mapNotNull { st ->
                val w = st.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: return@mapNotNull null
                val r = st.reps?.toDouble() ?: return@mapNotNull null
                Triple(r, w, w * r)
            }
    }
    if (bubbles.isEmpty()) {
        Text("No weighted sets for Bubble view.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val xMin = bubbles.minOf { it.first }; val xMax = bubbles.maxOf { it.first }
    val yMin = bubbles.minOf { it.second }; val yMax = bubbles.maxOf { it.second }
    val vMax = bubbles.maxOf { it.third }.takeIf { it > 0.0 } ?: 1.0
    val xSpan = (xMax - xMin).takeIf { it > 0.0 } ?: 1.0
    val ySpan = (yMax - yMin).takeIf { it > 0.0 } ?: 1.0
    val primary = MaterialTheme.colorScheme.primary
    val gridColor = MaterialTheme.colorScheme.outline

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(115.dp).padding(10.dp)) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            drawLine(gridColor, Offset(0f, 0f), Offset(0f, size.height), strokeWidth = 1f)
            bubbles.forEach { (r, w, vol) ->
                val px = ((r - xMin) / xSpan).toFloat() * size.width
                val py = size.height - (((w - yMin) / ySpan).toFloat() * size.height)
                val radius = (4.dp.toPx() + ((vol / vMax).toFloat() * 10.dp.toPx()))
                drawCircle(primary.copy(alpha = 0.28f), radius = radius, center = Offset(px, py))
                drawCircle(primary, radius = radius, center = Offset(px, py), style = Stroke(1.5.dp.toPx()))
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("Reps: ${WorkoutLogic.formatNum(xMin)}–${WorkoutLogic.formatNum(xMax)}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Size = Set Volume", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("$unit: ${WorkoutLogic.formatNum(yMin)}–${WorkoutLogic.formatNum(yMax)}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
internal fun CorrelationMatrixChart(
    sets: List<CompletedSetSummary>,
    exerciseId: String,
    unit: String,
    cutoff: String?
) {
    val rows = remember(sets, exerciseId, unit, cutoff) {
        sets.filter { it.exerciseId == exerciseId && (cutoff == null || it.date >= cutoff) }
            .mapNotNull { st ->
                val w = st.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: return@mapNotNull null
                val r = st.reps?.toDouble() ?: return@mapNotNull null
                val e1rm = WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(st.weightKg, st.reps), unit)
                listOf(w, r, w * r, e1rm)
            }
    }
    if (rows.size < 3) {
        Text("Need at least 3 sets for Correlation Matrix.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val labels = listOf("Wt", "Reps", "Vol", "1RM")
    fun corr(i: Int, j: Int): Double {
        if (i == j) return 1.0
        val xs = rows.map { it[i] }; val ys = rows.map { it[j] }
        val mx = xs.average(); val my = ys.average()
        var num = 0.0; var dx2 = 0.0; var dy2 = 0.0
        for (k in xs.indices) {
            val dx = xs[k] - mx; val dy = ys[k] - my
            num += dx * dy; dx2 += dx * dx; dy2 += dy * dy
        }
        val d = sqrt(dx2 * dy2)
        return if (d > 1e-9) num / d else 0.0
    }

    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
            Box(modifier = Modifier.weight(1f))
            labels.forEach { lbl ->
                Text(lbl, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
            }
        }
        labels.forEachIndexed { rIdx, rLbl ->
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(3.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(rLbl, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                labels.indices.forEach { cIdx ->
                    val r = corr(rIdx, cIdx)
                    val bg = when {
                        rIdx == cIdx -> MaterialTheme.colorScheme.surfaceVariant
                        r >= 0 -> Color(0xFF2EAD6B).copy(alpha = (0.15f + 0.65f * r.toFloat()).coerceIn(0.15f, 0.8f))
                        else -> Color(0xFFEF4444).copy(alpha = (0.15f + 0.65f * kotlin.math.abs(r).toFloat()).coerceIn(0.15f, 0.8f))
                    }
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .weight(1f)
                            .height(26.dp)
                            .clip(RoundedCornerShape(4.dp))
                            .background(bg)
                    ) {
                        Text(
                            if (rIdx == cIdx) "—" else "${((r * 100).roundToInt() / 100.0)}",
                            style = MaterialTheme.typography.labelSmall
                        )
                    }
                }
            }
        }
    }
}

@Composable
internal fun LollipopChart(points: List<Pair<String, Double>>) {
    val maxVal = points.maxOf { it.second }.takeIf { it > 0.0 } ?: 1.0
    val primary = MaterialTheme.colorScheme.primary
    val gridColor = MaterialTheme.colorScheme.outline

    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(96.dp).padding(vertical = 4.dp)) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            val slotW = size.width / points.size.coerceAtLeast(1)
            points.forEachIndexed { idx, (_, v) ->
                val cx = idx * slotW + slotW / 2f
                val top = size.height - ((v / maxVal).toFloat() * size.height).coerceAtLeast(4.dp.toPx())
                drawLine(primary.copy(alpha = 0.7f), Offset(cx, size.height), Offset(cx, top), strokeWidth = 2.dp.toPx())
                drawCircle(primary, 5.dp.toPx(), Offset(cx, top))
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(points.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Peak: ${WorkoutLogic.formatNum(maxVal)}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(points.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
internal fun SparklineTableChart(
    sets: List<CompletedSetSummary>,
    exMap: Map<String, ExerciseEntity>,
    unit: String,
    cutoff: String?
) {
    val rows = remember(sets, exMap, unit, cutoff) {
        val byEx = linkedMapOf<String, MutableList<CompletedSetSummary>>()
        for (st in sets) {
            if (cutoff != null && st.date < cutoff) continue
            byEx.getOrPut(st.exerciseId) { mutableListOf() }.add(st)
        }
        byEx.entries.sortedByDescending { it.value.size }.take(6).mapNotNull { (exId, exSets) ->
            val pts = exSets.groupBy { it.date }.entries.sortedBy { it.key }.mapNotNull { (_, day) ->
                day.mapNotNull { s ->
                    val w = s.weightKg ?: return@mapNotNull null
                    val r = s.reps ?: return@mapNotNull null
                    if (w <= 0.0 || r <= 0) null else WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(w, r), unit)
                }.maxOrNull()
            }
            if (pts.isEmpty()) null else Triple(exMap[exId]?.name ?: exId, pts, pts.last() - pts.first())
        }
    }
    if (rows.isEmpty()) {
        Text("No exercise data in this timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val primary = MaterialTheme.colorScheme.primary
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        rows.forEach { (name, pts, delta) ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text(name, style = MaterialTheme.typography.bodySmall, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                Canvas(modifier = Modifier.width(64.dp).height(20.dp)) {
                    if (pts.size >= 2) {
                        val min = pts.min(); val max = pts.max()
                        val span = (max - min).takeIf { it > 0.0 } ?: 1.0
                        val p = Path()
                        pts.forEachIndexed { idx, v ->
                            val x = (idx.toFloat() / (pts.size - 1)) * size.width
                            val y = size.height - (((v - min) / span).toFloat() * size.height)
                            if (idx == 0) p.moveTo(x, y) else p.lineTo(x, y)
                        }
                        drawPath(p, primary, style = Stroke(1.8.dp.toPx(), cap = StrokeCap.Round))
                    } else {
                        drawCircle(primary, 3.dp.toPx(), Offset(size.width / 2f, size.height / 2f))
                    }
                }
                val sign = if (delta >= 0) "+" else ""
                Text(
                    "${WorkoutLogic.formatNum(pts.last())} $unit ($sign${WorkoutLogic.formatNum(delta)})",
                    style = MaterialTheme.typography.labelSmall,
                    color = if (delta >= 0) Color(0xFF2EAD6B) else Color(0xFFEF4444)
                )
            }
        }
    }
}

@Composable
internal fun DumbbellSlopeChart(
    sets: List<CompletedSetSummary>,
    exMap: Map<String, ExerciseEntity>,
    unit: String,
    cutoff: String?
) {
    val rows = remember(sets, exMap, unit, cutoff) {
        val byEx = linkedMapOf<String, MutableList<CompletedSetSummary>>()
        for (st in sets) {
            if (cutoff != null && st.date < cutoff) continue
            byEx.getOrPut(st.exerciseId) { mutableListOf() }.add(st)
        }
        byEx.entries.sortedByDescending { it.value.size }.take(6).mapNotNull { (exId, exSets) ->
            val pts = exSets.groupBy { it.date }.entries.sortedBy { it.key }.mapNotNull { (_, day) ->
                day.mapNotNull { s ->
                    val w = s.weightKg ?: return@mapNotNull null
                    val r = s.reps ?: return@mapNotNull null
                    if (w <= 0.0 || r <= 0) null else WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(w, r), unit)
                }.maxOrNull()
            }
            if (pts.size < 2) null else Triple(exMap[exId]?.name ?: exId, pts.first(), pts.last())
        }
    }
    if (rows.isEmpty()) {
        Text("Need at least 2 sessions on an exercise for Start → Now.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val gMin = rows.minOf { minOf(it.second, it.third) }
    val gMax = rows.maxOf { maxOf(it.second, it.third) }
    val span = (gMax - gMin).takeIf { it > 0.0 } ?: 1.0
    val primary = MaterialTheme.colorScheme.primary
    val startCol = Color(0xFF94A3B8)

    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        rows.forEach { (name, startVal, endVal) ->
            val delta = endVal - startVal
            val sign = if (delta >= 0) "+" else ""
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(name, style = MaterialTheme.typography.labelSmall, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.width(96.dp))
                Canvas(modifier = Modifier.weight(1f).height(16.dp)) {
                    val x1 = ((startVal - gMin) / span).toFloat() * size.width
                    val x2 = ((endVal - gMin) / span).toFloat() * size.width
                    val cy = size.height / 2f
                    drawLine(if (delta >= 0) primary else Color(0xFFEF4444), Offset(x1, cy), Offset(x2, cy), strokeWidth = 2.5.dp.toPx())
                    drawCircle(startCol, 4.dp.toPx(), Offset(x1, cy))
                    drawCircle(primary, 4.5.dp.toPx(), Offset(x2, cy))
                }
                Text("$sign${WorkoutLogic.formatNum(delta)} $unit", style = MaterialTheme.typography.labelSmall, color = if (delta >= 0) Color(0xFF2EAD6B) else Color(0xFFEF4444))
            }
        }
    }
}

private data class InspectPointRow(
    val label: String,
    val primaryText: String,
    val secondaryText: String? = null,
    val deltaText: String? = null,
    val deltaPositive: Boolean? = null,
    val seriesIndex: Int? = null
)

@Composable
internal fun ChartInspectDialog(
    card: TrendCardConfig,
    exName: String,
    exMap: Map<String, ExerciseEntity>,
    sets: List<CompletedSetSummary>,
    weeklyVol: List<MuscleVolumeRow>,
    bodyMetrics: List<BodyMetricEntity>,
    landmarks: Map<String, MuscleLandmark>,
    unit: String,
    cutoff: String?,
    onEdit: () -> Unit,
    onDismiss: () -> Unit
) {
    val overlayMetric = card.overlayMetric?.takeIf { it != card.metric }
    val primarySeries = remember(card, sets, exMap, bodyMetrics, unit, cutoff) {
        when (card.type) {
            TrendCardType.EXERCISE -> exerciseSeries(sets, card.exerciseId, card.metric, unit, cutoff)
            TrendCardType.MUSCLE -> if (card.muscle == "all") emptyList() else muscleWeeklySeries(sets, exMap, card.muscle, cutoff)
            TrendCardType.TRAINING -> if (card.metric in listOf("workouts", "sets", "volume")) trainingWeeklySeries(sets, card.metric, unit, cutoff) else emptyList()
            TrendCardType.MEASUREMENT -> measurementSeries(bodyMetrics, card.metric, unit, cutoff)
        }
    }
    val overlaySeries = remember(card, sets, unit, cutoff) {
        if (card.type == TrendCardType.EXERCISE && overlayMetric != null) {
            exerciseSeries(sets, card.exerciseId, overlayMetric, unit, cutoff)
        } else {
            emptyList()
        }
    }
    var selectedIdx by remember(primarySeries) {
        mutableStateOf(if (primarySeries.isNotEmpty()) primarySeries.lastIndex else null)
    }

    val title = when (card.type) {
        TrendCardType.EXERCISE -> "🏋️ $exName"
        TrendCardType.MUSCLE -> if (card.muscle == "all") "💪 Muscle Volume (7d)" else "💪 ${formatMuscleShort(card.muscle)}"
        TrendCardType.TRAINING -> "🔥 Training (${card.metric})"
        TrendCardType.MEASUREMENT -> if (card.metric == "body_fat") "⚖️ Body Fat %" else "⚖️ Body Weight"
    }

    val unitSuffix = when {
        card.type == TrendCardType.EXERCISE && card.metric == "reps" -> "reps"
        card.type == TrendCardType.MEASUREMENT && card.metric == "body_fat" -> "%"
        card.type == TrendCardType.MUSCLE -> "sets"
        card.type == TrendCardType.TRAINING && card.metric == "workouts" -> "wo"
        card.type == TrendCardType.TRAINING && card.metric == "sets" -> "sets"
        else -> unit
    }

    val rows: List<InspectPointRow> = remember(card, primarySeries, overlaySeries, sets, weeklyVol, landmarks, unit, cutoff) {
        if (card.type == TrendCardType.MUSCLE && card.muscle == "all") {
            weeklyVol.map { row ->
                val status = when {
                    row.sets > row.landmark.mrv -> "Over MRV"
                    row.sets >= row.landmark.mav -> "Optimal (MAV+)"
                    row.sets >= row.landmark.mev -> "Growing (MEV+)"
                    row.sets > 0 -> "Under MEV"
                    else -> "No sets"
                }
                InspectPointRow(
                    label = formatMuscleShort(row.muscle),
                    primaryText = "${row.sets} sets",
                    secondaryText = "MEV ${row.landmark.mev} · MAV ${row.landmark.mav} · MRV ${row.landmark.mrv}",
                    deltaText = status,
                    deltaPositive = row.sets in row.landmark.mev..row.landmark.mrv
                )
            }
        } else if (primarySeries.isNotEmpty()) {
            val ovMap = overlaySeries.toMap()
            val setsByDate = if (card.type == TrendCardType.EXERCISE) {
                sets.filter { it.exerciseId == card.exerciseId && (cutoff == null || it.date >= cutoff) }
                    .groupBy { it.date }
            } else emptyMap()
            primarySeries.indices.reversed().map { idx ->
                val (date, value) = primarySeries[idx]
                val prev = if (idx > 0) primarySeries[idx - 1].second else null
                val delta = prev?.let { value - it }
                val sign = if (delta != null && delta >= 0) "+" else ""
                val ovVal = ovMap[date]
                val dayDetail = setsByDate[date]?.joinToString(", ") { st ->
                    val w = st.weightKg?.let { WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(it, unit)) } ?: "BW"
                    val r = st.reps?.toString() ?: "?"
                    "${w}×${r}"
                }
                val secParts = buildList {
                    if (ovVal != null && overlayMetric != null) {
                        val ovUnit = if (overlayMetric == "reps") "reps" else unit
                        add("${exerciseMetricLabel(overlayMetric, unit)}: ${WorkoutLogic.formatNum(ovVal)} $ovUnit")
                    }
                    if (!dayDetail.isNullOrBlank()) add(dayDetail)
                }
                InspectPointRow(
                    label = date,
                    primaryText = "${WorkoutLogic.formatNum(value)} $unitSuffix",
                    secondaryText = secParts.takeIf { it.isNotEmpty() }?.joinToString(" · "),
                    deltaText = delta?.let { "$sign${WorkoutLogic.formatNum(it)}" },
                    deltaPositive = delta?.let { it >= 0 },
                    seriesIndex = idx
                )
            }
        } else {
            emptyList()
        }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(
            modifier = Modifier
                .fillMaxWidth(0.95f)
                .fillMaxHeight(0.88f),
            shape = RoundedCornerShape(16.dp),
            color = MaterialTheme.colorScheme.surface,
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)
        ) {
            Column(
                modifier = Modifier.padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        title,
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f)
                    )
                    Row {
                        TextButton(onClick = onEdit) { Text("Edit") }
                        TextButton(onClick = onDismiss) { Text("Close") }
                    }
                }
                HorizontalDivider()

                // Expanded interactive chart area
                Surface(
                    color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.45f),
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Box(modifier = Modifier.padding(12.dp)) {
                        when {
                            card.type == TrendCardType.MUSCLE && card.muscle == "all" -> when (card.chartStyle) {
                                "radar" -> MuscleRadarChart(weeklyVol = weeklyVol)
                                "rose" -> NightingaleRoseChart(weeklyVol = weeklyVol)
                                "pareto" -> ParetoChart(items = weeklyVol.map { formatMuscleShort(it.muscle) to it.sets.toDouble() })
                                else -> BulletMuscleChart(weeklyVol = weeklyVol)
                            }
                            card.type == TrendCardType.EXERCISE && card.chartStyle == "box" ->
                                BoxRangeChart(sets = sets, exerciseId = card.exerciseId, metric = card.metric, unit = unit, cutoff = cutoff)
                            card.type == TrendCardType.EXERCISE && card.chartStyle == "bubble" ->
                                BubbleTrendChart(sets = sets, exerciseId = card.exerciseId, unit = unit, cutoff = cutoff)
                            card.type == TrendCardType.EXERCISE && card.chartStyle == "corr_matrix" ->
                                CorrelationMatrixChart(sets = sets, exerciseId = card.exerciseId, unit = unit, cutoff = cutoff)
                            card.type == TrendCardType.EXERCISE && card.chartStyle == "waterfall" && primarySeries.isNotEmpty() ->
                                WaterfallChart(points = primarySeries)
                            card.type == TrendCardType.EXERCISE && card.chartStyle == "sparklines" ->
                                SparklineTableChart(sets = sets, exMap = exMap, unit = unit, cutoff = cutoff)
                            card.type == TrendCardType.EXERCISE && card.chartStyle == "dumbbell" ->
                                DumbbellSlopeChart(sets = sets, exMap = exMap, unit = unit, cutoff = cutoff)
                            card.type == TrendCardType.TRAINING && (card.metric == "intensity" || card.chartStyle == "histogram") ->
                                IntensityHistogramChart(sets = sets, cutoff = cutoff)
                            card.type == TrendCardType.TRAINING && (card.metric == "consistency" || card.chartStyle == "heatmap") ->
                                ConsistencyHeatmapChart(sets = sets)
                            primarySeries.isNotEmpty() -> InspectableSeriesChart(
                                points = primarySeries,
                                overlayPoints = overlaySeries,
                                unitSuffix = unitSuffix,
                                selectedIndex = selectedIdx,
                                onSelectIndex = { selectedIdx = it }
                            )
                            else -> Text(
                                "No data points in this timeframe.",
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                }

                if (rows.isNotEmpty()) {
                    Text(
                        "Actual Data Points (${rows.size}) — tap to highlight",
                        style = MaterialTheme.typography.labelMedium,
                        fontWeight = FontWeight.SemiBold
                    )
                    LazyColumn(
                        modifier = Modifier.weight(1f),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        itemsIndexed(rows) { _, row ->
                            val isSelected = row.seriesIndex != null && row.seriesIndex == selectedIdx
                            Surface(
                                color = if (isSelected) MaterialTheme.colorScheme.primary.copy(alpha = 0.14f) else MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.4f),
                                shape = RoundedCornerShape(8.dp),
                                border = if (isSelected) BorderStroke(1.dp, MaterialTheme.colorScheme.primary) else null,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable(enabled = row.seriesIndex != null) {
                                        row.seriesIndex?.let { selectedIdx = it }
                                    }
                            ) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                        Text(row.label, style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.SemiBold)
                                        row.secondaryText?.let {
                                            Text(it, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                    }
                                    Column(horizontalAlignment = Alignment.End) {
                                        Text(row.primaryText, style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.Bold)
                                        row.deltaText?.let { d ->
                                            val col = when (row.deltaPositive) {
                                                true -> Color(0xFF2EAD6B)
                                                false -> Color(0xFFEF4444)
                                                null -> MaterialTheme.colorScheme.onSurfaceVariant
                                            }
                                            Text(d, style = MaterialTheme.typography.labelSmall, color = col)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun InspectableSeriesChart(
    points: List<Pair<String, Double>>,
    overlayPoints: List<Pair<String, Double>>,
    unitSuffix: String,
    selectedIndex: Int?,
    onSelectIndex: (Int) -> Unit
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
    val ovMap = remember(overlayPoints) { overlayPoints.toMap() }

    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        selectedIndex?.takeIf { it in points.indices }?.let { idx ->
            val (d, v) = points[idx]
            val ovStr = ovMap[d]?.let { " · Overlay: ${WorkoutLogic.formatNum(it)}" } ?: ""
            Text(
                "Selected: $d → ${WorkoutLogic.formatNum(v)} $unitSuffix$ovStr",
                style = MaterialTheme.typography.labelMedium,
                fontWeight = FontWeight.SemiBold,
                color = lineColor
            )
        }
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(190.dp)
                .padding(vertical = 8.dp)
                .pointerInput(points) {
                    detectTapGestures { offset ->
                        if (points.size <= 1) {
                            onSelectIndex(0)
                        } else {
                            val ratio = (offset.x / size.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                            val idx = (ratio * (points.size - 1)).roundToInt().coerceIn(0, points.lastIndex)
                            onSelectIndex(idx)
                        }
                    }
                }
        ) {
            drawLine(gridColor, Offset(0f, 0f), Offset(size.width, 0f), strokeWidth = 1f)
            drawLine(gridColor.copy(alpha = 0.4f), Offset(0f, size.height / 2f), Offset(size.width, size.height / 2f), strokeWidth = 1f)
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)

            val coords = points.mapIndexed { idx, (_, v) ->
                val x = if (points.size == 1) size.width / 2f else (idx.toFloat() / (points.size - 1)) * size.width
                val y = size.height - (((v - minVal) / span).toFloat() * size.height)
                Offset(x, y)
            }
            if (coords.size >= 2) {
                val p = Path()
                coords.forEachIndexed { idx, pt -> if (idx == 0) p.moveTo(pt.x, pt.y) else p.lineTo(pt.x, pt.y) }
                drawPath(p, lineColor, style = Stroke(3.dp.toPx(), cap = StrokeCap.Round))
            }
            coords.forEachIndexed { idx, pt ->
                val sel = idx == selectedIndex
                if (sel) {
                    drawLine(lineColor.copy(alpha = 0.5f), Offset(pt.x, 0f), Offset(pt.x, size.height), strokeWidth = 1.5.dp.toPx())
                    drawCircle(lineColor.copy(alpha = 0.25f), 9.dp.toPx(), pt)
                }
                drawCircle(lineColor, if (sel) 5.dp.toPx() else 3.5.dp.toPx(), pt)
            }

            if (hasOverlay) {
                val ovCoords = points.mapIndexedNotNull { idx, (d, _) ->
                    ovMap[d]?.let { v ->
                        val x = if (points.size == 1) size.width / 2f else (idx.toFloat() / (points.size - 1)) * size.width
                        val y = size.height - (((v - ovMin) / ovSpan).toFloat() * size.height)
                        Offset(x, y)
                    }
                }
                if (ovCoords.size >= 2) {
                    val p = Path()
                    ovCoords.forEachIndexed { idx, pt -> if (idx == 0) p.moveTo(pt.x, pt.y) else p.lineTo(pt.x, pt.y) }
                    drawPath(p, overlayColor, style = Stroke(2.5.dp.toPx(), cap = StrokeCap.Round))
                }
                ovCoords.forEach { pt -> drawCircle(overlayColor, 3.5.dp.toPx(), pt) }
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(points.first().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Tap chart or row to inspect", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(points.last().first, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
