package com.voiceagent.app

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException

/** Google Gemini generateContent API with function calling. */
class GeminiProvider(private val apiKey: String, model: String) : LlmProvider {

    private val model = model.trim().ifEmpty { DEFAULT_MODEL }

    override fun newSession(
        system: String,
        history: List<Pair<String, String>>,
        userText: String
    ): LlmSession = Session(system, history, userText)

    private inner class Session(
        system: String,
        history: List<Pair<String, String>>,
        userText: String
    ) : LlmSession {

        private val systemInstruction =
            JSONObject().put("parts", JSONArray().put(JSONObject().put("text", system)))
        private val contents = JSONArray()

        init {
            history.forEach { (role, text) ->
                contents.put(textContent(if (role == "assistant") "model" else "user", text))
            }
            contents.put(textContent("user", userText))
        }

        override suspend fun generate(): LlmTurn {
            val body = JSONObject()
                .put("systemInstruction", systemInstruction)
                .put("contents", contents)
                .put("tools", TOOLS)

            val response = post(body)
            val candidate = response.optJSONArray("candidates")?.optJSONObject(0)
            val content = candidate?.optJSONObject("content")
            if (content == null) {
                val reason = candidate?.optString("finishReason")
                    ?: response.optJSONObject("promptFeedback")?.optString("blockReason").orEmpty()
                throw IOException("Gemini কোনো উত্তর দেয়নি ($reason)")
            }
            val parts = content.optJSONArray("parts") ?: JSONArray()

            // Keep the model's content exactly as returned (it may carry thought signatures
            // that must be sent back together with the function results).
            if (parts.length() > 0) {
                if (!content.has("role")) content.put("role", "model")
                contents.put(content)
            }

            val text = StringBuilder()
            val calls = mutableListOf<ToolCall>()
            for (i in 0 until parts.length()) {
                val part = parts.getJSONObject(i)
                val call = part.optJSONObject("functionCall")
                if (call != null) {
                    calls += ToolCall(
                        call.optString("id"),
                        call.getString("name"),
                        call.optJSONObject("args") ?: JSONObject()
                    )
                } else if (part.has("text") && !part.optBoolean("thought", false)) {
                    text.append(part.getString("text"))
                }
            }
            return LlmTurn(text.toString(), calls)
        }

        override fun addToolResults(results: List<Pair<ToolCall, String>>) {
            val parts = JSONArray()
            for ((call, output) in results) {
                val fr = JSONObject()
                    .put("name", call.name)
                    .put("response", JSONObject().put("result", output))
                if (call.id.isNotEmpty()) fr.put("id", call.id)
                parts.put(JSONObject().put("functionResponse", fr))
            }
            contents.put(JSONObject().put("role", "user").put("parts", parts))
        }

        private fun textContent(role: String, text: String) =
            JSONObject()
                .put("role", role)
                .put("parts", JSONArray().put(JSONObject().put("text", text)))
    }

    private suspend fun post(body: JSONObject): JSONObject = withContext(Dispatchers.IO) {
        val request = Request.Builder()
            .url("https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent")
            .header("x-goog-api-key", apiKey)
            .post(body.toString().toRequestBody("application/json".toMediaType()))
            .build()

        httpClient.newCall(request).execute().use { response ->
            val text = response.body?.string().orEmpty()
            if (!response.isSuccessful) {
                val detail = try {
                    JSONObject(text).getJSONObject("error").getString("message")
                } catch (e: Exception) {
                    text
                }
                throw ApiException(response.code, "Gemini API ${response.code}: $detail")
            }
            JSONObject(text)
        }
    }

    companion object {
        const val DEFAULT_MODEL = "gemini-3.8-flash"

        /** Same tool list as Claude's, converted to Gemini's functionDeclarations format. */
        private val TOOLS: JSONArray by lazy {
            val declarations = JSONArray()
            for (i in 0 until PhoneTools.specs.length()) {
                val tool = PhoneTools.specs.getJSONObject(i)
                declarations.put(
                    JSONObject()
                        .put("name", tool.getString("name"))
                        .put("description", tool.getString("description"))
                        .put("parameters", upperCaseTypes(tool.getJSONObject("input_schema")))
                )
            }
            JSONArray().put(JSONObject().put("functionDeclarations", declarations))
        }

        /** Gemini's schema enum uses upper-case type names (STRING, INTEGER, OBJECT). */
        private fun upperCaseTypes(schema: JSONObject): JSONObject {
            val out = JSONObject()
            for (key in schema.keys()) {
                val value = schema.get(key)
                out.put(
                    key,
                    when {
                        key == "type" && value is String -> value.uppercase()
                        value is JSONObject -> upperCaseTypes(value)
                        else -> value
                    }
                )
            }
            return out
        }
    }
}
