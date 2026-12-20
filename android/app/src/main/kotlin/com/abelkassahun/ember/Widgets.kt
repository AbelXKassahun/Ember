package com.abelkassahun.ember

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.text.TextPaint
import android.text.TextUtils
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.floor
import kotlin.math.min

/*
 * Widgets can't load custom fonts in TextViews. So every widget draws its
 * text and charts into bitmaps here, in Urbanist, sized to the real widget.
 */

object Widgets {
    fun updateAll(ctx: Context) {
        TodayWidget.update(ctx)
        PulseWidget.update(ctx)
        QuitWidget.update(ctx)
        MomoWidget.update(ctx)
    }

    /** Opens the app, and tells Flutter what to show ("today", "addTask", "plan", "progress", "habit:<id>"). */
    fun openApp(ctx: Context, action: String, code: Int): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_ACTION, action)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** Which page each tap-to-flip widget shows. Kept apart from the app's own data. */
    fun pages(ctx: Context) = ctx.getSharedPreferences("ember_widget_pages", Context.MODE_PRIVATE)

    /** A tap that tells [cls] to show its next page. */
    fun flipIntent(ctx: Context, cls: Class<*>, action: String, id: Int): PendingIntent {
        val i = Intent(ctx, cls).setAction(action).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
        return PendingIntent.getBroadcast(ctx, 200 + id, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    fun ids(ctx: Context, cls: Class<*>): IntArray =
        AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, cls))

    fun listIntent(ctx: Context, kind: String, id: Int): Intent =
        Intent(ctx, WidgetListService::class.java).apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            putExtra("kind", kind)
            data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
        }

    fun shortTime(t: LocalTime): String {
        val h = if (t.hour % 12 == 0) 12 else t.hour % 12
        return "$h:${"%02d".format(t.minute)}${if (t.hour < 12) "a" else "p"}"
    }

    /**
     * Widget size in dp, portrait. Samsung's launcher reports sizes before its own
     * shrink ("hsResizeRatio"), so apply that when it is there.
     */
    fun sizeDp(ctx: Context, id: Int, fallbackW: Float, fallbackH: Float): Pair<Float, Float> {
        val o: Bundle = AppWidgetManager.getInstance(ctx).getAppWidgetOptions(id) ?: return fallbackW to fallbackH
        val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        if (w <= 0 || h <= 0) return fallbackW to fallbackH
        @Suppress("DEPRECATION")
        val ratio = (o.get("hsResizeRatio") as? Number)?.toFloat()?.takeIf { it in 0.5f..1.5f } ?: 1f
        return w * ratio to h * ratio
    }
}

// ======================= Drawing in Urbanist =======================

object Draw {
    private var regular: Typeface? = null
    private var medium: Typeface? = null
    private var bold: Typeface? = null

    fun regular(ctx: Context) = regular ?: ctx.resources.getFont(R.font.urbanist_regular).also { regular = it }
    fun medium(ctx: Context) = medium ?: ctx.resources.getFont(R.font.urbanist_medium).also { medium = it }
    fun bold(ctx: Context) = bold ?: ctx.resources.getFont(R.font.urbanist_bold).also { bold = it }

    /** Pixels per dp we draw at. Capped so bitmaps stay small enough to send to the launcher. */
    fun scale(ctx: Context) = min(ctx.resources.displayMetrics.density, 2f)

    /**
     * A canvas in dp. Opaque bitmaps (RGB_565, half the bytes) when the background is one
     * known color; ARGB when the corners must stay see-through.
     */
    class Pad(ctx: Context, val w: Float, val h: Float, bg: Int?) {
        private val s = scale(ctx)
        val bmp: Bitmap = Bitmap.createBitmap(
            (w * s).toInt().coerceAtLeast(1),
            (h * s).toInt().coerceAtLeast(1),
            if (bg != null) Bitmap.Config.RGB_565 else Bitmap.Config.ARGB_8888,
        ).apply { density = (s * 160).toInt() }
        val c = Canvas(bmp).apply {
            if (bg != null) drawColor(bg)
            scale(s, s)
        }
    }

