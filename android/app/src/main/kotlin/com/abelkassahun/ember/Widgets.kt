@file:Suppress("DEPRECATION")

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
import android.graphics.RectF
import android.net.Uri
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.util.Locale

object Widgets {
    fun updateAll(ctx: Context) {
        TodayWidget.update(ctx)
        PulseWidget.update(ctx)
        MomoWidget.update(ctx)
    }

    /** Opens the app, and tells Flutter what to show ("today", "addTask", "plan", "progress"). */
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

    // ---------------- bitmaps ----------------

    fun ring(ctx: Context, progress: Float, sizeDp: Int = 120): Bitmap {
        val d = ctx.resources.displayMetrics.density
        val size = (sizeDp * d).toInt()
        val stroke = 12 * d
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val r = RectF(stroke / 2, stroke / 2, size - stroke / 2, size - stroke / 2)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = Palette.CARD
        c.drawOval(r, p)
        p.style = Paint.Style.STROKE
        p.strokeWidth = stroke
        p.color = 0xFFF1EAE4.toInt()
        c.drawOval(r, p)
        if (progress > 0f) {
            p.color = Palette.ORANGE
            p.strokeCap = Paint.Cap.ROUND
            c.drawArc(r, -90f, 360f * progress.coerceAtMost(1f), false, p)
        }
        return bmp
    }

    /** Last 14 days for one habit, oldest on the left. */
    fun dots(ctx: Context, h: Habit, days: Int = 14): Bitmap {
        val d = ctx.resources.displayMetrics.density
        val cell = 8 * d
        val gap = 3 * d
        val w = (days * cell + (days - 1) * gap).toInt()
        val bmp = Bitmap.createBitmap(w, cell.toInt() + 1, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        val today = LocalDate.now()
        for (i in 0 until days) {
            val day = today.minusDays((days - 1 - i).toLong())
            val x = i * (cell + gap)
            val rect = RectF(x, 0f, x + cell, cell)
            when {
                h.isDone(day) -> {
                    p.style = Paint.Style.FILL; p.color = Palette.strong(h.color)
                    c.drawRoundRect(rect, 2.5f * d, 2.5f * d, p)
                }
                day.isBefore(h.created) || !h.isDue(day) -> {
                    p.style = Paint.Style.FILL; p.color = Palette.FAINT
                    c.drawCircle(rect.centerX(), rect.centerY(), 1.3f * d, p)
                }
                day == today -> {
                    p.style = Paint.Style.STROKE; p.strokeWidth = 1.2f * d; p.color = Palette.FAINT
                    rect.inset(0.6f * d, 0.6f * d)
                    c.drawRoundRect(rect, 2.5f * d, 2.5f * d, p)
                }
                else -> {
                    p.style = Paint.Style.FILL; p.color = Palette.HEAT0
                    c.drawRoundRect(rect, 2.5f * d, 2.5f * d, p)
                }
            }
        }
        return bmp
    }
}

// ======================= Today: tick tasks and habits =======================

class TodayWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    companion object {
        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, TodayWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            val s = Data.load(ctx)
            val today = LocalDate.now()
            val (done, total) = s.score(today)
            val date = today.format(DateTimeFormatter.ofPattern("EEE d MMM", Locale.getDefault()))
            for (id in ids) {
                val rv = RemoteViews(ctx.packageName, R.layout.widget_today)
                rv.setTextViewText(R.id.date, date)
                rv.setTextViewText(R.id.count, if (total == 0) "" else "$done/$total")
                rv.setProgressBar(R.id.bar, 100, if (total == 0) 0 else done * 100 / total, false)
                rv.setImageViewResource(R.id.empty_face, if (total > 0 && done == total) R.drawable.momo_party else R.drawable.momo_sleepy)
                rv.setTextViewText(R.id.empty_text, if (total > 0 && done == total) "All done. Nice!" else "Nothing for today")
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
    }
}

// ======================= Habit pulse: streaks and slipping =======================

class PulseWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    companion object {
        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, PulseWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            val s = Data.load(ctx)
            val streak = s.dayStreak()
            for (id in ids) {
                val rv = RemoteViews(ctx.packageName, R.layout.widget_pulse)
                rv.setTextViewText(R.id.streak, "🔥 $streak")
                rv.setRemoteAdapter(R.id.list, Widgets.listIntent(ctx, "pulse", id))
                rv.setEmptyView(R.id.list, R.id.empty)
                rv.setPendingIntentTemplate(
                    R.id.list,
                    PendingIntent.getActivity(
                        ctx, 21,
                        Intent(ctx, MainActivity::class.java)
                            .putExtra(MainActivity.EXTRA_ACTION, "progress")
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
                    ),
                )
                rv.setOnClickPendingIntent(R.id.header, Widgets.openApp(ctx, "progress", 22))
                rv.setOnClickPendingIntent(R.id.empty, Widgets.openApp(ctx, "addHabit", 23))
                mgr.updateAppWidget(id, rv)
            }
            mgr.notifyAppWidgetViewDataChanged(ids, R.id.list)
        }
    }
}

// ======================= Momo: today's ring + day streak =======================

class MomoWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) = update(ctx)

    companion object {
        fun update(ctx: Context) {
            val ids = Widgets.ids(ctx, MomoWidget::class.java)
            if (ids.isEmpty()) return
            val mgr = AppWidgetManager.getInstance(ctx)
            val s = Data.load(ctx)
            val today = LocalDate.now()
            val (done, total) = s.score(today)
            val p = s.progress(today)
            val slipping = s.habits.count { it.slipping() >= 3 }
            val now = LocalTime.now()
            val face = when {
                total > 0 && done == total -> R.drawable.momo_party
                slipping > 0 && p < 0.5f -> R.drawable.momo_sad
                now.isAfter(s.planTime) -> R.drawable.momo_sleepy
                else -> R.drawable.momo_happy
            }
            val line = when {
                total == 0 -> "🔥 ${s.dayStreak()}"
                done == total -> "Perfect · 🔥 ${s.dayStreak()}"
                else -> "$done/$total · 🔥 ${s.dayStreak()}"
            }
            for (id in ids) {
                val rv = RemoteViews(ctx.packageName, R.layout.widget_momo)
                rv.setImageViewBitmap(R.id.ring, Widgets.ring(ctx, p))
                rv.setImageViewResource(R.id.face, face)
                rv.setTextViewText(R.id.line, line)
                rv.setTextViewText(
                    R.id.nudge,
                    if (slipping > 0) "$slipping habit${if (slipping == 1) "" else "s"} slipping" else "",
                )
                rv.setOnClickPendingIntent(R.id.root, Widgets.openApp(ctx, "progress", 31))
                mgr.updateAppWidget(id, rv)
            }
        }
    }
}

// ======================= List rows for Today and Pulse =======================

class WidgetListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        RowFactory(applicationContext, intent.getStringExtra("kind") ?: "today")
}

class RowFactory(private val ctx: Context, private val kind: String) : RemoteViewsService.RemoteViewsFactory {
    private class Row(
        val kind: String,
        val id: String,
        val emoji: String,
        val color: Int,
        val title: String,
        val sub: String,
        val subColor: Int,
        val time: String?,
        val done: Boolean,
        val habit: Habit?,
    )

    private var rows = listOf<Row>()

    override fun onCreate() {}
    override fun onDestroy() {}

    override fun onDataSetChanged() {
        val s = Data.load(ctx)
        val today = LocalDate.now()
        rows = if (kind == "today") {
            val habits = s.dueOn(today).map { h ->
                val streak = h.currentStreak()
                val slip = h.slipping()
                Row(
                    "habit", h.id, h.emoji, h.color, h.name,
                    when {
                        streak > 0 -> "🔥 $streak day streak"
                        slip >= 2 -> "Skipped $slip days"
                        else -> "Habit"
                    },
                    if (streak == 0 && slip >= 2) Palette.RUST else Palette.MUTED,
                    h.reminder?.let(Widgets::shortTime), h.isDone(today), h,
                )
            }
            val tasks = s.tasksOn(today).map { t ->
                Row(
                    "task", t.id, t.emoji, t.color, t.title, t.note.ifEmpty { "Task" }, Palette.MUTED,
                    t.time?.let(Widgets::shortTime), t.done, null,
                )
            }
            // Open things first, done things sink to the bottom.
            (habits + tasks).sortedBy { it.done }
        } else {
            s.habits.sortedWith(compareByDescending<Habit> { it.slipping() >= 2 }.thenByDescending { it.currentStreak() })
                .map { h ->
                    val streak = h.currentStreak()
                    val slip = h.slipping()
                    Row(
                        "habit", h.id, h.emoji, h.color, h.name,
                        if (streak == 0 && slip >= 2) "Skipped $slip days" else "🔥 $streak · best ${h.bestStreak()}",
                        if (streak == 0 && slip >= 2) Palette.RUST else Palette.MUTED,
                        null, h.isDone(today), h,
                    )
                }
        }
    }

    override fun getCount() = rows.size

    override fun getViewAt(position: Int): RemoteViews {
        val r = rows.getOrNull(position) ?: return RemoteViews(ctx.packageName, R.layout.widget_today_item)
        return if (kind == "today") todayRow(r) else pulseRow(r)
    }

    private fun todayRow(r: Row) = RemoteViews(ctx.packageName, R.layout.widget_today_item).apply {
        setImageViewResource(R.id.check, if (r.done) R.drawable.check_on else R.drawable.check_off)
        setInt(R.id.tile, "setColorFilter", Palette.soft(r.color))
        setTextViewText(R.id.emoji, r.emoji)
        setTextViewText(R.id.title, r.title)
        setTextColor(R.id.title, if (r.done) Palette.MUTED else Palette.INK)
        setTextViewText(R.id.sub, r.sub)
        setTextColor(R.id.sub, r.subColor)
        setTextViewText(R.id.time, r.time ?: "")
        setOnClickFillInIntent(R.id.row, Intent().putExtra("kind", r.kind).putExtra("id", r.id))
    }

    private fun pulseRow(r: Row) = RemoteViews(ctx.packageName, R.layout.widget_pulse_item).apply {
        setInt(R.id.tile, "setColorFilter", Palette.soft(r.color))
        setTextViewText(R.id.emoji, r.emoji)
        setTextViewText(R.id.title, r.title)
        setTextViewText(R.id.sub, r.sub)
        setTextColor(R.id.sub, r.subColor)
        r.habit?.let { setImageViewBitmap(R.id.dots, Widgets.dots(ctx, it)) }
        setOnClickFillInIntent(R.id.row, Intent())
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount() = 1
    override fun getItemId(position: Int) = rows.getOrNull(position)?.let { (it.kind + it.id).hashCode().toLong() } ?: position.toLong()
    override fun hasStableIds() = true
}
