package com.abelkassahun.ember

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalTime

/**
 * The saved app state. Flutter writes it as one JSON string; widgets and
 * reminders read it from here. Streak rules match lib/data/models.dart.
 */
object Data {
    private const val PREFS = "ember"
    private const val KEY = "state"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun raw(ctx: Context): String? = prefs(ctx).getString(KEY, null)

    fun write(ctx: Context, json: String) {
        prefs(ctx).edit().putString(KEY, json).commit()
    }

    fun load(ctx: Context): State = State.parse(raw(ctx))

    /** Ticks or unticks a habit for a day. Returns true if it is now done. */
    fun toggleHabit(ctx: Context, id: String, day: LocalDate = LocalDate.now()): Boolean {
        val root = JSONObject(raw(ctx) ?: return false)
        val habits = root.optJSONArray("habits") ?: return false
        val key = day.toString()
        for (i in 0 until habits.length()) {
            val h = habits.getJSONObject(i)
            if (h.getString("id") != id) continue
            val done = h.optJSONArray("done") ?: JSONArray()
            val list = (0 until done.length()).map { done.getString(it) }.toMutableList()
            val nowDone = if (list.remove(key)) false else { list.add(key); true }
            h.put("done", JSONArray(list.sorted()))
            write(ctx, root.toString())
            return nowDone
        }
        return false
    }

    /** Marks a habit done (never unticks). For the notification "Done" button. */
    fun markHabitDone(ctx: Context, id: String) {
        val s = load(ctx)
        val h = s.habits.firstOrNull { it.id == id } ?: return
        if (!h.isDone(LocalDate.now())) toggleHabit(ctx, id)
    }

    fun toggleTask(ctx: Context, id: String, forceDone: Boolean = false): Boolean {
        val root = JSONObject(raw(ctx) ?: return false)
        val tasks = root.optJSONArray("tasks") ?: return false
        for (i in 0 until tasks.length()) {
            val t = tasks.getJSONObject(i)
            if (t.getString("id") != id) continue
            val next = if (forceDone) true else !t.optBoolean("done")
            t.put("done", next)
            write(ctx, root.toString())
            return next
        }
        return false
    }
}

data class Habit(
    val id: String,
    val name: String,
    val emoji: String,
    val color: Int,
    val days: Set<Int>,
    val reminder: LocalTime?,
    val created: LocalDate,
    val done: Set<String>,
) {
    fun isDue(d: LocalDate) = days.contains(d.dayOfWeek.value) && !d.isBefore(created)
    fun isDone(d: LocalDate) = done.contains(d.toString())

    fun currentStreak(now: LocalDate = LocalDate.now()): Int {
        var d = now
        var n = 0
        if (!isDone(d)) d = d.minusDays(1)
        while (!d.isBefore(created)) {
            if (isDone(d)) n++ else if (isDue(d)) break
            d = d.minusDays(1)
        }
        return n
    }

    fun bestStreak(now: LocalDate = LocalDate.now()): Int {
        var best = 0
        var run = 0
        var d = created
        while (!d.isAfter(now)) {
            if (isDone(d)) {
                run++; if (run > best) best = run
            } else if (isDue(d) && d != now) run = 0
            d = d.plusDays(1)
        }
        return best
    }

    /** Share of due days done in the last [span] days. Same rule as Dart Habit.rate. */
    fun rate(span: Int = 30, now: LocalDate = LocalDate.now()): Float {
        var due = 0
        var hit = 0
        for (i in 0 until span) {
            val d = now.minusDays(i.toLong())
            if (d.isBefore(created)) break
            if (isDue(d)) {
                if (i == 0 && !isDone(d)) continue // today still open
                due++
                if (isDone(d)) hit++
            }
        }
        return if (due == 0) 0f else hit.toFloat() / due
    }

    /** Due days missed in a row, up to yesterday. */
    fun slipping(now: LocalDate = LocalDate.now()): Int {
        var d = now.minusDays(1)
        var n = 0
        while (!d.isBefore(created)) {
            if (isDone(d)) break
            if (isDue(d)) n++
            d = d.minusDays(1)
        }
        return n
    }
}

data class Task(
    val id: String,
    val title: String,
    val note: String,
    val emoji: String,
    val color: Int,
    val date: LocalDate,
    val time: LocalTime?,
    val remind: Boolean,
    val done: Boolean,
)

