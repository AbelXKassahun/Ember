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
import android.text.SpannableString
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.view.View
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

    fun ring(
        ctx: Context,
        progress: Float,
        sizeDp: Int = 120,
        strokeDp: Float = 12f,
        color: Int = Palette.ORANGE,
        fill: Int? = Palette.CARD,
    ): Bitmap {
        val d = ctx.resources.displayMetrics.density
        val size = (sizeDp * d).toInt()
        val stroke = strokeDp * d
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val r = RectF(stroke / 2, stroke / 2, size - stroke / 2, size - stroke / 2)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        if (fill != null) {
            p.color = fill
            c.drawOval(r, p)
        }
        p.style = Paint.Style.STROKE
        p.strokeWidth = stroke
        p.color = Palette.TRACK
        c.drawOval(r, p)
        if (progress > 0f) {
            p.color = color
            p.strokeCap = Paint.Cap.ROUND
            c.drawArc(r, -90f, 360f * progress.coerceAtMost(1f), false, p)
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
            val date = today.format(DateTimeFormatter.ofPattern("EEEE d MMM", Locale.getDefault())).uppercase(Locale.getDefault())
            val count = SpannableString(if (total == 0) "0" else "$done/$total").apply {
                val slash = indexOf('/')
                if (slash >= 0) {
                    setSpan(ForegroundColorSpan(Palette.MUTED), slash, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    setSpan(RelativeSizeSpan(0.7f), slash, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
            }
            for (id in ids) {
                val rv = RemoteViews(ctx.packageName, R.layout.widget_today)
                rv.setTextViewText(R.id.date, date)
                rv.setTextViewText(R.id.count, count)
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
            // Slipping habits first, so the ones you are dodging stay in sight.
            val top = s.habits
                .sortedWith(compareByDescending<Habit> { it.slipping() >= 2 }.thenByDescending { it.currentStreak() })
                .take(4)
            val slots = arrayOf(
                intArrayOf(R.id.slot0, R.id.ring0, R.id.emoji0, R.id.num0, R.id.name0),
                intArrayOf(R.id.slot1, R.id.ring1, R.id.emoji1, R.id.num1, R.id.name1),
                intArrayOf(R.id.slot2, R.id.ring2, R.id.emoji2, R.id.num2, R.id.name2),
                intArrayOf(R.id.slot3, R.id.ring3, R.id.emoji3, R.id.num3, R.id.name3),
            )
            for (id in ids) {
                val rv = RemoteViews(ctx.packageName, R.layout.widget_pulse)
                rv.setTextViewText(R.id.streak, "$streak DAY STREAK")
                rv.setViewVisibility(R.id.empty, if (top.isEmpty()) View.VISIBLE else View.GONE)
                rv.setViewVisibility(R.id.slots, if (top.isEmpty()) View.GONE else View.VISIBLE)
                for ((i, ids5) in slots.withIndex()) {
                    val h = top.getOrNull(i)
                    rv.setViewVisibility(ids5[0], if (h == null) View.GONE else View.VISIBLE)
                    if (h == null) continue
                    val slip = h.slipping()
                    val bad = h.currentStreak() == 0 && slip >= 2
                    rv.setImageViewBitmap(
                        ids5[1],
                        Widgets.ring(ctx, h.rate(), sizeDp = 58, strokeDp = 5f, color = if (bad) Palette.RUST else Palette.ORANGE, fill = null),
                    )
                    rv.setTextViewText(ids5[2], h.emoji)
                    rv.setTextViewText(ids5[3], if (bad) "−$slip" else "${h.currentStreak()}")
                    rv.setTextColor(ids5[3], if (bad) Palette.RUST else Palette.INK)
                    rv.setTextViewText(ids5[4], h.name)
                }
                rv.setOnClickPendingIntent(R.id.root, Widgets.openApp(ctx, "progress", 22))
                rv.setOnClickPendingIntent(R.id.empty, Widgets.openApp(ctx, "addHabit", 23))
                mgr.updateAppWidget(id, rv)
            }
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
                rv.setImageViewBitmap(R.id.ring, Widgets.ring(ctx, p, strokeDp = 10f))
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
            emptyList()
        }
    }

    override fun getCount() = rows.size

    override fun getViewAt(position: Int): RemoteViews {
        val r = rows.getOrNull(position) ?: return RemoteViews(ctx.packageName, R.layout.widget_today_item)
        return todayRow(r)
    }

    private fun todayRow(r: Row) = RemoteViews(ctx.packageName, R.layout.widget_today_item).apply {
        setInt(R.id.box, "setBackgroundResource", if (r.done) R.drawable.widget_item_done else R.drawable.widget_item_bg)
        setImageViewResource(R.id.check, if (r.done) R.drawable.check_on else R.drawable.check_off)
        setTextViewText(R.id.emoji, r.emoji)
        setTextViewText(R.id.title, r.title)
        setTextColor(R.id.title, if (r.done) Palette.ON_ORANGE else Palette.INK)
        setTextViewText(R.id.sub, r.sub)
        setTextColor(R.id.sub, if (r.done) 0x991A0C03.toInt() else r.subColor)
        setTextViewText(R.id.time, r.time ?: "")
        setTextColor(R.id.time, if (r.done) 0x991A0C03.toInt() else Palette.MUTED)
        setOnClickFillInIntent(R.id.row, Intent().putExtra("kind", r.kind).putExtra("id", r.id))
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount() = 1
    override fun getItemId(position: Int) = rows.getOrNull(position)?.let { (it.kind + it.id).hashCode().toLong() } ?: position.toLong()
    override fun hasStableIds() = true
}
