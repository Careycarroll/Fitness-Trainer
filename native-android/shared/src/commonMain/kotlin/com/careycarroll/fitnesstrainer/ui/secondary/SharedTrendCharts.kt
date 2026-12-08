package com.careycarroll.fitnesstrainer.ui.secondary

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.data.SharedCompletedSetSummary
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.engine.EngineExerciseDef
import com.careycarroll.fitnesstrainer.ui.theme.AppColors
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

data class SharedTrendPoint(val label: String, val value: Double)

data class SharedMuscleVolumeRow(
    val muscle: String,
    val sets: Int,
    val landmark: SharedMuscleLandmark
)

internal fun formatMuscleShort(tok: String): String =
    tok.replace('_', ' ').split(' ').joinToString(" ") { w -> w.replaceFirstChar { it.uppercase() } }

internal fun exerciseMetricLabel(metric: String, unit: String): String = when (metric) {
    "e1rm" -> "Est 1RM ($unit)"
    "best_weight", "weight" -> "Best Weight ($unit)"
    "volume" -> "Volume ($unit)"
    "reps" -> "Best Reps"
    "rir" -> "Avg RIR"
    else -> metric
}

internal fun exerciseSeries(
    sets: List<SharedCompletedSetSummary>,
    exerciseId: String,
    metric: String,
    unit: String,
    cutoff: String?
): List<SharedTrendPoint> {
    val byDate = linkedMapOf<String, MutableList<SharedCompletedSetSummary>>()
    for (st in sets) {
        if (st.exerciseId != exerciseId) continue
        if (cutoff != null && st.date < cutoff) continue
        byDate.getOrPut(st.date) { mutableListOf() }.add(st)
    }
    return byDate.entries.sortedBy { it.key }.mapNotNull { (d, daySets) ->
        val v = when (metric) {
            "best_weight", "weight" -> daySets.mapNotNull { it.weightKg }.maxOrNull()?.let { WorkoutLogic.kgToDisplay(it, unit) }
            "volume" -> daySets.sumOf { s ->
                val w = s.weightKg?.let { WorkoutLogic.kgToDisplay(it, unit) } ?: 0.0
                w * (s.reps ?: 0)
            }.takeIf { it > 0.0 }
            "reps" -> daySets.mapNotNull { it.reps?.toDouble() }.maxOrNull()
            "rir" -> daySets.mapNotNull { it.rir }.takeIf { it.isNotEmpty() }?.average()
            else -> daySets.mapNotNull { s ->
                val w = s.weightKg ?: return@mapNotNull null
                val r = s.reps ?: return@mapNotNull null
                if (w <= 0.0 || r <= 0) null else WorkoutLogic.kgToDisplay(WorkoutLogic.estimate1RmKg(w, r), unit)
            }.maxOrNull()
        } ?: return@mapNotNull null
        SharedTrendPoint(d, v)
    }
}

internal fun weeklyZoneBuckets(
    sets: List<SharedCompletedSetSummary>,
    isRirZones: Boolean,
    cutoff: String?
): List<Pair<String, List<Double>>> {
    val byWeek = linkedMapOf<String, DoubleArray>()
    for (st in sets) {
        if (cutoff != null && st.date < cutoff) continue
        val epoch = DateHelper.parseEpochDays(st.date)
        val dow = ((epoch + 3) % 7).toInt() // 0=Mon..6=Sun
        val wkStart = DateHelper.formatIsoDate(epoch - dow)
        val arr = byWeek.getOrPut(wkStart) { DoubleArray(3) }
        if (isRirZones) {
            val rir = st.rir ?: continue
            when {
                rir <= 1.0 -> arr[0] += 1.0
                rir <= 2.5 -> arr[1] += 1.0
                else -> arr[2] += 1.0
            }
        } else {
            val r = st.reps ?: continue
            when {
                r <= 5 -> arr[0] += 1.0
                r <= 12 -> arr[1] += 1.0
                else -> arr[2] += 1.0
            }
        }
    }
    return byWeek.entries.sortedBy { it.key }.takeLast(8).map { (wk, arr) -> wk.takeLast(5) to arr.toList() }
}

