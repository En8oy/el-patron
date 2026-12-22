package dev.elpatron.app

import java.util.TimeZone

private const val SECOND = 1000L
private const val MINUTE = 60 * SECOND
private const val DAY = 24 * 60 * MINUTE

/** How late an alert can still appear. As in alert.dart, like the next three. */
private const val LATE_LIMIT = 30 * MINUTE
private const val SNOOZE = 5 * MINUTE
private const val MOST_SNOOZES = 2
private const val REMEMBERED = 2 * DAY

/** How long an alert waits on the screen for an answer. */
private const val PATIENCE = 10 * MINUTE

/** How long an alert takes to come back when it was left, or nobody saw it. */
const val COMES_BACK = 5 * SECOND

/** How many times it is put on the screen while Android does not show it. */
private const val MOST_TRIES = 3

/** The id of the trial of Settings, which leaves no trace. */
const val TRIAL = "trial"

/** An alert that Dart planned. */
data class PlannedAlert(
    val id: String,
    /** The date and time of the clock, as if it was in UTC. See [instantOf]. */
    val localMs: Long,
    /** Whether it covers the screen, or only notifies. */
    val covers: Boolean,
    /** The task whose message it says, if any. */
    val task: String?,
    /** The entry whose supervision starts with it, if any. */
    val supervises: String?,
    /** What it shows on time: an AlertContent of Dart. */
    val content: String,
    /** What it says instead when it is late, for each minute. */
    val later: List<String>,
    /** Whether it is the second time that the clock shows [localMs]. */
    val second: Boolean = false,
    /** Its moment, when it does not follow the clock. */
    val atMs: Long? = null,
) {
    fun momentIn(zone: TimeZone): Long = atMs ?: instantOf(localMs, zone, second)

    /** What it says at [now], if it is not its own message. */
    fun laterMessage(at: Long, now: Long): String? =
        later.getOrNull(((now - at) / MINUTE).coerceIn(0L, maxOf(0, later.size - 1).toLong()).toInt())
}

/** The last thing answered to an alert. */
data class Answer(
    val atMs: Long,
    val snoozes: Int,
    /** When a snoozed one comes back. Null when it does not. */
    val untilMs: Long?,
)

/** The alert that covers the screen, or that was left and is about to again. */
data class OnScreen(
    val id: String,
    /** When it appeared for the first time. */
    val sinceMs: Long,
    /** When it is put there again. Null while it is in view. */
    val backAtMs: Long? = null,
    /** How many times it was put there since it was last in view. */
    val tries: Int = 0,
) {
    /** Put there at [now], which nobody knows yet if it was seen. */
    fun shownAt(now: Long) = copy(backAtMs = now + COMES_BACK, tries = tries + 1)
}

/** What has to be shown at a moment, and what is left after it. */
class Due(
    val state: AlarmState,
    val notices: List<PlannedAlert>,
    /** Whether the one [AlarmState.onScreen] has to be put there now. */
    val covers: Boolean,
)

/**
 * The alerts of the next days and what was answered: all that decides when each
 * one appears. It does not change, and knows neither the clock nor Android.
 * Moments are in milliseconds since the epoch.
 */