    fun paint(tf: Typeface, size: Float, color: Int, spacing: Float = 0f) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = tf
        textSize = size
        this.color = color
        letterSpacing = spacing
    }

    /** Draws one line, cut with "…" to fit [maxW]. Returns its width. */
    fun text(c: Canvas, s: String, x: Float, baseline: Float, p: TextPaint, maxW: Float = 10000f, right: Boolean = false): Float {
        val t = TextUtils.ellipsize(s, p, maxW, TextUtils.TruncateAt.END).toString()
        val w = p.measureText(t)
        c.drawText(t, if (right) x - w else x, baseline, p)
        return w
    }

    /** One day in a [grid]: a filled square in [color], or a small dot. [ring] draws an outline on top. */
    class Cell(val color: Int, val dot: Boolean = false, val ring: Int? = null)

    /**
     * Git-style day chart inside the box (x, y, w, h). Weeks are columns,
     * Mon..Sun rows, newest week on the right. [cellOf] says how each day looks.
     * [outline] rings today, when set.
     */
    fun grid(c: Canvas, x: Float, y: Float, w: Float, hgt: Float, maxCell: Float, outline: Int?, cellOf: (LocalDate) -> Cell) {
        val cell = min((hgt / (7f + 6f * 0.28f)), maxCell)
        val gap = cell * 0.28f
        val weeks = floor((w + gap) / (cell + gap)).toInt().coerceAtLeast(1)
        val gridW = weeks * (cell + gap) - gap
        val left = x + (w - gridW) // stick to the right edge
        val top = y + (hgt - (7 * (cell + gap) - gap))
        val today = LocalDate.now()
        val firstMonday = today.minusDays((today.dayOfWeek.value - 1).toLong()).minusWeeks((weeks - 1).toLong())
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        val r = cell * 0.28f
        for (wk in 0 until weeks) for (d in 0 until 7) {
            val day = firstMonday.plusDays((wk * 7 + d).toLong())
            if (day.isAfter(today)) continue
            val cx = left + wk * (cell + gap)
            val cy = top + d * (cell + gap)
            val rect = RectF(cx, cy, cx + cell, cy + cell)
            val k = cellOf(day)
            p.color = k.color
            if (k.dot) c.drawCircle(rect.centerX(), rect.centerY(), cell * 0.16f, p) else c.drawRoundRect(rect, r, r, p)
            if (k.ring != null) {
                val sw = maxOf(1.4f, cell * 0.12f)
                p.style = Paint.Style.STROKE; p.strokeWidth = sw; p.color = k.ring
                val rr = RectF(rect).apply { inset(sw / 2, sw / 2) }
                c.drawRoundRect(rr, r, r, p)
                p.style = Paint.Style.FILL
            }
            if (day == today && outline != null) {
                p.style = Paint.Style.STROKE; p.strokeWidth = 1.2f; p.color = outline
                rect.inset(0.6f, 0.6f)
                c.drawRoundRect(rect, r, r, p)
                p.style = Paint.Style.FILL
            }
        }
    }

    /** A habit's commits: done = [on] (faded when only partly done), missed = [off], not due = a dot. */
    fun commits(c: Canvas, h: Habit, x: Float, y: Float, w: Float, hgt: Float, on: Int, off: Int, maxCell: Float = 14f) {
        val today = LocalDate.now()
        grid(c, x, y, w, hgt, maxCell, if (h.isDone(today)) null else on) { day ->
            val n = h.count(day)
            when {
                n > 0 -> {
                    val part = if (h.isDone(day)) 1f else 0.25f + 0.45f * n / h.perDay
                    Cell((((on ushr 24) * part).toInt() shl 24) or (on and 0xFFFFFF))
                }
                day.isBefore(h.created) || (!h.weekly && !h.isDue(day)) -> Cell(off, dot = true)
                else -> Cell(off)
            }
        }
    }

    fun ring(c: Canvas, cx: Float, cy: Float, radius: Float, stroke: Float, progress: Float, color: Int) {
        val r = RectF(cx - radius, cy - radius, cx + radius, cy + radius)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = stroke }
        p.color = Palette.TRACK
        c.drawOval(r, p)
        if (progress > 0f) {
            p.color = color
            p.strokeCap = Paint.Cap.ROUND
            c.drawArc(r, -90f, 360f * progress.coerceAtMost(1f), false, p)
        }
    }

    /** A line of centered muted text, for empty states. */
    fun note(ctx: Context, w: Float, h: Float, line: String, bg: Int): Bitmap {
        val pad = Pad(ctx, w, h, bg)
        val p = paint(medium(ctx), 13f, Palette.MUTED)
        val tw = p.measureText(line)
        pad.c.drawText(line, (w - tw) / 2, h / 2 + 4f, p)
        return pad.bmp
    }
}

