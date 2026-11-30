package com.voiceagent.app

import android.app.Application
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale

enum class Status { Idle, Listening, Thinking }

data class ChatMessage(val fromUser: Boolean, val text: String)

class ConfirmRequest(val text: String, val answer: CompletableDeferred<Boolean>)

class AgentViewModel(app: Application) : AndroidViewModel(app) {

    val messages = mutableStateListOf<ChatMessage>()
    var status by mutableStateOf(Status.Idle)
        private set
    var partialText by mutableStateOf("")
        private set
    var pendingConfirm by mutableStateOf<ConfirmRequest?>(null)
        private set
    var language by mutableStateOf("bn-BD")
        private set
    var hasApiKey by mutableStateOf(false)
        private set

    private val store = SecureStore(app)
    private val client = ClaudeClient()
    private val speaker = Speaker(app)
    private val tools = PhoneTools(app) { ask -> confirm(ask) }

    // Only plain text turns are kept between requests (user text / final assistant text).
    private val history = mutableListOf<Pair<String, String>>()

    private val speech = SpeechInput(
        context = app,
        onPartial = { partialText = it },
        onResult = { text ->
            partialText = ""
            submit(text)
        },
        onError = { addAssistant(it) },
        onEnd = {
            partialText = ""
            if (status == Status.Listening) status = Status.Idle
        }
    )

    init {
        language = store.language
        hasApiKey = store.apiKey.isNotBlank()
    }

    // ---------- UI actions ----------

    fun toggleMic() {
        when (status) {
            Status.Listening -> {
                speech.stop()
                status = Status.Idle
                partialText = ""
            }
            Status.Idle -> {
                speaker.stop()
                status = Status.Listening
                speech.start(language)
            }
            Status.Thinking -> Unit
        }
    }

    fun submit(text: String) {
        val clean = text.trim()
        if (clean.isEmpty() || status == Status.Thinking) return
        speech.stop()
        viewModelScope.launch { runAgent(clean) }
    }

    fun saveSettings(apiKey: String, lang: String) {
        if (apiKey.isNotBlank()) store.apiKey = apiKey
        store.language = lang
        language = lang
        hasApiKey = store.apiKey.isNotBlank()
    }

    fun answerConfirm(ok: Boolean) {
        pendingConfirm?.answer?.complete(ok)
        pendingConfirm = null
    }

    // ---------- agent loop ----------

    private suspend fun confirm(text: String): Boolean {
        val request = ConfirmRequest(text, CompletableDeferred())
        pendingConfirm = request
        speaker.speak(text)
        return request.answer.await()
    }

    private suspend fun runAgent(userText: String) {
        messages += ChatMessage(true, userText)
        val key = store.apiKey
        if (key.isBlank()) {
            addAssistant("আগে সেটিংসে গিয়ে Claude API key দিন।")
            status = Status.Idle
            return
        }

        status = Status.Thinking
        try {
            val convo = JSONArray()
            history.takeLast(MAX_HISTORY).forEach { (role, text) -> convo.put(textMessage(role, text)) }
            convo.put(textMessage("user", userText))

            var finalText = ""
            for (step in 0 until MAX_STEPS) {
                val response = client.send(key, systemPrompt(), PhoneTools.specs, convo)
                val content = response.getJSONArray("content")
                convo.put(JSONObject().put("role", "assistant").put("content", content))

                val spoken = StringBuilder()
                val results = JSONArray()
                for (i in 0 until content.length()) {
                    val block = content.getJSONObject(i)
                    when (block.getString("type")) {
                        "text" -> spoken.append(block.getString("text"))
                        "tool_use" -> {
                            val output = tools.run(block.getString("name"), block.getJSONObject("input"))
                            results.put(
                                JSONObject()
                                    .put("type", "tool_result")
                                    .put("tool_use_id", block.getString("id"))
                                    .put("content", output)
                            )
                        }
                    }
                }

                if (results.length() == 0) {
                    finalText = spoken.toString().trim()
                    break
                }
                convo.put(JSONObject().put("role", "user").put("content", results))
            }

            if (finalText.isBlank()) finalText = "ঠিক আছে।"
            history += "user" to userText
            history += "assistant" to finalText
            addAssistant(finalText)
            speaker.speak(finalText)
        } catch (e: Exception) {
            addAssistant("সমস্যা হয়েছে: ${e.message}")
        } finally {
            status = Status.Idle
        }
    }

    private fun addAssistant(text: String) {
        messages += ChatMessage(false, text)
    }

    private fun textMessage(role: String, text: String) =
        JSONObject().put("role", role).put("content", text)

    private fun systemPrompt(): String {
        val now = ZonedDateTime.now()
            .format(DateTimeFormatter.ofPattern("EEEE, yyyy-MM-dd HH:mm (VV)", Locale.ENGLISH))
        return """
            You are a voice assistant running on the user's Android phone. You act through tools.
            The user speaks Bangla or English (possibly mixed). Reply in the language the user used.
            Your reply is read aloud, so keep it to one or two short sentences, with no markdown.
            Current date and time: $now.
            Rules:
            - Use a tool whenever the user wants something done on the phone.
            - Speech recognition can mishear names; if a contact is ambiguous or not found, ask a short question or try the other script (Bangla/English).
            - Never claim an action succeeded unless the tool result says so. Report failures honestly.
            - Calls and SMS ask the user to confirm automatically, so do not ask for confirmation again yourself.
            - If the request is unclear, ask one short clarifying question instead of guessing.
        """.trimIndent()
    }

    override fun onCleared() {
        speech.stop()
        speaker.shutdown()
        pendingConfirm?.answer?.complete(false)
    }

    companion object {
        private const val MAX_STEPS = 6
        private const val MAX_HISTORY = 10
    }
}
