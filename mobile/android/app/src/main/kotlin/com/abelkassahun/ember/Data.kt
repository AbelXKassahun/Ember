package com.abelkassahun.ember

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.time.Duration
import java.time.LocalDate
import java.time.LocalDateTime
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

    /** Notes when a part changed, so sync knows which device is newer. Keys match lib/data/merge.dart. */
    private fun stamp(root: JSONObject, key: String) {
        val at = root.optJSONObject("at") ?: JSONObject().also { root.put("at", it) }
        at.put(key, maxOf(System.currentTimeMillis(), at.optLong(key) + 1))
    }

    fun load(ctx: Context): State = State.parse(raw(ctx))

    /**
     * One tap on a habit: one more tick, or clear the day once it is full.
     * Same rule as Dart Habit.tap. Returns true if the day is now done.
     */
    fun toggleHabit(ctx: Context, id: String, day: LocalDate = LocalDate.now(), onlyAdd: Boolean = false): Boolean {
        val root = JSONObject(raw(ctx) ?: return false)
        val habits = root.optJSONArray("habits") ?: return false
        val key = day.toString()
        for (i in 0 until habits.length()) {
            val h = habits.getJSONObject(i)
            if (h.getString("id") != id) continue
            val perDay = h.optInt("perDay", 1).coerceAtLeast(1)
            val doneArr = h.optJSONArray("done") ?: JSONArray()
            val done = (0 until doneArr.length()).map { doneArr.getString(it) }.toMutableSet()
            val partial = h.optJSONObject("partial") ?: JSONObject()
            val count = if (key in done) perDay else partial.optInt(key, 0)
            if (onlyAdd && count >= perDay) return true
            val next = if (count >= perDay) 0 else count + 1
            done.remove(key)
            partial.remove(key)
            if (next >= perDay) done.add(key) else if (next > 0) partial.put(key, next)
            h.put("done", JSONArray(done.sorted()))
            h.put("partial", partial)
            stamp(root, "d|$id|$key")
            write(ctx, root.toString())
            return next >= perDay
        }
        return false
    }

    /** Adds one tick (never clears). For the notification "Done" button. */
    fun markHabitDone(ctx: Context, id: String) {
        toggleHabit(ctx, id, onlyAdd = true)
    }

    fun toggleTask(ctx: Context, id: String, forceDone: Boolean = false): Boolean {
        val root = JSONObject(raw(ctx) ?: return false)
        val tasks = root.optJSONArray("tasks") ?: return false
        for (i in 0 until tasks.length()) {
            val t = tasks.getJSONObject(i)
            if (t.getString("id") != id) continue
            val next = if (forceDone) true else !t.optBoolean("done")
            t.put("done", next)
            // Same rule as Dart Store.toggleTask: finishing a task finishes its steps.
            if (next) t.optJSONArray("subs")?.let { a -> for (k in 0 until a.length()) a.getJSONObject(k).put("done", true) }
            stamp(root, "t|$id")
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
    /** "N times a week, any days". Null means "on set days". */
    val perWeek: Int?,
    /** Ticks needed for a day to count as done. */
    val perDay: Int,
    /** Reminder times, sorted. */
    val reminders: List<LocalTime>,
    /** Also list it in the Today widget, next to tasks. */
    val inList: Boolean,
    val created: LocalDate,
    val done: Set<String>,
    /** Days with some ticks but not all yet. */
    val partial: Map<String, Int>,
) {
    val weekly get() = perWeek != null
    val reminder get() = reminders.firstOrNull()
    val unit get() = if (weekly) "week" else "day"

    /** Strictly due. A weekly habit is never due on one day; its weeks count. */
    fun isDue(d: LocalDate) = !weekly && days.contains(d.dayOfWeek.value) && !d.isBefore(created)

    /** In the day's list: due, or a weekly habit whose week still needs it. */
    fun showsOn(d: LocalDate): Boolean {
        if (d.isBefore(created)) return false
        if (!weekly) return isDue(d)
        if (isDone(d)) return true
        return doneInWeek(d, skip = d) < perWeek!!
    }

    fun isDone(d: LocalDate) = done.contains(d.toString())
    fun count(d: LocalDate) = if (isDone(d)) perDay else partial[d.toString()] ?: 0

    private fun weekStart(d: LocalDate) = d.minusDays((d.dayOfWeek.value - 1).toLong())

    fun doneInWeek(d: LocalDate, skip: LocalDate? = null): Int {
        val ws = weekStart(d)
        return (0L until 7L).count { val x = ws.plusDays(it); x != skip && isDone(x) }
    }

    private fun weekMet(ws: LocalDate) = doneInWeek(ws) >= perWeek!!
    private fun weekBeforeStart(ws: LocalDate) = ws.plusDays(6).isBefore(created)

    fun currentStreak(now: LocalDate = LocalDate.now()): Int {
        var n = 0
        if (weekly) {
            var ws = weekStart(now)
            if (!weekMet(ws)) ws = ws.minusWeeks(1)
            while (!weekBeforeStart(ws) && weekMet(ws)) { n++; ws = ws.minusWeeks(1) }
            return n
        }
        var d = now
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
        if (weekly) {
            val cur = weekStart(now)
            var ws = weekStart(created)
            while (!ws.isAfter(cur)) {
                if (weekMet(ws)) { run++; if (run > best) best = run } else if (ws != cur) run = 0
                ws = ws.plusWeeks(1)
            }
            return best
        }
        var d = created
        while (!d.isAfter(now)) {
            if (isDone(d)) {
                run++; if (run > best) best = run
            } else if (isDue(d) && d != now) run = 0
            d = d.plusDays(1)
        }
        return best
    }

    /** How well it went over the last [span] days. Same rule as Dart Habit.rate. */
    fun rate(span: Int = 30, now: LocalDate = LocalDate.now()): Float {
        if (weekly) {
            var sum = 0f
            var n = 0
            val cur = weekStart(now)
            var i = 0
            while (i * 7 < span) {
                val ws = cur.minusWeeks(i.toLong())
                if (weekBeforeStart(ws)) break
                val c = doneInWeek(ws)
                if (!(i == 0 && c < perWeek!!)) {
                    sum += (c.toFloat() / perWeek!!).coerceAtMost(1f); n++
                }
                i++
            }
            return if (n == 0) 0f else sum / n
        }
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

    /** Misses in a row up to yesterday (last week for a weekly habit), in [unit]s. */
    fun slipping(now: LocalDate = LocalDate.now()): Int {
        var n = 0
        if (weekly) {
            var ws = weekStart(now).minusWeeks(1)
            while (!weekBeforeStart(ws) && !weekMet(ws)) { n++; ws = ws.minusWeeks(1) }
            return n
        }
        var d = now.minusDays(1)
        while (!d.isBefore(created)) {
            if (isDone(d)) break
            if (isDue(d)) n++
            d = d.minusDays(1)
        }
        return n
    }
}

/** A habit to quit. Same rules as Dart Quit. */
data class Quit(
    val id: String,
    val name: String,
    val note: String,
    val emoji: String,
    val color: Int,
    val private: Boolean,
    val since: LocalDateTime,
    val slips: List<LocalDateTime>,
) {
    val shownName get() = if (private) "Private" else name.ifEmpty { "Quitting" }
    val lastAt get() = slips.lastOrNull() ?: since

    fun elapsed(now: LocalDateTime = LocalDateTime.now()): Duration =
        Duration.between(lastAt, now).let { if (it.isNegative) Duration.ZERO else it }

    fun best(now: LocalDateTime = LocalDateTime.now()): Duration {
        val points = listOf(since) + slips + now
        var b = Duration.ZERO
        for (i in 1 until points.size) {
            val d = Duration.between(points[i - 1], points[i])
            if (d > b) b = d
        }
        return b
    }

    fun slippedOn(d: LocalDate) = slips.any { it.toLocalDate() == d }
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
    val steps: Int = 0,
    val stepsDone: Int = 0,
)

data class State(
    val name: String,
    val planTime: LocalTime,
    val onboarded: Boolean,
    val habits: List<Habit>,
    val tasks: List<Task>,
    val quits: List<Quit> = emptyList(),
) {
    fun dueOn(d: LocalDate) = habits.filter { it.showsOn(d) }.sortedBy { it.reminder?.toSecondOfDay() ?: 99999 }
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
        private fun dateTime(s: String?): LocalDateTime? =
            if (s.isNullOrEmpty()) null else runCatching { LocalDateTime.parse(s) }.getOrNull()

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
                    val partial = mutableMapOf<String, Int>()
                    h.optJSONObject("partial")?.let { p -> p.keys().forEach { k -> partial[k] = p.optInt(k) } }
                    // Old saves had one "reminder".
                    val rems = h.optJSONArray("reminders")?.let { r -> (0 until r.length()).mapNotNull { time(r.optString(it)) } }
                        ?: listOfNotNull(time(if (h.isNull("reminder")) null else h.optString("reminder")))
                    habits += Habit(
                        id = h.getString("id"),
                        name = h.optString("name"),
                        emoji = h.optString("emoji", "✨"),
                        color = h.optInt("color"),
                        days = days,
                        perWeek = if (h.isNull("perWeek") || !h.has("perWeek")) null else h.optInt("perWeek"),
                        perDay = h.optInt("perDay", 1).coerceAtLeast(1),
                        reminders = rems.sorted(),
                        inList = h.optBoolean("inList", false),
                        created = runCatching { LocalDate.parse(h.optString("created")) }.getOrDefault(LocalDate.now()),
                        done = done,
                        partial = partial,
                    )
                }
            }
            val tasks = mutableListOf<Task>()
            j.optJSONArray("tasks")?.let { a ->
                for (i in 0 until a.length()) {
                    val t = a.getJSONObject(i)
                    // No date means the inbox. Widgets and reminders only care about days.
                    val date = runCatching { LocalDate.parse(t.optString("date")) }.getOrNull() ?: continue
                    val subs = t.optJSONArray("subs") ?: JSONArray()
                    tasks += Task(
                        id = t.getString("id"),
                        title = t.optString("title"),
                        note = t.optString("note"),
                        emoji = t.optString("emoji", "📌"),
                        color = t.optInt("color"),
                        date = date,
                        time = time(if (t.isNull("time")) null else t.optString("time")),
                        remind = t.optBoolean("remind", true),
                        done = t.optBoolean("done"),
                        steps = subs.length(),
                        stepsDone = (0 until subs.length()).count { subs.getJSONObject(it).optBoolean("done") },
                    )
                }
            }
            val quits = mutableListOf<Quit>()
            j.optJSONArray("quits")?.let { a ->
                for (i in 0 until a.length()) {
                    val q = a.getJSONObject(i)
                    val since = dateTime(q.optString("since")) ?: continue
                    val slips = q.optJSONArray("slips")?.let { r -> (0 until r.length()).mapNotNull { dateTime(r.optString(it)) } }
                        ?: emptyList()
                    quits += Quit(
                        id = q.getString("id"),
                        name = q.optString("name"),
                        note = q.optString("note"),
                        emoji = q.optString("emoji", "🚭"),
                        color = q.optInt("color"),
                        private = q.optBoolean("private"),
                        since = since,
                        slips = slips.sorted(),
                    )
                }
            }
            return State(
                quits = quits,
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