// ======================= Today: tick tasks and habits =======================

class TodayWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) = update(ctx)

    companion object {
        const val PAD = 8f

        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, TodayWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            val s = Data.load(ctx)
            val today = LocalDate.now()
            val (done, total) = s.score(today)
            for (id in ids) {
                val (w, h) = Widgets.sizeDp(ctx, id, 350f, 300f)
                val rv = RemoteViews(ctx.packageName, R.layout.widget_today)
                val emptyLine = if (total > 0 && done == total) "All done today. Nice." else "Nothing for today"
                rv.setImageViewBitmap(R.id.empty, Draw.note(ctx, w - 2 * PAD, h - 2 * PAD, emptyLine, Palette.BG))
                rv.setRemoteAdapter(R.id.list, Widgets.listIntent(ctx, "today", id))
                rv.setEmptyView(R.id.list, R.id.empty)
                val toggle = PendingIntent.getBroadcast(
                    ctx, 100,
                    Intent(ctx, ActionReceiver::class.java).setAction(ActionReceiver.ACTION_TOGGLE),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
                )
                rv.setPendingIntentTemplate(R.id.list, toggle)
                rv.setOnClickPendingIntent(R.id.empty, Widgets.openApp(ctx, "addTask", 13))
                mgr.updateAppWidget(id, rv)
            }
            mgr.notifyAppWidgetViewDataChanged(ids, R.id.list)
        }
    }
}

// ======================= Habit commits: one swipeable card per habit =======================

class PulseWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) = update(ctx)

    override fun onReceive(ctx: Context, intent: Intent) {
        if (intent.action == ACTION_FLIP) {
            val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0)
            val prefs = pages(ctx)
            prefs.edit().putInt("page_$id", prefs.getInt("page_$id", 0) + 1).apply()
            update(ctx)
            return
        }
        super.onReceive(ctx, intent)
    }

    override fun onDeleted(ctx: Context, ids: IntArray) {
        val e = pages(ctx).edit()
        for (id in ids) e.remove("page_$id")
        e.apply()
    }

    companion object {
        const val ACTION_FLIP = "com.abelkassahun.ember.FLIP"

        private fun pages(ctx: Context) = Widgets.pages(ctx)

        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, PulseWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            // Slipping habits first, so the ones you are dodging come up first.
            val habits = Data.load(ctx).habits.sortedWith(
                compareByDescending<Habit> { it.currentStreak() == 0 && it.slipping() >= 2 }.thenByDescending { it.currentStreak() },
            )
            for (id in ids) {
                val (w, h) = Widgets.sizeDp(ctx, id, 350f, 180f)
                val rv = RemoteViews(ctx.packageName, R.layout.widget_pulse)
                if (habits.isEmpty()) {
                    rv.setImageViewBitmap(R.id.page, Draw.note(ctx, w, h, "Add your first habit in Ember", Palette.BG))
                    rv.setOnClickPendingIntent(R.id.root, Widgets.openApp(ctx, "addHabit", 23))
                } else {
                    val i = Math.floorMod(pages(ctx).getInt("page_$id", 0), habits.size)
                    rv.setImageViewBitmap(R.id.page, card(ctx, w, h, habits[i], i, habits.size))
                    val flip = Intent(ctx, PulseWidget::class.java)
                        .setAction(ACTION_FLIP)
                        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                    rv.setOnClickPendingIntent(
                        R.id.root,
                        PendingIntent.getBroadcast(ctx, 200 + id, flip, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
                    )
                }
                mgr.updateAppWidget(id, rv)
            }
        }

        /**
         * One full-size habit page: "1 OF 3" and the name on the left, the streak big on the
         * right, and the commit chart filling everything below.
         */
        fun card(ctx: Context, w: Float, h: Float, habit: Habit, index: Int, count: Int): Bitmap {
            val pad = Draw.Pad(ctx, w, h, Palette.BG)
            val c = pad.c
            val m = 14f // inner margin
            val iw = w - 2 * m
            c.translate(m, m)
            val streak = habit.currentStreak()
            val slip = habit.slipping()
            val bad = streak == 0 && slip >= 2
            val accent = if (bad) Palette.RUST else Palette.ORANGE

            // Right: streak number + label.
            val num = Draw.paint(Draw.regular(ctx), 40f, accent)
            val numW = Draw.text(c, if (bad) "−$slip" else "$streak", iw, 34f, num, right = true)
            val label = (if (bad) "${habit.unit}S SKIPPED" else "${habit.unit} STREAK").uppercase()
            val lp = Draw.paint(Draw.bold(ctx), 9f, accent, 0.1f)
            Draw.text(c, label, iw, 47f, lp, right = true)
            val rightW = maxOf(numW, lp.measureText(label)) + 12f

            // Left: page, name, small facts.
            val caps = Draw.paint(Draw.bold(ctx), 9.5f, Palette.MUTED, 0.1f)
            Draw.text(c, if (count > 1) "${index + 1} OF $count  ·  TAP FOR NEXT" else "HABIT", 0f, 8f, caps)
            Draw.text(c, habit.name, 0f, 29f, Draw.paint(Draw.bold(ctx), 18f, Palette.INK), iw - rightW)
            val facts = "best ${habit.bestStreak()} · ${(habit.rate() * 100).toInt()}% last 30 days"
            Draw.text(c, facts, 0f, 46f, Draw.paint(Draw.medium(ctx), 11f, Palette.MUTED), iw - rightW)

            // Commit chart fills the rest, edge to edge.
            val top = 58f
            val gh = h - 2 * m - top
            if (gh > 20f) Draw.commits(c, habit, 0f, top, iw, gh, Palette.strong(habit.color), Palette.TRACK, maxCell = 40f)
            return pad.bmp
        }
    }
}

