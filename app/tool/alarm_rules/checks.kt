import dev.elpatron.app.*
import java.io.File
import java.util.TimeZone

const val MIN = 60_000L
const val HOUR = 60 * MIN
val utc: TimeZone = TimeZone.getTimeZone("UTC")
const val T0 = 1_800_000_000_000L

var failed = 0
fun test(name: String, body: () -> Unit) {
    try { body(); println("ok   $name") } catch (e: Throwable) { failed++; println("FAIL $name: $e") }
}
fun <T> eq(actual: T, expected: T) { if (actual != expected) throw AssertionError("got $actual, wanted $expected") }

fun alert(id: String, at: Long, covers: Boolean = true, later: List<String> = listOf(), task: String? = id) =
    PlannedAlert(id, at, covers, task, null, "content $id", later)
fun state(vararg alerts: PlannedAlert) = AlarmState(alerts = alerts.toList())
fun AlarmState.at(now: Long, supervising: Boolean = false, zone: TimeZone = utc) = due(now, zone, supervising)
fun List<PlannedAlert>.ids() = map { it.id }

fun main(args: Array<String>) {
    val zones = File(args[0])
    for (file in zones.walk().filter { it.isFile }) {
        val name = file.relativeTo(zones).path
        test("local times are those of Dart in $name") {
            val zone = TimeZone.getTimeZone(name)
            file.forEachLine { line ->
                val (local, instant) = line.split(' ').map(String::toLong)
                eq(instantOf(local, zone), instant)
            }
        }
    }
    test("the second pass of an hour that repeats") {
        val york = TimeZone.getTimeZone("America/New_York")
        // 1:30 of 2026-11-01, when 2:00 is 1:00 again.
        val local = 1_793_496_600_000L
        eq(instantOf(local, york, second = true) - instantOf(local, york), HOUR)
        // Any other hour has only one.
        eq(instantOf(local + 2 * HOUR, york, second = true), instantOf(local + 2 * HOUR, york))
        // Nor does the one that it skips: 2:30 of 2027-03-14.
        val skipped = 1_804_991_400_000L
        eq(instantOf(skipped, york, second = true), instantOf(skipped, york))
        val s = state(alert("a", local).copy(second = true))
        eq(s.next(T0 - 365 * 24 * HOUR, york), instantOf(local, york) + HOUR)
    }
    test("covers at its time, not before") {
        val s = state(alert("a", T0))
        eq(s.at(T0 - 1).covers, false); eq(s.next(T0 - 1, utc), T0)
        val now = s.at(T0); eq(now.covers, true); eq(now.state.onScreen, OnScreen("a", T0, T0 + 5000, 1)); eq(now.notices.size, 0)
        eq(now.state.lastContents, mapOf("a" to "content a"))
        eq(now.state.seen().next(T0, utc), T0 + 10 * MIN)
        eq(now.state.seen().at(T0 + MIN).covers, false)
    }
    test("one that nobody saw is put there again, twice") {
        var s = state(alert("a", T0)).at(T0).state
        for (i in 1..2) {
            eq(s.next(T0 + (i - 1) * 5000, utc), T0 + i * 5000)
            val again = s.at(T0 + i * 5000); eq(again.covers, true); eq(again.notices.size, 0); s = again.state
        }
        val last = s.at(T0 + 15_000); eq(last.covers, false); eq(last.state.next(T0 + 15_000, utc), T0 + 10 * MIN)
        // Leaving it starts again.
        eq(last.state.left(T0 + MIN).at(T0 + MIN + 5000).state.onScreen, OnScreen("a", T0, T0 + MIN + 10_000, 1))
    }
    test("a notice is shown once") {
        val now = state(alert("a", T0, covers = false)).at(T0)
        eq(now.notices.ids(), listOf("a")); eq(now.covers, false)
        eq(now.state.at(T0 + 1).notices.size, 0); eq(now.state.next(T0, utc), null)
    }
    test("one at a time, however long the others wait") {
        var s = state(*(0..5).map { alert("$it", T0) }.toTypedArray()).at(T0).state
        eq(s.onScreen!!.id, "0")
        for (i in 1..5) {
            val now = s.at(T0 + i * 10 * MIN)
            eq(now.notices.ids(), listOf("${i - 1}")); eq(now.covers, true); eq(now.state.onScreen!!.id, "$i")
            s = now.state
        }
        val end = s.at(T0 + HOUR); eq(end.state.onScreen, null); eq(end.covers, false); eq(end.state.next(T0 + HOUR, utc), null)
    }
    test("late up to 30 minutes, and never later") {
        val s = state(alert("old", T0), alert("a", T0 + 1))
        eq(s.at(T0 + 30 * MIN + 1).state.onScreen!!.id, "a")
        eq(s.at(T0 + 30 * MIN + 1).state.waiting, listOf<String>())
        eq(s.at(T0 + 30 * MIN).state.waiting, listOf("a"))
    }
    test("snoozed twice, 5 minutes each") {
        var s = state(alert("a", T0)).at(T0).state
        eq(s.canSnooze("a"), true)
        s = s.snooze("a", T0 + MIN); eq(s.onScreen, null); eq(s.next(T0 + MIN, utc), T0 + 6 * MIN); eq(s.at(T0 + 2 * MIN).covers, false)
        s = s.at(T0 + 6 * MIN).state; eq(s.onScreen!!.id, "a"); eq(s.canSnooze("a"), true)
        s = s.snooze("a", T0 + 7 * MIN).at(T0 + 12 * MIN).state; eq(s.canSnooze("a"), false)
        s = s.snooze("a", T0 + 13 * MIN); eq(s.next(T0 + 13 * MIN, utc), null); eq(s.at(T0 + 18 * MIN).covers, false)
    }
    test("answered does not come back, also with the clock or the zone changed") {
        val s = state(alert("a", T0)).at(T0).state.answer("a", T0 + MIN)
        for (now in listOf(T0 + 2 * MIN, T0 - HOUR, T0)) eq(s.at(now).covers, false)
        eq(s.next(T0 - HOUR, utc), null)
        val west = TimeZone.getTimeZone("GMT-1"); eq(s.at(T0 + HOUR, zone = west).covers, false)
    }
    test("one to come follows the zone") {
        val s = state(alert("a", T0))
        eq(s.next(T0 - HOUR, TimeZone.getTimeZone("GMT-1")), T0 + HOUR)
        eq(s.at(T0, zone = TimeZone.getTimeZone("GMT-1")).covers, false)
    }
    test("a late press is of nobody") {
        val s = state(alert("a", T0), alert("b", T0)).at(T0).state
        eq(s.snooze("a", T0).answer("b", T0).waiting, listOf<String>())
    }
    test("left without answering it comes back in 5 seconds, until its 10 minutes") {
        val on = state(alert("a", T0)).at(T0).state
        val left = on.left(T0 + MIN); eq(left.next(T0 + MIN, utc), T0 + MIN + 5000)
        eq(left.at(T0 + MIN + 4999).covers, false)
        val back = left.at(T0 + MIN + 5000); eq(back.covers, true); eq(back.state.onScreen!!.sinceMs, T0)
        eq(left.seen().next(T0 + MIN, utc), T0 + 10 * MIN)
        val end = on.left(T0 + 10 * MIN - 1000).at(T0 + 10 * MIN); eq(end.covers, false); eq(end.notices.ids(), listOf("a")); eq(end.state.onScreen, null)
        eq(end.state.at(T0 + 11 * MIN).covers, false)
    }
    test("nobody answered in time") {
        val now = state(alert("a", T0)).at(T0).state.unanswered("a", T0 + MIN).at(T0 + MIN)
        eq(now.notices.ids(), listOf("a")); eq(now.state.onScreen, null)
        eq(state(alert("a", T0)).at(T0).state.unanswered("b", T0 + MIN).at(T0 + MIN).notices.size, 0)
    }
    test("a clock that goes back does not keep it on the screen") {
        val s = state(alert("a", T0)).at(T0).state.left(T0 + MIN).at(T0 - HOUR)
        eq(s.state.next(T0 - HOUR, utc), T0 - HOUR + 5000); eq(s.state.onScreen!!.sinceMs, T0 - HOUR)
    }
    test("supervising, all are notices, also those that waited or were left") {
        val s = state(alert("a", T0), alert("b", T0), alert("c", T0 + 5 * MIN)).at(T0).state
        val now = s.answer("a", T0 + MIN).at(T0 + MIN, true); eq(now.notices.ids(), listOf("b")); eq(now.covers, false)
        eq(now.state.at(T0 + 5 * MIN, true).notices.ids(), listOf("c"))
        eq(s.left(T0).at(T0 + 5000, true).notices.ids(), listOf("a", "b"))
    }
    test("replaced, it keeps what is still there") {
        val a = alert("a", T0); val b = alert("b", T0); val c = alert("c", T0)
        val s = state(a, b, c).at(T0).state.snooze("a", T0)
        val kept = s.replace(listOf(a), T0); eq(kept.next(T0, utc), T0 + 5 * MIN); eq(kept.lastContents.keys, setOf("a")); eq(kept.at(T0 + 1).covers, false)
        val gone = s.replace(listOf(b), T0); eq(gone.next(T0 + 1, utc), null); eq(gone.waiting, listOf("b")); eq(gone.replace(listOf(a, b), T0).next(T0 + 1, utc), T0 + 5 * MIN)
        val on = s.at(T0).state; eq(on.onScreen!!.id, "b"); eq(on.replace(listOf(a), T0).onScreen, null); eq(on.replace(listOf(b), T0).onScreen!!.id, "b")
        eq(on.replace(listOf(), T0).at(T0 + 5 * MIN).covers, false)
        // Paused, and played again.
        eq(s.answer("a", T0).replace(listOf(), T0).replace(listOf(a), T0 + MIN).at(T0 + MIN).covers, false)
    }
    test("cleared, only what was answered is kept") {
        val a = alert("a", T0)
        val s = state(a, alert("b", T0)).at(T0).state.answer("a", T0).at(T0).state.cleared()
        eq(s.alerts.size, 0); eq(s.onScreen, null); eq(s.waiting.size, 0); eq(s.lastContents.size, 0); eq(s.next(T0, utc), null)
        eq(s.replace(listOf(a), T0 + MIN).at(T0 + MIN).covers, false)
    }
    test("answers are forgotten after 2 days") {
        val a = alert("a", T0); val s = state(a).at(T0).state.answer("a", T0)
        eq(s.replace(listOf(a), T0 + 48 * HOUR).answers.size, 1); eq(s.replace(listOf(a), T0 + 48 * HOUR + 1).answers.size, 0)
    }
    test("after a restart the one on the screen comes back, and those that waited only if still in time") {
        val s = state(alert("a", T0), alert("b", T0)).at(T0).state
        val soon = s.restarted(T0 + 5 * MIN).at(T0 + 5 * MIN); eq(soon.covers, true); eq(soon.state.onScreen!!.sinceMs, T0); eq(soon.state.waiting, listOf("b"))
        val later = s.restarted(T0 + 5 * HOUR).at(T0 + 5 * HOUR); eq(later.notices.ids(), listOf("a")); eq(later.covers, false); eq(later.state.waiting.size, 0)
    }
    test("a trial writes no answer, leaves no notice and stays in a new plan") {
        val plan = listOf(alert("a", T0 + HOUR))
        val s = state().withTrial("content t", T0 + 1000).replace(plan, T0)
        eq(s.next(T0, utc), T0 + 1000)
        val on = s.at(T0 + 1000); eq(on.covers, true); eq(on.state.canSnooze(TRIAL), false); eq(on.state.lastContents.size, 0)
        for (end in listOf(on.state.answer(TRIAL, T0 + MIN), on.state.snooze(TRIAL, T0 + MIN), on.state.at(T0 + 1000 + 10 * MIN).also { eq(it.notices.size, 0) }.state)) {
            eq(end.onScreen, null); eq(end.answers.size, 0); eq(end.alerts, plan)
        }
        eq(s.at(T0 + 1000, true).notices.ids(), listOf(TRIAL))
        val york = TimeZone.getTimeZone("America/New_York")
        val second = 1_793_496_600_000L + 5 * HOUR
        eq(state().withTrial("t", second).at(second, zone = york).covers, true)
        eq(state().withTrial("x", T0).withTrial("y", T0).alerts.size, 1)
    }
    test("a late warning says what is left") {
        val a = alert("a", T0, later = listOf("3", "2", "1", "0"))
        eq(a.laterMessage(T0, T0), "3"); eq(a.laterMessage(T0, T0 + MIN - 1), "3"); eq(a.laterMessage(T0, T0 + 2 * MIN), "1"); eq(a.laterMessage(T0, T0 + 9 * MIN), "0")
        eq(a.laterMessage(T0, T0 - 5), "3"); eq(alert("b", T0).laterMessage(T0, T0), null)
    }
    println(if (failed == 0) "all passed" else "$failed failed"); if (failed > 0) System.exit(1)
}
