package dev.elpatron.app

import android.content.Context
import android.util.AtomicFile
import java.io.File
import java.io.IOException
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Keeps the [AlarmState] in a file private to the app, which is written whole
 * and replaced at once. It holds names and messages of the person, so it is
 * where no backup reaches: on another phone those alarms would be of nobody.
 *
 * All that uses it runs on the main thread of the only process of the app.
 */
object AlarmStore {
    /** What is true now, also when it could not be written. */
    private var latest: AlarmState? = null

    /** What the file has, if it is known. */
    private var saved: AlarmState? = null

    /** An empty one when there is none, or it cannot be read. */
    fun read(context: Context): AlarmState = latest ?: load(context).also {
        latest = it
        saved = it
    }

    /** Whether it was written. In this process it is [state] anyway. */
    fun write(context: Context, state: AlarmState): Boolean {
        latest = state
        if (state == saved) return true
        saved = null
        val file = fileOf(context)
        try {
            val stream = file.startWrite()
            try {
                stream.write(jsonOf(state).toString().toByteArray())
                file.finishWrite(stream)
            } catch (failure: IOException) {
                file.failWrite(stream)
                throw failure
            }
        } catch (_: IOException) {
            // Without alerts, the old ones cannot stay for the next start.
            if (state.alerts.isEmpty()) file.delete()
            return false
        }
        saved = state
        return true
    }

    private fun fileOf(context: Context) = AtomicFile(File(context.noBackupFilesDir, "alerts.json"))

    private fun load(context: Context): AlarmState = try {
        stateFrom(JSONObject(String(fileOf(context).readFully())))
    } catch (_: IOException) {
        AlarmState()
    } catch (_: JSONException) {
        // The app writes it again when it opens.
        AlarmState()
    }

    private fun jsonOf(state: AlarmState) = JSONObject()
        .put(
            "alerts",
            JSONArray(
                state.alerts.map {
                    JSONObject()
                        .put("id", it.id)
                        .put("localMs", it.localMs)
                        .put("covers", it.covers)
                        .put("task", it.task)
                        .put("supervises", it.supervises)
                        .put("content", it.content)
                        .put("later", JSONArray(it.later))
                        .put("second", it.second)
                        .put("atMs", it.atMs)
                },
            ),
        )
        .put(
            "answers",
            JSONObject(
                state.answers.mapValues { (_, answer) ->
                    JSONObject()
                        .put("atMs", answer.atMs)
                        .put("snoozes", answer.snoozes)
                        .put("untilMs", answer.untilMs)
                },
            ),
        )
        .put("waiting", JSONArray(state.waiting))
        .put(
            "onScreen",
            state.onScreen?.let {
                JSONObject()
                    .put("id", it.id)
                    .put("sinceMs", it.sinceMs)
                    .put("backAtMs", it.backAtMs)
                    .put("tries", it.tries)
            },
        )
        .put("lastContents", JSONObject(state.lastContents))
        .put("channels", JSONObject(state.channels))

    private fun stateFrom(json: JSONObject) = AlarmState(
        alerts = json.getJSONArray("alerts").let { alerts ->
            List(alerts.length()) { index ->
                val alert = alerts.getJSONObject(index)
                PlannedAlert(
                    id = alert.getString("id"),
                    localMs = alert.getLong("localMs"),
                    covers = alert.getBoolean("covers"),
                    task = alert.stringOrNull("task"),
                    supervises = alert.stringOrNull("supervises"),
                    content = alert.getString("content"),
                    later = stringsIn(alert.getJSONArray("later")),
                    second = alert.optBoolean("second"),
                    atMs = alert.longOrNull("atMs"),
                )
            }
        },
        answers = json.getJSONObject("answers").let { answers ->
            answers.keys().asSequence().associateWith { id ->
                val answer = answers.getJSONObject(id)
                Answer(answer.getLong("atMs"), answer.getInt("snoozes"), answer.longOrNull("untilMs"))
            }
        },
        waiting = stringsIn(json.getJSONArray("waiting")),
        onScreen = json.optJSONObject("onScreen")?.let {
            OnScreen(
                it.getString("id"),
                it.getLong("sinceMs"),
                it.longOrNull("backAtMs"),
                it.optInt("tries"),
            )
        },
        lastContents = textsIn(json.getJSONObject("lastContents")),
        channels = textsIn(json.getJSONObject("channels")),
    )

    // A null is not written: its key is missing.
    private fun JSONObject.stringOrNull(key: String) = if (has(key)) getString(key) else null

    private fun JSONObject.longOrNull(key: String) = if (has(key)) getLong(key) else null

    private fun stringsIn(array: JSONArray) = List(array.length()) { array.getString(it) }

    private fun textsIn(json: JSONObject) =
        json.keys().asSequence().associateWith { json.getString(it) }
}
