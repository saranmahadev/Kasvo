package dev.kasvo.kasvo

import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import java.io.ByteArrayOutputStream

// A4 at 72 dots an inch.
private const val WIDTH = 595
private const val HEIGHT = 842
private const val EDGE = 40

/** Draws the lines of a report onto as many pages as they need. */
fun renderPdf(blocks: List<Map<String, Any?>>): ByteArray {
    val document = PdfDocument()
    var number = 0
    var page: PdfDocument.Page? = null
    var y = 0

    fun canvas(needed: Int): Canvas {
        if (page == null || y + needed > HEIGHT - EDGE) {
            page?.let { document.finishPage(it) }
            number++
            page = document.startPage(PdfDocument.PageInfo.Builder(WIDTH, HEIGHT, number).create())
            y = EDGE
        }
        return page!!.canvas
    }

    fun paint(size: Float, bold: Boolean, color: Int) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        textSize = size
        typeface = Typeface.create(Typeface.SANS_SERIF, if (bold) Typeface.BOLD else Typeface.NORMAL)
        this.color = color
    }

    // Android shapes Tamil and other scripts correctly here.
    fun layout(text: String, paint: TextPaint, width: Int, align: Layout.Alignment) =
        StaticLayout.Builder.obtain(text, 0, text.length, paint, width).setAlignment(align).build()

    fun draw(canvas: Canvas, text: StaticLayout, x: Int, top: Int) {
        canvas.save()
        canvas.translate(x.toFloat(), top.toFloat())
        text.draw(canvas)
        canvas.restore()
    }

    val ink = 0xFF123C32.toInt()
    val muted = 0xFF55645E.toInt()
    val line = Paint().apply { color = 0xFFDDE5DF.toInt() }
    val full = WIDTH - 2 * EDGE
    for (block in blocks) {
        val style = block["style"] as String
        if (style == "image") {
            val bytes = block["bytes"] as ByteArray
            val image = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: continue
            val scale = minOf(1f, 240f / image.width, 320f / image.height)
            val w = (image.width * scale).toInt()
            val h = (image.height * scale).toInt()
            canvas(h + 12).drawBitmap(image, null, Rect(EDGE, y, EDGE + w, y + h), null)
            y += h + 12
            continue
        }
        val a = block["a"] as String
        val b = block["b"] as String
        val paint = when (style) {
            "title" -> paint(20f, true, ink)
            "heading" -> paint(13f, true, ink)
            "note" -> paint(10f, false, muted)
            else -> paint(11f, false, ink)
        }
        val right = if (b.isEmpty()) 0 else 140
        val left = layout(a, paint, full - right, Layout.Alignment.ALIGN_NORMAL)
        val top = if (style == "heading") 14 else 4
        val height = left.height + top + 4
        val canvas = canvas(height)
        draw(canvas, left, EDGE, y + top)
        if (right > 0) {
            draw(canvas, layout(b, paint, right, Layout.Alignment.ALIGN_OPPOSITE), WIDTH - EDGE - right, y + top)
        }
        y += height
        if (style == "row") canvas.drawLine(EDGE.toFloat(), y.toFloat(), (WIDTH - EDGE).toFloat(), y.toFloat(), line)
    }
    canvas(0)
    document.finishPage(page)
    val out = ByteArrayOutputStream()
    document.writeTo(out)
    document.close()
    return out.toByteArray()
}