// ======================= Time since: one quit per page, tap to flip =======================

class QuitWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) = update(ctx)

    override fun onReceive(ctx: Context, intent: Intent) {
        if (intent.action == ACTION_FLIP) {
            val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0)
            val prefs = Widgets.pages(ctx)
            prefs.edit().putInt("page_$id", prefs.getInt("page_$id", 0) + 1).apply()
            update(ctx)
            return
        }
        super.onReceive(ctx, intent)
    }

    override fun onDeleted(ctx: Context, ids: IntArray) {
        val e = Widgets.pages(ctx).edit()
        for (id in ids) e.remove("page_$id")
        e.apply()
    }

    companion object {
        const val ACTION_FLIP = "com.abelkassahun.ember.FLIP_QUIT"

        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, QuitWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            val quits = Data.load(ctx).quits
            for (id in ids) {
                val (w, h) = Widgets.sizeDp(ctx, id, 350f, 180f)
                val rv = RemoteViews(ctx.packageName, R.layout.widget_pulse)
                if (quits.isEmpty()) {
                    rv.setImageViewBitmap(R.id.page, Draw.note(ctx, w, h, "Quitting something? Tap to add it", Palette.BG))
                    rv.setOnClickPendingIntent(R.id.root, Widgets.openApp(ctx, "addQuit", 24))
                } else {
                    val i = Math.floorMod(Widgets.pages(ctx).getInt("page_$id", 0), quits.size)
                    rv.setImageViewBitmap(R.id.page, card(ctx, w, h, quits[i], i, quits.size))
                    rv.setOnClickPendingIntent(R.id.root, Widgets.flipIntent(ctx, QuitWidget::class.java, ACTION_FLIP, id))
                }
                mgr.updateAppWidget(id, rv)
            }
        }

        private fun span(d: java.time.Duration): String = when {
            d.toDays() > 0 -> "${d.toDays()}d ${d.toHours() % 24}h"
            d.toHours() > 0 -> "${d.toHours()}h ${d.toMinutes() % 60}m"
            else -> "${d.toMinutes()}m"
        }

        /** One quit: name on the left, days clean big on the right, clean/slip chart below. */
        fun card(ctx: Context, w: Float, h: Float, q: Quit, index: Int, count: Int): Bitmap {
            val pad = Draw.Pad(ctx, w, h, Palette.BG)
            val c = pad.c
            val m = 14f
            val iw = w - 2 * m
            c.translate(m, m)
            val e = q.elapsed()
            val accent = Palette.strong(q.color)

            val num = Draw.paint(Draw.regular(ctx), 40f, accent)
            val numW = Draw.text(c, "${e.toDays()}", iw, 34f, num, right = true)
            val label = if (e.toDays() == 1L) "DAY CLEAN" else "DAYS CLEAN"
            val lp = Draw.paint(Draw.bold(ctx), 9f, accent, 0.1f)
            Draw.text(c, label, iw, 47f, lp, right = true)
            val rightW = maxOf(numW, lp.measureText(label)) + 12f

            val caps = Draw.paint(Draw.bold(ctx), 9.5f, Palette.MUTED, 0.1f)
            Draw.text(c, if (count > 1) "${index + 1} OF $count  ·  TAP FOR NEXT" else "QUITTING", 0f, 8f, caps)
            Draw.text(c, q.shownName, 0f, 29f, Draw.paint(Draw.bold(ctx), 18f, Palette.INK), iw - rightW)
            val facts = "${e.toHours() % 24}h ${e.toMinutes() % 60}m · best ${span(q.best())}"
            Draw.text(c, facts, 0f, 46f, Draw.paint(Draw.medium(ctx), 11f, Palette.MUTED), iw - rightW)

            val top = 58f
            val gh = h - 2 * m - top
            val startDay = q.since.toLocalDate()
            if (gh > 20f) Draw.grid(c, 0f, top, iw, gh, 40f, accent) { d ->
                when {
                    d.isBefore(startDay) -> Draw.Cell(Palette.TRACK, dot = true)
                    q.slippedOn(d) -> Draw.Cell(Palette.TRACK, ring = Palette.RUST)
                    else -> Draw.Cell(accent)
                }
            }
            return pad.bmp
        }
    }
}

