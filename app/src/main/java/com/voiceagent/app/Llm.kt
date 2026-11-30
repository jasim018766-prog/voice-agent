package com.voiceagent.app

import okhttp3.OkHttpClient
import org.json.JSONObject
import java.io.IOException
import java.util.concurrent.TimeUnit

/** One tool the model wants to run. [id] may be empty (Gemini often omits it). */
data class ToolCall(val id: String, val name: String, val args: JSONObject)

/** One model reply: spoken text and/or tool calls. No calls means the answer is final. */
data class LlmTurn(val text: String, val calls: List<ToolCall>)

class ApiException(val code: Int, message: String) : IOException(message)

/** A single user request, possibly spanning several model <-> tool round trips. */
interface LlmSession {
    suspend fun generate(): LlmTurn
    fun addToolResults(results: List<Pair<ToolCall, String>>)
}

interface LlmProvider {
    /** [history] holds plain text turns with roles "user" / "assistant". */
    fun newSession(system: String, history: List<Pair<String, String>>, userText: String): LlmSession
}

internal val httpClient: OkHttpClient = OkHttpClient.Builder()
    .connectTimeout(20, TimeUnit.SECONDS)
    .readTimeout(60, TimeUnit.SECONDS)
    .build()

/** Picks the provider from the key format: Claude keys start with "sk-ant", Gemini keys with "AIza". */
fun providerFor(apiKey: String, geminiModel: String): LlmProvider =
    if (apiKey.startsWith("sk-ant")) ClaudeProvider(apiKey) else GeminiProvider(apiKey, geminiModel)

fun providerName(apiKey: String): String =
    if (apiKey.startsWith("sk-ant")) "Claude" else "Gemini"