data class AlarmState(
    /** Sorted by time. */
    val alerts: List<PlannedAlert> = emptyList(),
    val answers: Map<String, Answer> = emptyMap(),
    /** The ids of those whose time came with another one on the screen. */
    val waiting: List<String> = emptyList(),
    val onScreen: OnScreen? = null,
    /** What each task showed the last time. */
    val lastContents: Map<String, String> = emptyMap(),
    /** The names of the kinds of notifications. */
    val channels: Map<String, String> = emptyMap(),
) {
    fun alert(id: String): PlannedAlert? = alerts.find { it.id == id }

    /** Twice, and not once it is done with. */
    fun canSnooze(id: String): Boolean {
        if (id == TRIAL) return false
        val answer = answers[id] ?: return true
        return answer.untilMs != null && answer.snoozes < MOST_SNOOZES
    }

    /** The alert [id] is done with. */
    fun answer(id: String, now: Long): AlarmState =
        if (id == TRIAL) {
            without(id).copy(alerts = alerts.filter { it.id != id })
        } else {
            without(id).copy(answers = answers + (id to Answer(now, snoozesOf(id), null)))
        }

    /** The alert [id] comes back in 5 minutes, if it still can. */
    fun snooze(id: String, now: Long): AlarmState {
        if (!canSnooze(id)) return answer(id, now)
        return without(id)
            .copy(answers = answers + (id to Answer(now, snoozesOf(id) + 1, now + SNOOZE)))
    }

    /** Nobody answered [id], or it could not be shown: what follows is a notice. */
    fun unanswered(id: String, now: Long): AlarmState =
        if (onScreen?.id == id) copy(onScreen = onScreen.copy(sinceMs = now - PATIENCE)) else this

    /** The person left the one on the screen without answering it. */
    fun left(now: Long): AlarmState = back(now + COMES_BACK)

    /** The one on the screen has to be put there again at [at]. */
    fun back(at: Long): AlarmState = copy(onScreen = onScreen?.copy(backAtMs = at, tries = 0))

    /** The one on the screen is there, in view. */
    fun seen(): AlarmState = copy(onScreen = onScreen?.copy(backAtMs = null, tries = 0))

    /**
     * The phone started again, or the app is another: nothing is on the screen
     * any more, and those that waited may be too late.
     */
    fun restarted(now: Long): AlarmState = back(now).copy(waiting = emptyList())

    /**
     * Another plan. What was answered stays also without its alert, which comes
     * back when the person pauses and plays again.
     */
    fun replace(plan: List<PlannedAlert>, now: Long): AlarmState {
        val all = plan + alerts.filter { it.id == TRIAL }
        val ids = all.mapTo(mutableSetOf()) { it.id }
        val tasks = all.mapNotNullTo(mutableSetOf()) { it.task }
        return copy(
            alerts = all,
            answers = answers.filterValues { now - it.atMs <= REMEMBERED },
            waiting = waiting.filter { it in ids },
            onScreen = onScreen?.takeIf { it.id in ids },
            lastContents = lastContents.filterKeys { it in tasks },
        )
    }

    /**
     * No alerts, for nobody. What was answered, which has no names, stays: they
     * may come back in a moment.
     */
    fun cleared() = AlarmState(answers = answers, channels = channels)

    /** With a trial at [at], in place of any other. */
    fun withTrial(content: String, at: Long): AlarmState = answer(TRIAL, at).run {
        val trial = PlannedAlert(TRIAL, 0, true, null, null, content, emptyList(), atMs = at)
        copy(alerts = alerts + trial)
    }

    /**
     * What has to appear at [now]. Those that cover the screen do it one at a
     * time, and while the person is [supervising] a task all are notices.
     */
    fun due(now: Long, zone: TimeZone, supervising: Boolean): Due {
        var state = this
        val notices = mutableListOf<PlannedAlert>()
        var covers = false
        fun notify(alert: PlannedAlert) {
            state = state.answer(alert.id, now).showed(alert)
            notices += alert
        }

        onScreen?.let { saved ->
            // The clock may have gone back.
            val on = saved.copy(
                sinceMs = minOf(saved.sinceMs, now),
                backAtMs = saved.backAtMs?.let { minOf(it, now + COMES_BACK) },
            )
            state = state.copy(onScreen = on)
            val comesBack = on.backAtMs != null && on.backAtMs <= now
            when {
                // Nobody misses a trial.
                on.id == TRIAL && now - on.sinceMs >= PATIENCE -> state = state.answer(TRIAL, now)
                now - on.sinceMs >= PATIENCE || (comesBack && supervising) ->
                    alert(on.id)?.let(::notify)
                comesBack && on.tries < MOST_TRIES -> {
                    state = state.copy(onScreen = on.shownAt(now))
                    covers = true
                }
                // Android does not let it. The notification is there.
                comesBack -> state = state.seen()
            }
        }

        val late = state.alerts
            .mapNotNull { alert -> state.momentOf(alert, zone)?.let { alert to it } }
            .filter { (_, at) -> at <= now && now - at <= LATE_LIMIT }
            .sortedBy { (alert, _) -> alert.momentIn(zone) }
        for ((alert, _) in late) {
            if (alert.id == state.onScreen?.id || alert.id in state.waiting) continue
            if (alert.covers) {
                state = state.copy(waiting = state.waiting + alert.id)
            } else {
                notify(alert)
            }
        }
        if (supervising) state.waiting.mapNotNull(::alert).forEach(::notify)

        val first = state.waiting.firstOrNull()?.let(::alert)
        if (state.onScreen == null && first != null) {
            state = state.without(first.id).showed(first).copy(onScreen = OnScreen(first.id, now).shownAt(now))
            covers = true
        }
        return Due(state, notices, covers)
    }

    /** The first moment after [now] when [due] can give something new. */
    fun next(now: Long, zone: TimeZone): Long? {
        val moments = alerts.mapNotNull { momentOf(it, zone) } +
            listOfNotNull(onScreen?.let { it.sinceMs + PATIENCE }, onScreen?.backAtMs)
        return moments.filter { it > now }.minOrNull()
    }

    /** Its time, or the end of its snooze. Null once it is done with. */
    private fun momentOf(alert: PlannedAlert, zone: TimeZone): Long? {
        val answer = answers[alert.id] ?: return alert.momentIn(zone)
        return answer.untilMs
    }

    private fun snoozesOf(id: String) = answers[id]?.snoozes ?: 0

    /** With [id] neither on the screen nor waiting for it. */
    private fun without(id: String) =
        copy(waiting = waiting - id, onScreen = onScreen?.takeIf { it.id != id })

    private fun showed(alert: PlannedAlert) =
        if (alert.task == null) this
        else copy(lastContents = lastContents + (alert.task to alert.content))
}

/**
 * The moment when the clock shows [localMs], a date and time as if it was in
 * UTC. Like DateTime in Dart: of a time that the clock repeats, the first one
 * without [second], and one that it skips is as much later as the clock moves.
 */
fun instantOf(localMs: Long, zone: TimeZone, second: Boolean = false): Long {
    // A day is far from any offset, and no zone changes twice in two.
    val before = zone.getOffset(localMs - DAY)
    val after = zone.getOffset(localMs + DAY)
    val isBefore = zone.getOffset(localMs - before) == before
    val isAfter = zone.getOffset(localMs - after) == after
    return localMs - if (isAfter && (second || !isBefore)) after else before
}
