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
        MomoWidget.update(ctx)
    }

    /** Opens the app, and tells Flutter what to show ("today", "addTask", "plan", "progress", "habit:<id>"). */
    fun openApp(ctx: Context, action: String, code: Int): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_ACTION, action)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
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

    /**
     * Git-style commit chart for one habit inside the box (x, y, w, h).
     * Weeks are columns, Mon..Sun rows, newest week on the right.
     */
    fun commits(c: Canvas, h: Habit, x: Float, y: Float, w: Float, hgt: Float, on: Int, off: Int, maxCell: Float = 14f) {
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
            when {
                h.isDone(day) -> { p.color = on; c.drawRoundRect(rect, r, r, p) }
                day.isBefore(h.created) || !h.isDue(day) -> { p.color = off; c.drawCircle(rect.centerX(), rect.centerY(), cell * 0.16f, p) }
                else -> { p.color = off; c.drawRoundRect(rect, r, r, p) }
            }
            if (day == today && !h.isDone(day)) {
                p.style = Paint.Style.STROKE; p.strokeWidth = 1.2f; p.color = on
                rect.inset(0.6f, 0.6f)
                c.drawRoundRect(rect, r, r, p)
                p.style = Paint.Style.FILL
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
        const val PAD = 14f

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
                rv.setImageViewBitmap(R.id.header, header(ctx, w - 2 * PAD - 46f, done, total, s.dayStreak()))
                rv.setProgressBar(R.id.bar, 100, if (total == 0) 0 else done * 100 / total, false)
                val emptyLine = if (total > 0 && done == total) "All done today. Nice." else "Nothing for today. Tap + to add."
                rv.setImageViewBitmap(R.id.empty, Draw.note(ctx, w - 2 * PAD, (h - 120f).coerceAtLeast(40f), emptyLine, Palette.BG))
                rv.setRemoteAdapter(R.id.list, Widgets.listIntent(ctx, "today", id))
                rv.setEmptyView(R.id.list, R.id.empty)
                val toggle = PendingIntent.getBroadcast(
                    ctx, 100,
                    Intent(ctx, ActionReceiver::class.java).setAction(ActionReceiver.ACTION_TOGGLE),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
                )
                rv.setPendingIntentTemplate(R.id.list, toggle)
                rv.setOnClickPendingIntent(R.id.add, Widgets.openApp(ctx, "addTask", 11))
                rv.setOnClickPendingIntent(R.id.header, Widgets.openApp(ctx, "today", 12))
                rv.setOnClickPendingIntent(R.id.empty, Widgets.openApp(ctx, "addTask", 13))
                mgr.updateAppWidget(id, rv)
            }
            mgr.notifyAppWidgetViewDataChanged(ids, R.id.list)
        }

        /** "WEDNESDAY 16 DEC" over a big "1/3", and the day streak on the right. */
        private fun header(ctx: Context, w: Float, done: Int, total: Int, streak: Int): Bitmap {
            val h = 58f
            val pad = Draw.Pad(ctx, w, h, Palette.BG)
            val c = pad.c
            val caps = Draw.paint(Draw.bold(ctx), 10f, Palette.MUTED, 0.1f)
            val date = LocalDate.now().format(DateTimeFormatter.ofPattern("EEEE d MMM", Locale.getDefault())).uppercase(Locale.getDefault())
            Draw.text(c, date, 2f, 12f, caps, w * 0.6f)
            val big = Draw.paint(Draw.regular(ctx), 36f, Palette.INK)
            val x = Draw.text(c, "$done", 0f, 52f, big)
            Draw.text(c, "/$total", x + 2f, 52f, Draw.paint(Draw.regular(ctx), 24f, Palette.MUTED))
            // Day streak, right side.
            val sp = Draw.paint(Draw.regular(ctx), 36f, if (streak > 0) Palette.ORANGE else Palette.MUTED)
            Draw.text(c, "$streak", w - 4f, 52f, sp, right = true)
            Draw.text(c, "DAY STREAK", w - 4f, 12f, Draw.paint(Draw.bold(ctx), 10f, Palette.ORANGE, 0.1f), right = true)
            return pad.bmp
        }
    }
}

// ======================= Habit commits: one swipeable card per habit =======================

class PulseWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) = update(ctx)

    companion object {
        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, PulseWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            val s = Data.load(ctx)
            for (id in ids) {
                val (w, h) = Widgets.sizeDp(ctx, id, 350f, 180f)
                val rv = RemoteViews(ctx.packageName, R.layout.widget_pulse)
                rv.setViewVisibility(R.id.empty, if (s.habits.isEmpty()) View.VISIBLE else View.GONE)
                rv.setImageViewBitmap(R.id.empty, Draw.note(ctx, w - 16f, h - 16f, "Add your first habit in Ember", Palette.BG))
                rv.setRemoteAdapter(R.id.stack, Widgets.listIntent(ctx, "habits", id))
                rv.setPendingIntentTemplate(
                    R.id.stack,
                    PendingIntent.getActivity(
                        ctx, 21,
                        Intent(ctx, MainActivity::class.java)
                            .putExtra(MainActivity.EXTRA_ACTION, "progress")
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
                    ),
                )
                rv.setOnClickPendingIntent(R.id.empty, Widgets.openApp(ctx, "addHabit", 23))
                mgr.updateAppWidget(id, rv)
            }
            mgr.notifyAppWidgetViewDataChanged(ids, R.id.stack)
        }

        /**
         * One habit card: "1 OF 3", the name, best and 30-day rate,
         * the streak big on the right, and the commit chart filling the rest.
         */
        fun card(ctx: Context, w: Float, h: Float, habit: Habit, index: Int, count: Int): Bitmap {
            val pad = Draw.Pad(ctx, w, h, Palette.CARD)
            val c = pad.c
            val streak = habit.currentStreak()
            val slip = habit.slipping()
            val bad = streak == 0 && slip >= 2
            val accent = if (bad) Palette.RUST else Palette.ORANGE

            // Right: streak number + label.
            val num = Draw.paint(Draw.regular(ctx), 40f, accent)
            val numW = Draw.text(c, if (bad) "−$slip" else "$streak", w, 40f, num, right = true)
            val label = if (bad) "DAYS SKIPPED" else "DAY STREAK"
            val lp = Draw.paint(Draw.bold(ctx), 9f, accent, 0.1f)
            Draw.text(c, label, w, 52f, lp, right = true)
            val rightW = maxOf(numW, lp.measureText(label)) + 12f

            // Left: position, name, small facts.
            val caps = Draw.paint(Draw.bold(ctx), 9.5f, Palette.MUTED, 0.1f)
            Draw.text(c, if (count > 1) "${index + 1} OF $count" else "HABIT", 0f, 10f, caps)
            Draw.text(c, habit.name, 0f, 32f, Draw.paint(Draw.bold(ctx), 18f, Palette.INK), w - rightW)
            val facts = "best ${habit.bestStreak()} · ${(habit.rate() * 100).toInt()}% last 30 days"
            Draw.text(c, facts, 0f, 50f, Draw.paint(Draw.medium(ctx), 11f, Palette.MUTED), w - rightW)

            // Commit chart below.
            val top = 64f
            if (h - top > 20f) Draw.commits(c, habit, 0f, top, w, h - top, Palette.strong(habit.color), Palette.TRACK)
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
                rv.setImageViewBitmap(R.id.img, draw(ctx, w - 24f, h - 24f, s))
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
            val foot = 24f
            val radius = min(w, h - foot) / 2f - 6f
            val cx = w / 2f
            val cy = radius + 6f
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
            Draw.text(c, line, cx - min(lp.measureText(line), w) / 2, h - 6f, lp, w)
            return pad.bmp
        }
    }
}

// ======================= Rows for Today, cards for Habits =======================

class WidgetListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = RowFactory(
        applicationContext,
        intent.getStringExtra("kind") ?: "today",
        intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0),
    )
}

class RowFactory(private val ctx: Context, private val kind: String, private val widgetId: Int) :
    RemoteViewsService.RemoteViewsFactory {
    private class Row(val kind: String, val id: String, val title: String, val sub: String, val bad: Boolean, val done: Boolean)

    private var rows = listOf<Row>()
    private var habits = listOf<Habit>()

    override fun onCreate() {}
    override fun onDestroy() {}

    override fun onDataSetChanged() {
        val s = Data.load(ctx)
        val today = LocalDate.now()
        if (kind == "habits") {
            // Slipping habits first, so the ones you are dodging come up first.
            habits = s.habits.sortedWith(
                compareByDescending<Habit> { it.currentStreak() == 0 && it.slipping() >= 2 }.thenByDescending { it.currentStreak() },
            )
            return
        }
        val hs = s.dueOn(today).map { h ->
            val streak = h.currentStreak()
            val slip = h.slipping()
            val time = h.reminder?.let { Widgets.shortTime(it) + " · " } ?: ""
            when {
                streak > 0 -> Row("habit", h.id, h.name, "$time$streak day streak", false, h.isDone(today))
                slip >= 2 -> Row("habit", h.id, h.name, "${time}skipped $slip days", true, h.isDone(today))
                else -> Row("habit", h.id, h.name, "${time}habit", false, h.isDone(today))
            }
        }
        val ts = s.tasksOn(today).map { t ->
            val time = t.time?.let { Widgets.shortTime(it) + " · " } ?: ""
            Row("task", t.id, t.title, time + t.note.ifEmpty { "task" }, false, t.done)
        }
        // Open things first, done things sink to the bottom.
        rows = (hs + ts).sortedBy { it.done }
    }

    override fun getCount() = if (kind == "habits") habits.size else rows.size

    override fun getViewAt(position: Int): RemoteViews =
        if (kind == "habits") habitCard(position) else todayRow(position)

    private fun habitCard(i: Int): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_habit_card)
        val h = habits.getOrNull(i) ?: return rv
        val (w, hgt) = Widgets.sizeDp(ctx, widgetId, 350f, 180f)
        // Widget padding 8 + card padding 16 on each side; a little room for the stack's lean.
        rv.setImageViewBitmap(R.id.img, PulseWidget.card(ctx, w - 48f, hgt - 56f, h, i, habits.size))
        rv.setOnClickFillInIntent(R.id.card, Intent().putExtra(MainActivity.EXTRA_ACTION, "habit:${h.id}"))
        return rv
    }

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
        if (kind == "habits") habits.getOrNull(position)?.id?.hashCode()?.toLong() ?: position.toLong()
        else rows.getOrNull(position)?.let { (it.kind + it.id).hashCode().toLong() } ?: position.toLong()

    override fun hasStableIds() = true
}
