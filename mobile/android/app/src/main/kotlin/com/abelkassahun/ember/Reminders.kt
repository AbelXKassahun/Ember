package com.abelkassahun.ember

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

/**
 * Only one reminder alarm is set at a time: the next one due.
 * When it fires, ReminderReceiver posts everything due now and sets the next.
 * A second alarm just after midnight redraws the widgets for the new day.
 */
object Reminders {
    const val CH_HABITS = "habits"
    const val CH_TASKS = "tasks"
    const val CH_PLAN = "plan"

    const val ACTION_FIRE = "com.abelkassahun.ember.FIRE"
    const val ACTION_MIDNIGHT = "com.abelkassahun.ember.MIDNIGHT"

    private const val PREFS = "ember_reminders"
    private const val LAST = "last_fired"

    data class Event(val at: LocalDateTime, val kind: String, val id: String)

    fun channels(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannels(
            listOf(
                NotificationChannel(CH_HABITS, "Habit reminders", NotificationManager.IMPORTANCE_HIGH),
                NotificationChannel(CH_TASKS, "Task reminders", NotificationManager.IMPORTANCE_HIGH),
                NotificationChannel(CH_PLAN, "Plan tomorrow", NotificationManager.IMPORTANCE_DEFAULT),
            )
        )
    }

    /** All reminder times from [from] over the next [days] days. */
    fun events(s: State, from: LocalDateTime, days: Long = 8): List<Event> {
        val out = mutableListOf<Event>()
        if (!s.onboarded) return out
        val start = from.toLocalDate()
        for (i in 0..days) {
            val d = start.plusDays(i)
            for (h in s.habits) {
                if (!h.showsOn(d) || h.isDone(d)) continue
                for (t in h.reminders) out += Event(d.atTime(t), "habit", h.id)
            }
            out += Event(d.atTime(s.planTime), "plan", "plan")
        }
        for (t in s.tasks) {
            val time = t.time ?: continue
            if (t.remind && !t.done && !t.date.isBefore(start)) out += Event(t.date.atTime(time), "task", t.id)
        }
        return out.sortedBy { it.at }
    }

    private fun pi(ctx: Context, action: String, code: Int) = PendingIntent.getBroadcast(
        ctx, code,
        Intent(ctx, ReminderReceiver::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun millis(t: LocalDateTime) = t.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()

    fun reschedule(ctx: Context) {
        val am = ctx.getSystemService(AlarmManager::class.java)
        val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.contains(LAST)) prefs.edit().putLong(LAST, System.currentTimeMillis()).apply()

        val now = LocalDateTime.now()
        val next = events(Data.load(ctx), now).firstOrNull { it.at.isAfter(now) }
        val fire = pi(ctx, ACTION_FIRE, 1)
        am.cancel(fire)
        if (next != null) {
            val at = millis(next.at)
            val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
            if (exact) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, fire)
            else am.setWindow(AlarmManager.RTC_WAKEUP, at, 60_000, fire)
        }

        val midnight = LocalDate.now().plusDays(1).atStartOfDay().plusMinutes(1)
        am.setAndAllowWhileIdle(AlarmManager.RTC, millis(midnight), pi(ctx, ACTION_MIDNIGHT, 2))
    }

    /** Posts every reminder due since the last run (at most 20 minutes back). */
    fun fire(ctx: Context) {
        val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val nowMs = System.currentTimeMillis()
        val lastMs = maxOf(prefs.getLong(LAST, nowMs - 60_000), nowMs - 20 * 60_000)
        val s = Data.load(ctx)
        val from = LocalDateTime.now().minusMinutes(25)
        for (e in events(s, from, 1)) {
            val at = millis(e.at)
            if (at <= lastMs || at > nowMs + 30_000) continue
            when (e.kind) {
                "habit" -> s.habits.firstOrNull { it.id == e.id }?.let { notifyHabit(ctx, it) }
                "task" -> s.tasks.firstOrNull { it.id == e.id }?.let { notifyTask(ctx, it) }
                "plan" -> notifyPlan(ctx, s)
            }
        }
        prefs.edit().putLong(LAST, nowMs + 30_000).apply()
        reschedule(ctx)
    }

    // ---------------- notifications ----------------

    fun notifId(kind: String, id: String) = (kind + id).hashCode()