// ======================= Day score: ring + numbers =======================

class MomoWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) = update(ctx)

    companion object {
        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, MomoWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            val s = Data.load(ctx)
            for (id in ids) {
                val (w, h) = Widgets.sizeDp(ctx, id, 170f, 170f)
                val rv = RemoteViews(ctx.packageName, R.layout.widget_momo)
                rv.setImageViewBitmap(R.id.img, draw(ctx, w - 12f, h - 12f, s))
                rv.setOnClickPendingIntent(R.id.root, Widgets.openApp(ctx, "progress", 31))
                mgr.updateAppWidget(id, rv)
            }
        }

        private fun draw(ctx: Context, w: Float, h: Float, s: State): Bitmap {
            val pad = Draw.Pad(ctx, w, h, Palette.BG)
            val c = pad.c
            val today = LocalDate.now()
            val (done, total) = s.score(today)
            val p = s.progress(today)
            val slipping = s.habits.count { it.slipping() >= 3 }
            val foot = 18f
            val radius = min(w, h - foot) / 2f - 2f
            val cx = w / 2f
            val cy = radius + 2f
            Draw.ring(c, cx, cy, radius, radius * 0.16f, p, Palette.ORANGE)
            val big = Draw.paint(Draw.regular(ctx), radius * 0.55f, Palette.INK)
            val pct = "${(p * 100).toInt()}"
            val pw = big.measureText(pct)
            val small = Draw.paint(Draw.regular(ctx), radius * 0.3f, Palette.MUTED)
            val sw = small.measureText("%")
            c.drawText(pct, cx - (pw + sw) / 2, cy + radius * 0.12f, big)
            c.drawText("%", cx - (pw + sw) / 2 + pw, cy + radius * 0.12f, small)
            val caps = Draw.paint(Draw.bold(ctx), 9f, Palette.MUTED, 0.1f)
            val under = "$done OF $total"
            c.drawText(under, cx - caps.measureText(under) / 2, cy + radius * 0.38f, caps)

            val line = if (slipping > 0) "$slipping SLIPPING · ${s.dayStreak()} DAY STREAK" else "${s.dayStreak()} DAY STREAK"
            val lp = Draw.paint(Draw.bold(ctx), 10.5f, if (slipping > 0) Palette.RUST else Palette.ORANGE, 0.1f)
            Draw.text(c, line, cx - min(lp.measureText(line), w) / 2, h - 3f, lp, w)
            return pad.bmp
        }
    }
}

// ======================= Rows for the Today widget =======================

class WidgetListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = RowFactory(
        applicationContext,
        intent.getStringExtra("kind") ?: "today",
        intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0),
    )
}