data class State(
    val name: String,
    val planTime: LocalTime,
    val onboarded: Boolean,
    val habits: List<Habit>,
    val tasks: List<Task>,
) {
    fun dueOn(d: LocalDate) = habits.filter { it.isDue(d) }.sortedBy { it.reminder?.toSecondOfDay() ?: 99999 }
    fun tasksOn(d: LocalDate) = tasks.filter { it.date == d }.sortedBy { it.time?.toSecondOfDay() ?: 99999 }

    /** done to total, habits and tasks together. */
    fun score(d: LocalDate): Pair<Int, Int> {
        var done = 0
        var total = 0
        for (h in habits) {
            if (h.isDue(d)) {
                total++; if (h.isDone(d)) done++
            } else if (h.isDone(d)) {
                done++; total++
            }
        }
        for (t in tasksOn(d)) {
            total++; if (t.done) done++
        }
        return done to total
    }

    fun progress(d: LocalDate): Float {
        val (a, b) = score(d)
        return if (b == 0) 0f else a.toFloat() / b
    }

    fun dayStreak(): Int {
        var d = LocalDate.now()
        if (progress(d) < 0.5f) d = d.minusDays(1)
        val first = firstDay()
        var n = 0
        repeat(3650) {
            if (d.isBefore(first)) return n
            val (_, total) = score(d)
            if (total > 0) {
                if (progress(d) < 0.5f) return n
                n++
            }
            d = d.minusDays(1)
        }
        return n
    }

    private fun firstDay(): LocalDate {
        var f = LocalDate.now()
        habits.forEach { if (it.created.isBefore(f)) f = it.created }
        tasks.forEach { if (it.date.isBefore(f)) f = it.date }
        return f
    }

    companion object {
        private fun time(s: String?): LocalTime? =
            if (s.isNullOrEmpty() || s == "null") null else runCatching { LocalTime.parse(s) }.getOrNull()

        fun parse(raw: String?): State {
            if (raw.isNullOrEmpty()) return State("", LocalTime.of(21, 30), false, emptyList(), emptyList())
            val j = JSONObject(raw)
            val s = j.optJSONObject("settings") ?: JSONObject()
            val habits = mutableListOf<Habit>()
            j.optJSONArray("habits")?.let { a ->
                for (i in 0 until a.length()) {
                    val h = a.getJSONObject(i)
                    val days = h.optJSONArray("days")?.let { d -> (0 until d.length()).map { d.getInt(it) }.toSet() } ?: (1..7).toSet()
                    val done = h.optJSONArray("done")?.let { d -> (0 until d.length()).map { d.getString(it) }.toSet() } ?: emptySet()
                    habits += Habit(
                        id = h.getString("id"),
                        name = h.optString("name"),
                        emoji = h.optString("emoji", "✨"),
                        color = h.optInt("color"),
                        days = days,
                        reminder = time(if (h.isNull("reminder")) null else h.optString("reminder")),
                        created = runCatching { LocalDate.parse(h.optString("created")) }.getOrDefault(LocalDate.now()),
                        done = done,
                    )
                }
            }
            val tasks = mutableListOf<Task>()
            j.optJSONArray("tasks")?.let { a ->
                for (i in 0 until a.length()) {
                    val t = a.getJSONObject(i)
                    tasks += Task(
                        id = t.getString("id"),
                        title = t.optString("title"),
                        note = t.optString("note"),
                        emoji = t.optString("emoji", "📌"),
                        color = t.optInt("color"),
                        date = runCatching { LocalDate.parse(t.optString("date")) }.getOrDefault(LocalDate.now()),
                        time = time(if (t.isNull("time")) null else t.optString("time")),
                        remind = t.optBoolean("remind", true),
                        done = t.optBoolean("done"),
                    )
                }
            }
            return State(
                name = s.optString("name"),
                planTime = time(s.optString("planTime")) ?: LocalTime.of(21, 30),
                onboarded = s.optBoolean("onboarded"),
                habits = habits,
                tasks = tasks,
            )
        }
    }
}

/** Same palette as lib/core/theme.dart. */
object Palette {
    const val BG = 0xFF111113.toInt()
    const val CARD = 0xFF1E1E20.toInt()
    const val INK = 0xFFF4F1EE.toInt()
    const val MUTED = 0xFF8D8A88.toInt()
    const val FAINT = 0xFF4C4A49.toInt()
    const val LINE = 0xFF2B2B2D.toInt()
    const val TRACK = 0xFF29292B.toInt()
    const val RAISED = 0xFF2A2A2C.toInt()
    const val ORANGE = 0xFFF7782B.toInt()
    const val ON_ORANGE = 0xFF1A0C03.toInt()
    const val RUST = 0xFFE2603A.toInt()
    const val HEAT0 = 0xFF222224.toInt()

    private val strong = intArrayOf(0xFFF7782B.toInt(), 0xFFB5C94A.toInt(), 0xFFE88AD3.toInt(), 0xFFE2603A.toInt(), 0xFFC9A27E.toInt())
    private val soft = intArrayOf(0xFF2A1D15.toInt(), 0xFF242A17.toInt(), 0xFF2C1C29.toInt(), 0xFF2E1A14.toInt(), 0xFF29221C.toInt())

    fun strong(i: Int) = strong[Math.floorMod(i, strong.size)]
    fun soft(i: Int) = soft[Math.floorMod(i, soft.size)]
}
