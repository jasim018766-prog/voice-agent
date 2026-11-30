package com.voiceagent.app

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject

/**
 * Claude Messages API with tool use.
 *
 * NOTE: for a published app, do NOT ship an API key inside the app. Route requests
 * through your own backend that holds the key. In this MVP the user pastes their own key.
 */
class ClaudeProvider(private val apiKey: String) : LlmProvider {

    override fun newSession(
        system: String,
        history: List<Pair<String, String>>,
        userText: String
    ): LlmSession = Session(system, history, userText)

    private inner class Session(
        private val system: String,
        history: List<Pair<String, String>>,
        userText: String
    ) : LlmSession {

        private val convo = JSONArray()

        init {
            history.forEach { (role, text) ->
                convo.put(JSONObject().put("role", role).put("content", text))
            }
            convo.put(JSONObject().put("role", "user").put("content", userText))
        }

        override suspend fun generate(): LlmTurn {
            val body = JSONObject()
                .put("model", MODEL)
                .put("max_tokens", 1024)
                .put("system", system)
                .put("tools", PhoneTools.specs)
                .put("messages", convo)

            val response = post(body)
            val content = response.getJSONArray("content")
            convo.put(JSONObject().put("role", "assistant").put("content", content))

            val text = StringBuilder()
            val calls = mutableListOf<ToolCall>()
            for (i in 0 until content.length()) {
                val block = content.getJSONObject(i)
                when (block.getString("type")) {
                    "text" -> text.append(block.getString("text"))
                    "tool_use" -> calls += ToolCall(
                        block.getString("id"),
                        block.getString("name"),
                        block.getJSONObject("input")
                    )
                }
            }
            return LlmTurn(text.toString(), calls)
        }

        override fun addToolResults(results: List<Pair<ToolCall, String>>) {
            val blocks = JSONArray()
            for ((call, output) in results) {
                blocks.put(
                    JSONObject()
                        .put("type", "tool_result")
                        .put("tool_use_id", call.id)
                        .put("content", output)
                )
            }
            convo.put(JSONObject().put("role", "user").put("content", blocks))
        }
    }

    private suspend fun post(body: JSONObject): JSONObject = withContext(Dispatchers.IO) {
        val request = Request.Builder()
            .url(URL)
            .header("x-api-key", apiKey)
            .header("anthropic-version", "2023-06-01")
            .post(body.toString().toRequestBody("application/json".toMediaType()))
            .build()

        httpClient.newCall(request).execute().use { response ->
            val text = response.body?.string().orEmpty()
            if (!response.isSuccessful) throw ApiException(response.code, "Claude API ${response.code}: $text")
            JSONObject(text)
        }
    }

    companion object {
        const val URL = "https://api.anthropic.com/v1/messages"
        const val MODEL = "claude-sonnet-5-5"
    }
}
