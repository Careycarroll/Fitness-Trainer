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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.unit.dp
import com.careycarroll.fitnesstrainer.domain.DateHelper
import com.careycarroll.fitnesstrainer.domain.WorkoutLogic
import com.careycarroll.fitnesstrainer.ui.theme.AppColors
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

data class SharedTrendPoint(val label: String, val value: Double)

@Composable
fun SharedLineChart(
    points: List<SharedTrendPoint>,
    color: Color,
    unitSuffix: String = "",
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
            if (coords.size >= 2) {
                val path = Path().apply {
                    moveTo(coords.first().x, coords.first().y)
                    for (i in 1 until coords.size) lineTo(coords[i].x, coords[i].y)
                }
                drawPath(path, color = color, style = Stroke(width = 4f, cap = StrokeCap.Round, join = StrokeJoin.Round))
            }
            coords.forEach { c ->
                drawCircle(color = color, radius = 5f, center = c)
            }
        }
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(points.first().label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(points.last().label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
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
            Text(points.first().label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(points.last().label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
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
            top.joinToString(" · ") { (m, v) -> "${m.replace('_', ' ')}: ${WorkoutLogic.formatNum(v)}" },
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
        Text("No muscle data in selected timeframe.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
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
                    Text(
                        "${label.replace('_', ' ')} (${((v / total) * 100).toInt()}%)",
                        style = MaterialTheme.typography.labelSmall
                    )
                }
            }
        }
    }
}
