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
    var keyHint by mutableStateOf("")
        private set
    var geminiModel by mutableStateOf(GeminiProvider.DEFAULT_MODEL)
        private set

    private val store = SecureStore(app)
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
        geminiModel = store.geminiModel
        refreshKeyState()
    }

    private fun refreshKeyState() {
        val key = store.apiKey
        hasApiKey = key.isNotBlank()
        keyHint = if (key.isBlank()) "" else "Gemini key: …${key.takeLast(4)}"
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

    fun saveSettings(apiKey: String, lang: String, model: String) {
        if (apiKey.isNotBlank()) store.apiKey = apiKey
        store.language = lang
        store.geminiModel = model
        language = lang
        geminiModel = store.geminiModel
        refreshKeyState()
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
            addAssistant("আগে সেটিংসে গিয়ে Gemini API key দিন।")
            status = Status.Idle
            return
        }

        status = Status.Thinking
        try {
            val session = providerFor(key, store.geminiModel)
                .newSession(systemPrompt(), history.takeLast(MAX_HISTORY), userText)

            var finalText = ""
            for (step in 0 until MAX_STEPS) {
                val turn = session.generate()
                if (turn.calls.isEmpty()) {
                    finalText = turn.text.trim()
                    break
                }
                session.addToolResults(turn.calls.map { call -> call to tools.run(call.name, call.args) })
            }

            if (finalText.isBlank()) finalText = "ঠিক আছে।"
            history += "user" to userText
            history += "assistant" to finalText
            addAssistant(finalText)
            speaker.speak(finalText)
        } catch (e: Exception) {
            addAssistant(friendlyError(e))
        } finally {
            status = Status.Idle
        }
    }

    private fun friendlyError(e: Exception): String {
        if (e is ApiException) {
            val msg = e.message.orEmpty()
            return when {
                e.code == 401 || (e.code == 400 && msg.contains("API key", ignoreCase = true)) ->
                    "API key ঠিক নয়। সেটিংসে গিয়ে সঠিক key বসান।"
                e.code == 403 -> "এই key দিয়ে অনুমতি নেই। key বা বিলিং/প্ল্যান চেক করুন।"
                e.code == 404 -> "মডেলের নাম ঠিক নয়। সেটিংসে মডেলের নাম বদলে দেখুন।"
                e.code == 429 -> "ফ্রি ব্যবহারের সীমা শেষ (সব মডেলেই)। কিছুক্ষণ পরে বা কাল আবার চেষ্টা করুন।"
                else -> "সমস্যা হয়েছে: $msg"
            }
        }
        if (e is java.net.UnknownHostException || e is java.net.SocketTimeoutException) {
            return "ইন্টারনেট সংযোগ ঠিক আছে কিনা দেখুন।"
        }
        return "সমস্যা হয়েছে: ${e.message}"
    }

    private fun addAssistant(text: String) {
        messages += ChatMessage(false, text)
    }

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