@Composable
fun SharedLineChart(
    points: List<SharedTrendPoint>,
    color: Color,
    unitSuffix: String = "",
    fillArea: Boolean = false,
    overlayPoints: List<SharedTrendPoint> = emptyList(),
    primaryLabel: String? = null,
    overlayLabel: String? = null,
    modifier: Modifier = Modifier
) {
    if (points.isEmpty()) {
        Text("No data in selected timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val minVal = points.minOf { it.value }
    val maxVal = points.maxOf { it.value }
    val span = (maxVal - minVal).takeIf { it > 0.001 } ?: 1.0
    val gridColor = MaterialTheme.colorScheme.outline.copy(alpha = 0.35f)
    val overlayColor = Color(0xFFF0B429)
    val hasOverlay = overlayPoints.isNotEmpty()
    val overlayByDate = remember(overlayPoints) { overlayPoints.associate { it.label to it.value } }
    val ovMin = overlayPoints.minOfOrNull { it.value } ?: 0.0
    val ovMax = overlayPoints.maxOfOrNull { it.value } ?: 1.0
    val ovSpan = (ovMax - ovMin).takeIf { it > 0.001 } ?: 1.0

    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("Min ${WorkoutLogic.formatNum(minVal)}$unitSuffix", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Max ${WorkoutLogic.formatNum(maxVal)}$unitSuffix", style = MaterialTheme.typography.labelSmall, color = color)
        }
        Canvas(modifier = Modifier.fillMaxWidth().height(120.dp)) {
            val pad = 10f
            val w = (size.width - pad * 2).coerceAtLeast(1f)
            val h = (size.height - pad * 2).coerceAtLeast(1f)
            drawLine(gridColor, Offset(pad, pad), Offset(size.width - pad, pad), strokeWidth = 1f)
            drawLine(gridColor, Offset(pad, pad + h / 2f), Offset(size.width - pad, pad + h / 2f), strokeWidth = 1f)
            drawLine(gridColor, Offset(pad, size.height - pad), Offset(size.width - pad, size.height - pad), strokeWidth = 1f)

            val coords = points.mapIndexed { idx, pt ->
                val x = if (points.size == 1) pad + w / 2f else pad + (idx.toFloat() / (points.size - 1)) * w
                val y = pad + h - (((pt.value - minVal) / span).toFloat() * h)
                Offset(x, y)
            }
            if (fillArea && coords.size >= 2) {
                val area = Path().apply {
                    moveTo(coords.first().x, size.height - pad)
                    coords.forEach { lineTo(it.x, it.y) }
                    lineTo(coords.last().x, size.height - pad)
                    close()
                }
                drawPath(area, color.copy(alpha = 0.22f))
            }
            if (coords.size >= 2) {
                val path = Path().apply {
                    moveTo(coords.first().x, coords.first().y)
                    for (i in 1 until coords.size) lineTo(coords[i].x, coords[i].y)
                }
                drawPath(path, color = color, style = Stroke(width = 4f, cap = StrokeCap.Round, join = StrokeJoin.Round))
            }
            coords.forEach { drawCircle(color = color, radius = 5f, center = it) }

            if (hasOverlay) {
                val ovCoords = points.mapIndexedNotNull { idx, pt ->
                    val ov = overlayByDate[pt.label] ?: return@mapIndexedNotNull null
                    val x = if (points.size == 1) pad + w / 2f else pad + (idx.toFloat() / (points.size - 1)) * w
                    val y = pad + h - (((ov - ovMin) / ovSpan).toFloat() * h)
                    Offset(x, y)
                }
                if (ovCoords.size >= 2) {
                    val ovPath = Path().apply {
                        moveTo(ovCoords.first().x, ovCoords.first().y)
                        for (i in 1 until ovCoords.size) lineTo(ovCoords[i].x, ovCoords[i].y)
                    }
                    drawPath(ovPath, color = overlayColor, style = Stroke(width = 3f, cap = StrokeCap.Round))
                }
                ovCoords.forEach { drawCircle(color = overlayColor, radius = 4f, center = it) }
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(points.first().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            if (hasOverlay && primaryLabel != null && overlayLabel != null) {
                Text("$primaryLabel vs $overlayLabel", style = MaterialTheme.typography.labelSmall, color = overlayColor)
            }
            Text(points.last().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
fun SharedBarChart(
    points: List<SharedTrendPoint>,
    color: Color,
    unitSuffix: String = "",
    modifier: Modifier = Modifier
) {
    if (points.isEmpty()) {
        Text("No data in selected timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val maxVal = (points.maxOfOrNull { it.value } ?: 1.0).coerceAtLeast(1.0)
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("${points.size} periods", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Peak ${WorkoutLogic.formatNum(maxVal)}$unitSuffix", style = MaterialTheme.typography.labelSmall, color = color)
        }
        Canvas(modifier = Modifier.fillMaxWidth().height(115.dp)) {
            val barW = size.width / (points.size * 1.6f).coerceAtLeast(1f)
            val gap = (size.width - barW * points.size) / (points.size + 1).coerceAtLeast(1)
            points.forEachIndexed { i, pt ->
                val frac = (pt.value / maxVal).toFloat().coerceIn(0f, 1f)
                val barH = (size.height - 8f) * frac
                val left = gap + i * (barW + gap)
                drawRoundRect(
                    color = color,
                    topLeft = Offset(left, size.height - barH),
                    size = Size(barW, barH.coerceAtLeast(4f)),
                    cornerRadius = CornerRadius(6f, 6f)
                )
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(points.first().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(points.last().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
fun SharedScatterChart(
    points: List<Pair<Double, Double>>,
    xLabel: String,
    yLabel: String,
    color: Color,
    modifier: Modifier = Modifier
) {
    if (points.size < 2) {
        Text("Need at least 2 sessions for Scatter.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val xMin = points.minOf { it.first }; val xMax = points.maxOf { it.first }
    val yMin = points.minOf { it.second }; val yMax = points.maxOf { it.second }
    val xSpan = (xMax - xMin).takeIf { it > 0.001 } ?: 1.0
    val ySpan = (yMax - yMin).takeIf { it > 0.001 } ?: 1.0
    val gridColor = MaterialTheme.colorScheme.outline.copy(alpha = 0.4f)

    val mx = points.map { it.first }.average()
    val my = points.map { it.second }.average()
    var num = 0.0; var dx2 = 0.0; var dy2 = 0.0
    for ((x, y) in points) {
        val dx = x - mx; val dy = y - my
        num += dx * dy; dx2 += dx * dx; dy2 += dy * dy
    }
    val r = if (sqrt(dx2 * dy2) > 1e-9) num / sqrt(dx2 * dy2) else 0.0

    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(115.dp).padding(8.dp)) {
            drawLine(gridColor, Offset(0f, size.height), Offset(size.width, size.height), strokeWidth = 1f)
            drawLine(gridColor, Offset(0f, 0f), Offset(0f, size.height), strokeWidth = 1f)
            points.forEach { (x, y) ->
                val px = ((x - xMin) / xSpan).toFloat() * size.width
                val py = size.height - (((y - yMin) / ySpan).toFloat() * size.height)
                drawCircle(color.copy(alpha = 0.75f), radius = 5.dp.toPx(), center = Offset(px, py))
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("$xLabel vs $yLabel", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("r = ${((r * 100).roundToInt() / 100.0)} (${points.size} pts)", style = MaterialTheme.typography.labelSmall, color = color)
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SharedStackedBarChart(
    weeks: List<Pair<String, List<Double>>>,
    seriesLabels: List<String>,
    colors: List<Color>,
    modifier: Modifier = Modifier
) {
    if (weeks.isEmpty()) {
        Text("No completed sets in this timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val maxTotal = weeks.maxOf { it.second.sum() }.coerceAtLeast(1.0)
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(110.dp).padding(vertical = 4.dp)) {
            val slotW = size.width / weeks.size
            val barW = (slotW * 0.56f).coerceAtMost(28.dp.toPx())
            weeks.forEachIndexed { idx, (_, buckets) ->
                var curBottom = size.height
                val left = idx * slotW + (slotW - barW) / 2f
                buckets.forEachIndexed { sIdx, v ->
                    if (v > 0.0) {
                        val h = ((v / maxTotal).toFloat() * size.height).coerceAtLeast(2.dp.toPx())
                        drawRect(colors[sIdx % colors.size], Offset(left, curBottom - h), Size(barW, h))
                        curBottom -= h
                    }
                }
            }
        }
        FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            seriesLabels.forEachIndexed { idx, lbl ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(colors[idx % colors.size]))
                    Text(lbl, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
fun SharedConsistencyHeatmap(
    countsByDate: Map<String, Int>,
    todayIso: String,
    color: Color,
    modifier: Modifier = Modifier
) {
    val emptyColor = MaterialTheme.colorScheme.surfaceVariant
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Last 12 Weeks Activity", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Canvas(modifier = Modifier.fillMaxWidth().height(98.dp)) {
            val cols = 12
            val rows = 7
            val cellGap = 4f
            val cellW = ((size.width - cellGap * (cols - 1)) / cols).coerceAtLeast(4f)
            val cellH = ((size.height - cellGap * (rows - 1)) / rows).coerceAtLeast(4f)
            val cellSize = minOf(cellW, cellH)
            val totalDays = cols * rows
            for (c in 0 until cols) {
                for (r in 0 until rows) {
                    val daysAgo = totalDays - 1 - (c * rows + r)
                    val d = DateHelper.addDays(todayIso, -daysAgo)
                    val cnt = countsByDate[d] ?: 0
                    val fill = when {
                        cnt <= 0 -> emptyColor
                        cnt == 1 -> color.copy(alpha = 0.5f)
                        else -> color
                    }
                    drawRoundRect(
                        color = fill,
                        topLeft = Offset(c * (cellSize + cellGap), r * (cellSize + cellGap)),
                        size = Size(cellSize, cellSize),
                        cornerRadius = CornerRadius(3f, 3f)
                    )
                }
            }
        }
    }
}

@Composable
fun SharedRadarChart(
    slices: List<Pair<String, Double>>,
    color: Color,
    modifier: Modifier = Modifier
) {
    val top = slices.take(6)
    if (top.size < 3) {
        Text("Need at least 3 muscles logged for radar.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val maxVal = (top.maxOfOrNull { it.second } ?: 1.0).coerceAtLeast(1.0)
    val gridColor = MaterialTheme.colorScheme.outline.copy(alpha = 0.4f)
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Canvas(modifier = Modifier.size(160.dp)) {
            val cx = size.width / 2f
            val cy = size.height / 2f
            val radius = (minOf(size.width, size.height) / 2f) - 10f
            val n = top.size
            for (ring in 1..3) {
                val r = radius * (ring / 3f)
                val ringPath = Path()
                for (i in 0 until n) {
                    val angle = (-PI / 2.0 + 2.0 * PI * i / n)
                    val x = cx + (r * cos(angle)).toFloat()
                    val y = cy + (r * sin(angle)).toFloat()
                    if (i == 0) ringPath.moveTo(x, y) else ringPath.lineTo(x, y)
                }
                ringPath.close()
                drawPath(ringPath, color = gridColor, style = Stroke(width = 1.5f))
            }
            val dataPath = Path()
            top.forEachIndexed { i, (_, v) ->
                val frac = (v / maxVal).toFloat().coerceIn(0.1f, 1f)
                val angle = (-PI / 2.0 + 2.0 * PI * i / n)
                val x = cx + (radius * frac * cos(angle)).toFloat()
                val y = cy + (radius * frac * sin(angle)).toFloat()
                if (i == 0) dataPath.moveTo(x, y) else dataPath.lineTo(x, y)
            }
            dataPath.close()
            drawPath(dataPath, color = color.copy(alpha = 0.25f))
            drawPath(dataPath, color = color, style = Stroke(width = 3f))
        }
        Text(
            top.joinToString(" · ") { (m, v) -> "${formatMuscleShort(m)}: ${WorkoutLogic.formatNum(v)}" },
            style = MaterialTheme.typography.labelSmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SharedDonutChart(
    slices: List<Pair<String, Double>>,
    modifier: Modifier = Modifier
) {
    val top = slices.take(6)
    val total = top.sumOf { it.second }.takeIf { it > 0.0 } ?: 0.0
    if (total <= 0.0) {
        Text("No data in selected timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val palette = AppColors.GroupPaletteDark
    Row(modifier = modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
        Canvas(modifier = Modifier.size(104.dp)) {
            var start = -90f
            top.forEachIndexed { idx, (_, v) ->
                val sweep = ((v / total) * 360.0).toFloat()
                drawArc(
                    color = palette[idx % palette.size],
                    startAngle = start,
                    sweepAngle = sweep,
                    useCenter = false,
                    style = Stroke(width = 22f, cap = StrokeCap.Butt)
                )
                start += sweep
            }
        }
        FlowRow(
            modifier = Modifier.weight(1f),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            top.forEachIndexed { idx, (label, v) ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(palette[idx % palette.size]))
                    Text("${formatMuscleShort(label)} (${((v / total) * 100).toInt()}%)", style = MaterialTheme.typography.labelSmall)
                }
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SharedMuscleRingsGrid(weeklyVol: List<SharedMuscleVolumeRow>) {
    FlowRow(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        weeklyVol.take(10).forEach { row ->
            val pct = (row.sets.toFloat() / row.landmark.mrv.coerceAtLeast(1)).coerceIn(0f, 1f)
            val ringColor = when {
                row.sets > row.landmark.mrv -> Color(0xFFEF4444)
                row.sets >= row.landmark.mav -> Color(0xFFEAB308)
                row.sets >= row.landmark.mev -> Color(0xFF22C55E)
                row.sets > 0 -> Color(0xFF38BDF8)
                else -> Color(0xFF64748B)
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(horizontal = 2.dp)) {
                Box(contentAlignment = Alignment.Center, modifier = Modifier.size(50.dp)) {
                    CircularProgressIndicator(
                        progress = { pct },
                        color = ringColor,
                        trackColor = MaterialTheme.colorScheme.outline.copy(alpha = 0.35f),
                        strokeWidth = 5.dp,
                        modifier = Modifier.size(48.dp)
                    )
                    Text("${row.sets}", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
                }
                Text(formatMuscleShort(row.muscle), style = MaterialTheme.typography.labelSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

@Composable
fun SharedBulletMuscleChart(weeklyVol: List<SharedMuscleVolumeRow>) {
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
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(formatMuscleShort(row.muscle), style = MaterialTheme.typography.labelSmall, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.width(82.dp))
                Canvas(modifier = Modifier.weight(1f).height(16.dp)) {
                    val mrvX = (row.landmark.mrv / maxAxis) * size.width
                    val mavX = (row.landmark.mav / maxAxis) * size.width
                    val mevX = (row.landmark.mev / maxAxis) * size.width
                    val valX = ((row.sets.toFloat() / maxAxis) * size.width).coerceAtMost(size.width)
                    drawRoundRect(surfaceVar, Offset.Zero, size, CornerRadius(4.dp.toPx(), 4.dp.toPx()))
                    drawRect(Color(0xFF22C55E).copy(alpha = 0.18f), Offset(mevX, 0f), Size((mavX - mevX).coerceAtLeast(0f), size.height))
                    drawRect(Color(0xFFEAB308).copy(alpha = 0.16f), Offset(mavX, 0f), Size((mrvX - mavX).coerceAtLeast(0f), size.height))
                    if (valX > 0f) {
                        drawRoundRect(barColor, Offset(0f, size.height * 0.22f), Size(valX, size.height * 0.56f), CornerRadius(3.dp.toPx(), 3.dp.toPx()))
                    }
                    drawLine(Color.White.copy(alpha = 0.85f), Offset(mavX, 1f), Offset(mavX, size.height - 1f), strokeWidth = 2.dp.toPx())
                }
                Text("${row.sets}/${row.landmark.mav}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.width(38.dp))
            }
        }
        Text("Shaded: MEV–MAV (green), MAV–MRV (amber) · Tick = MAV", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SharedNightingaleRoseChart(weeklyVol: List<SharedMuscleVolumeRow>) {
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
                drawArc(col.copy(alpha = 0.78f), -90f + idx * sweep, sweep - 2f, useCenter = true, topLeft = Offset(cx - r, cy - r), size = Size(r * 2f, r * 2f))
            }
        }
        FlowRow(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            slices.forEach { row ->
                Text("${formatMuscleShort(row.muscle)}: ${row.sets}/${row.landmark.mav}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
fun SharedParetoChart(items: List<Pair<String, Double>>) {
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
fun SharedIntensityHistogramChart(sets: List<SharedCompletedSetSummary>, cutoff: String?) {
    val buckets = remember(sets, cutoff) {
        val max1RmByEx = hashMapOf<String, Double>()
        for (st in sets) {
            val w = st.weightKg ?: continue
            val r = st.reps ?: continue
            if (w <= 0.0 || r <= 0) continue
            val est = WorkoutLogic.estimate1RmKg(w, r)
            if (est > (max1RmByEx[st.exerciseId] ?: 0.0)) max1RmByEx[st.exerciseId] = est
        }
        val counts = IntArray(5)
        for (st in sets) {
            if (cutoff != null && st.date < cutoff) continue
            val w = st.weightKg ?: continue
            val max1Rm = max1RmByEx[st.exerciseId]?.takeIf { it > 0.0 } ?: continue
            val pct = (w / max1Rm) * 100.0
            val idx = when {
                pct < 60.0 -> 0; pct < 70.0 -> 1; pct < 80.0 -> 2; pct < 90.0 -> 3; else -> 4
            }
            counts[idx]++
        }
        val labels = listOf("<60%", "60–70", "70–80", "80–90", "90%+")
        labels.indices.map { i -> labels[i] to counts[i].toDouble() }
    }
    if (buckets.sumOf { it.second } <= 0.0) {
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
                if (h > 0f) drawRoundRect(barColor, Offset(left, size.height - h), Size(barW, h), CornerRadius(4.dp.toPx(), 4.dp.toPx()))
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceAround) {
            buckets.forEach { (lbl, cnt) -> Text("$lbl (${cnt.roundToInt()})", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant) }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SharedWaffleChart(slices: List<Pair<String, Double>>) {
    val total = slices.sumOf { it.second }.takeIf { it > 0.0 } ?: return
    val colors = listOf(Color(0xFFEF4444), Color(0xFFF0B429), Color(0xFF2EAD6B), Color(0xFF3B82F6))
    val cells = remember(slices) {
        val list = mutableListOf<Color>()
        slices.forEachIndexed { idx, (_, v) ->
            repeat(((v / total) * 100.0).roundToInt()) { if (list.size < 100) list.add(colors[idx % colors.size]) }
        }
        while (list.size < 100) list.add(colors[(slices.size - 1).coerceAtLeast(0) % colors.size])
        list
    }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
            for (r in 0 until 10) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                    for (c in 0 until 10) {
                        Box(modifier = Modifier.weight(1f).height(10.dp).clip(RoundedCornerShape(2.dp)).background(cells[r * 10 + c]))
                    }
                }
            }
        }
        FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            slices.forEachIndexed { idx, (lbl, v) ->
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Canvas(modifier = Modifier.size(8.dp)) { drawCircle(colors[idx % colors.size]) }
                    Text("$lbl ${((v / total) * 100.0).roundToInt()}%", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
fun SharedComboTrendChart(
    linePoints: List<SharedTrendPoint>,
    barPoints: List<SharedTrendPoint>,
    lineLabel: String,
    barLabel: String
) {
    if (linePoints.isEmpty()) return
    val lineColor = MaterialTheme.colorScheme.primary
    val barColor = Color(0xFFF0B429).copy(alpha = 0.45f)
    val gridColor = MaterialTheme.colorScheme.outline
    val minL = linePoints.minOf { it.value }; val maxL = linePoints.maxOf { it.value }
    val spanL = (maxL - minL).takeIf { it > 0.0 } ?: 1.0
    val maxB = barPoints.maxOfOrNull { it.value }?.takeIf { it > 0.0 } ?: 1.0
    val barByDate = remember(barPoints) { barPoints.associate { it.label to it.value } }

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
            Text(linePoints.first().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("$lineLabel vs $barLabel", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(linePoints.last().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
fun SharedWaterfallChart(points: List<SharedTrendPoint>) {
    if (points.size < 2) {
        Text("Need at least 2 sessions for Waterfall deltas.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val recent = points.takeLast(12)
    val deltas = remember(recent) { recent.zipWithNext { a, b -> b.label to (b.value - a.value) } }
    val maxAbs = deltas.maxOf { abs(it.second) }.takeIf { it > 0.0 } ?: 1.0
    val gridColor = MaterialTheme.colorScheme.outline
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Canvas(modifier = Modifier.fillMaxWidth().height(100.dp).padding(vertical = 4.dp)) {
            val midY = size.height / 2f
            drawLine(gridColor, Offset(0f, midY), Offset(size.width, midY), strokeWidth = 1f)
            val slotW = size.width / deltas.size
            val barW = (slotW * 0.58f).coerceAtMost(26.dp.toPx())
            deltas.forEachIndexed { idx, (_, d) ->
                val h = ((abs(d) / maxAbs).toFloat() * (size.height / 2f)).coerceAtLeast(if (d != 0.0) 3.dp.toPx() else 1.dp.toPx())
                val left = idx * slotW + (slotW - barW) / 2f
                val col = if (d >= 0.0) Color(0xFF2EAD6B) else Color(0xFFEF4444)
                val top = if (d >= 0.0) midY - h else midY
                drawRoundRect(col, Offset(left, top), Size(barW, h), CornerRadius(3.dp.toPx(), 3.dp.toPx()))
            }
        }
        val net = recent.last().value - recent.first().value
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(deltas.first().first.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Net: ${if (net >= 0) "+" else ""}${WorkoutLogic.formatNum(net)}", style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.SemiBold)
            Text(deltas.last().first.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
fun SharedBoxRangeChart(sets: List<SharedCompletedSetSummary>, exerciseId: String, metric: String, unit: String, cutoff: String?) {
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
            Triple(d, sorted.first() to sorted.last(), sorted[sorted.size / 2])
        }
    }
    if (sessions.isEmpty()) {
        Text("No sets in this timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val gMin = sessions.minOf { it.second.first }; val gMax = sessions.maxOf { it.second.second }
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
            Text(sessions.first().first.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Range ${WorkoutLogic.formatNum(gMin)}–${WorkoutLogic.formatNum(gMax)} (dot = med)", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(sessions.last().first.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
fun SharedBubbleTrendChart(sets: List<SharedCompletedSetSummary>, exerciseId: String, unit: String, cutoff: String?) {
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
            Text("Size = Volume", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("$unit: ${WorkoutLogic.formatNum(yMin)}–${WorkoutLogic.formatNum(yMax)}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
fun SharedCorrelationMatrixChart(sets: List<SharedCompletedSetSummary>, exerciseId: String, unit: String, cutoff: String?) {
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
            labels.forEach { lbl -> Text(lbl, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f)) }
        }
        labels.forEachIndexed { rIdx, rLbl ->
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(3.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(rLbl, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                labels.indices.forEach { cIdx ->
                    val r = corr(rIdx, cIdx)
                    val bg = when {
                        rIdx == cIdx -> MaterialTheme.colorScheme.surfaceVariant
                        r >= 0 -> Color(0xFF2EAD6B).copy(alpha = (0.15f + 0.65f * r.toFloat()).coerceIn(0.15f, 0.8f))
                        else -> Color(0xFFEF4444).copy(alpha = (0.15f + 0.65f * abs(r).toFloat()).coerceIn(0.15f, 0.8f))
                    }
                    Box(contentAlignment = Alignment.Center, modifier = Modifier.weight(1f).height(26.dp).clip(RoundedCornerShape(4.dp)).background(bg)) {
                        Text(if (rIdx == cIdx) "—" else "${((r * 100).roundToInt() / 100.0)}", style = MaterialTheme.typography.labelSmall)
                    }
                }
            }
        }
    }
}

@Composable
fun SharedLollipopChart(points: List<SharedTrendPoint>) {
    if (points.isEmpty()) return
    val maxVal = points.maxOf { it.value }.takeIf { it > 0.0 } ?: 1.0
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
            Text(points.first().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text("Peak: ${WorkoutLogic.formatNum(maxVal)}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(points.last().label.takeLast(5), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
fun SharedSparklineTableChart(sets: List<SharedCompletedSetSummary>, exMap: Map<String, EngineExerciseDef>, unit: String, cutoff: String?) {
    val rows = remember(sets, exMap, unit, cutoff) {
        val byEx = linkedMapOf<String, MutableList<SharedCompletedSetSummary>>()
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
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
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
                Text("${WorkoutLogic.formatNum(pts.last())} $unit ($sign${WorkoutLogic.formatNum(delta)})", style = MaterialTheme.typography.labelSmall, color = if (delta >= 0) Color(0xFF2EAD6B) else Color(0xFFEF4444))
            }
        }
    }
}

@Composable
fun SharedDumbbellSlopeChart(sets: List<SharedCompletedSetSummary>, exMap: Map<String, EngineExerciseDef>, unit: String, cutoff: String?) {
    val rows = remember(sets, exMap, unit, cutoff) {
        val byEx = linkedMapOf<String, MutableList<SharedCompletedSetSummary>>()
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
        Text("Need at least 2 sessions on an exercise for Start -> Now.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    val gMin = rows.minOf { minOf(it.second, it.third) }; val gMax = rows.maxOf { maxOf(it.second, it.third) }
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
