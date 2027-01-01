package com.careycarroll.fitness_trainer.widgets

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import kotlin.math.max

/**
 * Lightweight Canvas bitmap renderers for crisp anti-aliased graphics
 * inside Android RemoteViews.
 *
 * IMPORTANT: Never bake text into stretched (`fitXY`) bitmaps — all widget
 * labels and numbers are rendered by native Android `TextView`s so typography
 * stays razor-sharp across phone and tablet resizes.
 */
object WidgetCanvasRenderer {

    private val GREEN = Color.parseColor("#FF3FB950")

    /**
     * Strictly 1:1 square progress ring rendered in a square `fitCenter` ImageView.
     */
    fun renderProgressRing(
        completed: Int,
        target: Int,
        theme: WidgetTheme,
        sizePx: Int = 180,
    ): Bitmap {
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val hitTarget = target > 0 && completed >= target
        val ringColor = if (hitTarget) GREEN else theme.accent
        val progress = if (target > 0) (completed.toFloat() / target.toFloat()).coerceIn(0f, 1f) else 0f

        val stroke = sizePx * 0.12f
        val pad = stroke / 2f + 4f
        val rect = RectF(pad, pad, sizePx - pad, sizePx - pad)

        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            color = theme.surfaceVariant
        }
        canvas.drawOval(rect, trackPaint)

        if (progress > 0f) {
            val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = stroke
                strokeCap = Paint.Cap.ROUND
                color = ringColor
            }
            canvas.drawArc(rect, -90f, 360f * progress, false, arcPaint)
        }

        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = ringColor
            textSize = sizePx * 0.27f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val label = "$completed/$target"
        val baseline = (sizePx / 2f) - ((textPaint.descent() + textPaint.ascent()) / 2f)
        canvas.drawText(label, sizePx / 2f, baseline, textPaint)
        return bmp
    }

    /**
     * Pure rounded horizontal progress bar (no text) for macro rows.
     */
    fun renderSingleBar(
        ratio: Float,
        fillColor: Int,
        theme: WidgetTheme,
        widthPx: Int = 360,
        heightPx: Int = 16,
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val r = heightPx / 2f

        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = theme.surfaceVariant
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(RectF(0f, 0f, widthPx.toFloat(), heightPx.toFloat()), r, r, trackPaint)

        val clamped = ratio.coerceIn(0f, 1f)
        if (clamped > 0f) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = fillColor
                style = Paint.Style.FILL
            }
            val fillW = max(heightPx.toFloat(), widthPx * clamped)
            canvas.drawRoundRect(RectF(0f, 0f, fillW, heightPx.toFloat()), r, r, fillPaint)
        }
        return bmp
    }

    /**
     * Pure rounded MEV/MAV/MRV horizontal progress bar (no text) with crisp
     * vertical MEV and MAV reference ticks.
     */
    fun renderMevMrvSingleBar(
        sets: Double,
        mev: Int,
        mav: Int,
        mrv: Int,
        zoneColor: Int,
        theme: WidgetTheme,
        widthPx: Int = 360,
        heightPx: Int = 16,
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val r = heightPx / 2f

        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = theme.surfaceVariant
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(RectF(0f, 0f, widthPx.toFloat(), heightPx.toFloat()), r, r, trackPaint)

        val cap = max(mrv.toFloat(), 1f)
        val fillRatio = (sets.toFloat() / cap).coerceIn(0f, 1f)
        if (fillRatio > 0f) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = zoneColor
                style = Paint.Style.FILL
            }
            val fillW = max(heightPx.toFloat(), widthPx * fillRatio)
            canvas.drawRoundRect(RectF(0f, 0f, fillW, heightPx.toFloat()), r, r, fillPaint)
        }

        val tickPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = theme.onSurface
            strokeWidth = 3f
            alpha = 175
        }
        val mevX = (mev.toFloat() / cap).coerceIn(0.05f, 0.95f) * widthPx
        val mavX = (mav.toFloat() / cap).coerceIn(0.05f, 0.95f) * widthPx
        canvas.drawLine(mevX, 0f, mevX, heightPx.toFloat(), tickPaint)
        canvas.drawLine(mavX, 0f, mavX, heightPx.toFloat(), tickPaint)
        return bmp
    }

    /**
     * Bodyweight trend sparkline rendered in a `fitCenter` ImageView.
     */
    fun renderSparkline(
        points: List<Double>,
        theme: WidgetTheme,
        widthPx: Int = 280,
        heightPx: Int = 88,
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        if (points.size < 2) {
            val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = theme.surfaceVariant
                strokeWidth = 4f
            }
            canvas.drawLine(12f, heightPx / 2f, widthPx - 12f, heightPx / 2f, linePaint)
            return bmp
        }

        val minV = points.minOrNull() ?: 0.0
        val maxV = points.maxOrNull() ?: 1.0
        val span = max(0.5, maxV - minV)
        val padX = 12f
        val padY = 12f
        val usableW = widthPx - padX * 2f
        val usableH = heightPx - padY * 2f

        val path = Path()
        var lastX = padX
        var lastY = heightPx / 2f
        points.forEachIndexed { i, v ->
            val x = padX + (i.toFloat() / (points.size - 1).toFloat()) * usableW
            val norm = ((v - minV) / span).toFloat()
            val y = (heightPx - padY) - (norm * usableH)
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
            lastX = x
            lastY = y
        }

        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = GREEN
            style = Paint.Style.STROKE
            strokeWidth = 5f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        canvas.drawPath(path, strokePaint)

        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = GREEN
            style = Paint.Style.FILL
        }
        canvas.drawCircle(lastX, lastY, 7f, dotPaint)
        return bmp
    }
}