    private fun doneAction(ctx: Context, kind: String, id: String): Notification.Action {
        val i = Intent(ctx, ActionReceiver::class.java)
            .setAction(ActionReceiver.ACTION_DONE)
            .putExtra("kind", kind)
            .putExtra("id", id)
        val p = PendingIntent.getBroadcast(
            ctx, notifId(kind, id), i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Action.Builder(Icon.createWithResource(ctx, R.drawable.ic_stat_flame), "Done ✓", p).build()
    }

    private fun base(ctx: Context, channel: String, open: String) =
        Notification.Builder(ctx, channel)
            .setSmallIcon(R.drawable.ic_stat_flame)
            .setColor(Palette.ORANGE)
            .setAutoCancel(true)
            .setContentIntent(Widgets.openApp(ctx, open, 40 + open.hashCode() % 50))

    private fun post(ctx: Context, id: Int, n: Notification) {
        ctx.getSystemService(NotificationManager::class.java).notify(id, n)
    }

    private fun notifyHabit(ctx: Context, h: Habit) {
        val streak = h.currentStreak()
        val slip = h.slipping()
        val today = LocalDate.now()
        val text = when {
            streak > 0 -> "Keep your $streak ${h.unit} streak going 🔥"
            slip >= 2 -> "Skipped $slip ${h.unit}s. Just 2 minutes today?"
            else -> "Time for it."
        }
        val progress = buildList {
            if (h.perDay > 1) add("${h.count(today) + 1} of ${h.perDay} today")
            if (h.weekly) add("${h.doneInWeek(today)} of ${h.perWeek} this week")
        }.joinToString(" · ")
        post(
            ctx, notifId("habit", h.id),
            base(ctx, CH_HABITS, "today")
                .setContentTitle("${h.emoji}  ${h.name}" + if (progress.isEmpty()) "" else "  ·  $progress")
                .setContentText(text)
                .addAction(doneAction(ctx, "habit", h.id))
                .build(),
        )
    }

    private fun notifyTask(ctx: Context, t: Task) {
        val left = t.steps - t.stepsDone
        val steps = if (left > 0) "$left ${if (left == 1) "step" else "steps"} left" else ""
        val text = listOf(t.note, steps).filter { it.isNotEmpty() }.joinToString(" · ").ifEmpty { "It's time." }
        post(
            ctx, notifId("task", t.id),
            base(ctx, CH_TASKS, "today")
                .setContentTitle("${t.emoji}  ${t.title}")
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .addAction(doneAction(ctx, "task", t.id))
                .build(),
        )
    }

    private fun notifyPlan(ctx: Context, s: State) {
        val tomorrow = LocalDate.now().plusDays(1)
        val planned = s.tasksOn(tomorrow).size
        val (done, total) = s.score(LocalDate.now())
        val text = if (planned > 0) "$planned task${if (planned == 1) "" else "s"} lined up. Add more?"
        else "Today: $done of $total done. Take 2 minutes to plan tomorrow."
        post(
            ctx, notifId("plan", "plan"),
            base(ctx, CH_PLAN, "plan")
                .setContentTitle("Plan tomorrow 🌙")
                .setContentText(text)
                .build(),
        )
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        when (intent.action) {
            Reminders.ACTION_FIRE -> {
                Reminders.channels(ctx)
                Reminders.fire(ctx)
            }
            Reminders.ACTION_MIDNIGHT -> Reminders.reschedule(ctx)
        }
        Widgets.updateAll(ctx)
    }
}

/** Sets alarms again after a reboot, an app update or a clock change. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        Reminders.channels(ctx)
        Reminders.reschedule(ctx)
        Widgets.updateAll(ctx)
    }
}

/** Taps from widgets and notification buttons. */
class ActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_TOGGLE = "com.abelkassahun.ember.TOGGLE"
        const val ACTION_DONE = "com.abelkassahun.ember.DONE"
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        val kind = intent.getStringExtra("kind") ?: return
        val id = intent.getStringExtra("id") ?: return
        when (intent.action) {
            ACTION_TOGGLE -> if (kind == "habit") Data.toggleHabit(ctx, id) else Data.toggleTask(ctx, id)
            ACTION_DONE -> {
                if (kind == "habit") Data.markHabitDone(ctx, id) else Data.toggleTask(ctx, id, forceDone = true)
                ctx.getSystemService(NotificationManager::class.java).cancel(Reminders.notifId(kind, id))
            }
        }
        Reminders.reschedule(ctx)
        Widgets.updateAll(ctx)
        MainActivity.channel?.invokeMethod("reload", null)
    }
}
