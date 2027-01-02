package com.personal.qada_tracker

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.util.Log
import kotlin.math.ceil

internal enum class WidgetIcon { CHECK, CROSS, CIRCLE, DOT, DASH }
internal class WidgetLine(val text: String, val size: Float, val color: Int, val weight: Int = 400, val spacing: Float = 0f)

/**
 * Draws the widgets' text and marks. Launchers ignore an app's own fonts in
 * RemoteViews, so the app's font reaches the home screen as small pictures.
 */
internal class WidgetArt(private val context: Context) {
    private val density = context.resources.displayMetrics.density
    // Follows larger system text a little. A label that no longer fits is shrunk by its view.
    private val textScale = context.resources.configuration.fontScale.coerceIn(1f, 1.25f)

    private fun paint(line: WidgetLine, scale: Float) = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        typeface = font(context, line.weight)
        textSize = line.size * scale
        letterSpacing = line.spacing / line.size
        color = line.color
    }

    private fun bitmap(width: Float, height: Float, draw: Canvas.() -> Unit): Bitmap =
        Bitmap.createBitmap(ceil(width).toInt().coerceAtLeast(1), ceil(height).toInt().coerceAtLeast(1), Bitmap.Config.ARGB_8888).apply {
            // Each picture then takes its designed size in dp, whatever the screen.
            density = context.resources.displayMetrics.densityDpi
            Canvas(this).draw()
        }

    /**
     * An optional mark above lines of text. Labels side by side pass the same [room],
     * the widest text among them, so that they all shrink alike on a narrow widget.
     */
    fun label(lines: List<WidgetLine>, icon: WidgetIcon? = null, iconSize: Float = 0f, iconColor: Int = 0, gap: Float = 0f,
              centered: Boolean = true, room: List<String> = emptyList()): Bitmap {
        val scale = density * textScale
        val paints = lines.map { paint(it, scale) }
        val widths = lines.indices.map { paints[it].measureText(lines[it].text) }
        val heights = lines.map { it.size * LINE * scale }
        val mark = if (icon == null) 0f else iconSize * density
        val space = if (icon == null) 0f else gap * density
        val widest = lines.indices.maxOfOrNull { paints[it].measureText(room.getOrElse(it) { "" }) } ?: 0f
        val width = maxOf(widths.maxOrNull() ?: 0f, mark, widest)
        return bitmap(width, mark + space + heights.sum()) {
            if (icon != null) draw(icon, (width - mark) / 2, 0f, mark, iconColor)
            var top = mark + space
            for (i in lines.indices) {
                val metrics = paints[i].fontMetrics
                val baseline = top + (heights[i] - metrics.ascent - metrics.descent) / 2
                drawText(lines[i].text, if (centered) (width - widths[i]) / 2 else 0f, baseline, paints[i])
                top += heights[i]
            }
        }
    }

    fun icon(icon: WidgetIcon, size: Float, color: Int): Bitmap {
        val side = size * density // Inside the drawing block, density is the canvas's.
        return bitmap(side, side) { draw(icon, 0f, 0f, side, color) }
    }

    private fun Canvas.draw(icon: WidgetIcon, left: Float, top: Float, size: Float, tint: Int) {
        val unit = size / 24
        fun x(v: Float) = left + v * unit
        fun y(v: Float) = top + v * unit
        val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = tint; style = Paint.Style.STROKE; strokeWidth = 2.8f * unit
            strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND
        }
        when (icon) {
            WidgetIcon.CHECK -> drawPath(Path().apply { moveTo(x(5f), y(12.5f)); lineTo(x(9.6f), y(17.1f)); lineTo(x(19f), y(7.5f)) }, pen)
            WidgetIcon.CROSS -> { drawLine(x(7f), y(7f), x(17f), y(17f), pen); drawLine(x(17f), y(7f), x(7f), y(17f), pen) }
            WidgetIcon.CIRCLE -> drawCircle(x(12f), y(12f), 8 * unit, pen)
            WidgetIcon.DASH -> drawLine(x(7f), y(12f), x(17f), y(12f), pen)
            WidgetIcon.DOT -> drawCircle(x(12f), y(12f), 3 * unit, pen.apply { style = Paint.Style.FILL })
        }
    }

    /** Five segments clockwise from the top, with the current prayer in the middle. */
    fun ring(segments: List<Int>, lines: List<WidgetLine>): Bitmap {
        // The ring grows with its widget, so it is drawn larger than its usual size.
        val unit = density * 1.4f
        return bitmap(180 * unit, 180 * unit) {
            val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 20 * unit }
            val circle = RectF(22 * unit, 22 * unit, 158 * unit, 158 * unit)
            segments.forEachIndexed { i, color -> drawArc(circle, -90 + i * 72 + 2f, 68f, false, pen.apply { this.color = color }) }
            val scale = unit * textScale.coerceAtMost(1.1f)
            var top = 90 * unit - lines.sumOf { (it.size * LINE * scale).toDouble() }.toFloat() / 2
            for (line in lines) {
                val paint = paint(line, scale)
                val height = line.size * LINE * scale
                val baseline = top + (height - paint.fontMetrics.ascent - paint.fontMetrics.descent) / 2
                drawText(line.text, 90 * unit - paint.measureText(line.text) / 2, baseline, paint)
                top += height
            }
        }
    }

    companion object {
        private const val LINE = 1.22f
        private val fonts = mutableMapOf<Int, Typeface>()

        /** Flutter already packs the font in the app, so it is not stored twice. */
        internal var load: (Context, String) -> Typeface = { context, file ->
            Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$file")
        }

        @Synchronized
        private fun font(context: Context, weight: Int): Typeface = fonts.getOrPut(weight) {
            val file = when { weight >= 800 -> "HostGrotesk-ExtraBold.ttf"; weight >= 700 -> "HostGrotesk-Bold.ttf"; else -> "HostGrotesk-Regular.ttf" }
            try { load(context, file) } catch (error: Exception) {
                Log.w("PrayerWidget", "Widget font unavailable", error)
                if (weight >= 700) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            }
        }
    }
}