class RowFactory(private val ctx: Context, private val kind: String, private val widgetId: Int) :
    RemoteViewsService.RemoteViewsFactory {
    private class Row(
        val kind: String, val id: String, val title: String, val sub: String, val bad: Boolean, val done: Boolean,
        val count: Int = 0, val of: Int = 1,
    )

    private var rows = listOf<Row>()

    override fun onCreate() {}
    override fun onDestroy() {}

    override fun onDataSetChanged() {
        val s = Data.load(ctx)
        val today = LocalDate.now()
        val hs = s.dueOn(today).map { h ->
            val streak = h.currentStreak()
            val slip = h.slipping()
            val bits = buildList {
                h.reminder?.let { add(Widgets.shortTime(it) + if (h.reminders.size > 1) " +${h.reminders.size - 1}" else "") }
                if (h.weekly) add("${h.doneInWeek(today)}/${h.perWeek} this week")
            }
            val time = if (bits.isEmpty()) "" else bits.joinToString(" · ") + " · "
            val (sub, bad) = when {
                streak > 0 -> "$time$streak ${h.unit} streak" to false
                slip >= 2 -> "${time}skipped $slip ${h.unit}s" to true
                else -> "${time}habit" to false
            }
            Row("habit", h.id, h.name, sub, bad, h.isDone(today), h.count(today), h.perDay)
        }
        val ts = s.tasksOn(today).map { t ->
            val time = t.time?.let { Widgets.shortTime(it) + " · " } ?: ""
            Row("task", t.id, t.title, time + t.note.ifEmpty { "task" }, false, t.done)
        }
        // Open things first, done things sink to the bottom.
        rows = (hs + ts).sortedBy { it.done }
    }

    override fun getCount() = rows.size

    override fun getViewAt(position: Int): RemoteViews = todayRow(position)

    private fun todayRow(i: Int): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_today_item)
        val r = rows.getOrNull(i) ?: return rv
        val (w, _) = Widgets.sizeDp(ctx, widgetId, 350f, 300f)
        rv.setImageViewBitmap(R.id.img, row(w - 2 * TodayWidget.PAD, r))
        rv.setOnClickFillInIntent(R.id.row, Intent().putExtra("kind", r.kind).putExtra("id", r.id))
        return rv
    }

    /** A rounded row: title, a small line under it, and a round check on the right. Orange when done. */
    private fun row(w: Float, r: Row): Bitmap {
        val h = 50f
        val pad = Draw.Pad(ctx, w, h, null)
        val c = pad.c
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = if (r.done) Palette.ORANGE else Palette.CARD }
        c.drawRoundRect(RectF(0f, 0f, w, h), 18f, 18f, bg)
        val ink = if (r.done) Palette.ON_ORANGE else Palette.INK
        val sub = when {
            r.done -> 0x991A0C03.toInt()
            r.bad -> Palette.RUST
            else -> Palette.MUTED
        }
        val textW = w - 14f - 52f
        Draw.text(c, r.title, 14f, 22f, Draw.paint(Draw.bold(ctx), 14.5f, ink), textW)
        Draw.text(c, r.sub, 14f, 38f, Draw.paint(Draw.medium(ctx), 11f, sub), textW)

        // Check circle.
        val cx = w - 26f
        val cy = h / 2
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        if (r.done) {
            p.color = 0x1F1A0C03
            c.drawCircle(cx, cy, 15f, p)
            p.color = Palette.ON_ORANGE
            p.style = Paint.Style.STROKE
            p.strokeWidth = 2.2f
            p.strokeCap = Paint.Cap.ROUND
            p.strokeJoin = Paint.Join.ROUND
            c.drawPath(Path().apply { moveTo(cx - 5f, cy + 0.2f); lineTo(cx - 1.6f, cy + 3.6f); lineTo(cx + 5f, cy - 3f) }, p)
        } else if (r.count > 0) {
            // Partly done, like 1 of 3: a ring that fills up, and the count inside.
            p.color = Palette.RAISED
            c.drawCircle(cx, cy, 15f, p)
            p.style = Paint.Style.STROKE
            p.strokeWidth = 2.2f
            p.strokeCap = Paint.Cap.ROUND
            p.color = Palette.ORANGE
            c.drawArc(RectF(cx - 14f, cy - 14f, cx + 14f, cy + 14f), -90f, 360f * r.count / r.of, false, p)
            p.style = Paint.Style.FILL
            val np = Draw.paint(Draw.bold(ctx), 9.5f, Palette.INK)
            val label = "${r.count}/${r.of}"
            Draw.text(c, label, cx - np.measureText(label) / 2, cy + 3.4f, np)
        } else {
            p.color = Palette.RAISED
            c.drawCircle(cx, cy, 15f, p)
            p.color = Palette.ORANGE
            c.drawCircle(cx, cy, 4f, p)
        }
        return pad.bmp
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount() = 1
    override fun getItemId(position: Int): Long =
        rows.getOrNull(position)?.let { (it.kind + it.id).hashCode().toLong() } ?: position.toLong()

    override fun hasStableIds() = true
}
