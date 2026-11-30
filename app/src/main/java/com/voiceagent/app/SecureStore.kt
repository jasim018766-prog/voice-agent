package com.voiceagent.app

import android.content.Context
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey

/** Stores the API key and language choice encrypted on-device. */
class SecureStore(context: Context) {

    private val prefs = EncryptedSharedPreferences.create(
        context,
        "voiceagent_secure",
        MasterKey.Builder(context).setKeyScheme(MasterKey.KeyScheme.AES256_GCM).build(),
        EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
        EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
    )

    var apiKey: String
        get() = prefs.getString("api_key", "") ?: ""
        set(value) = prefs.edit().putString("api_key", value.trim()).apply()

    /** Gemini model code, used only when the saved key is a Gemini key. */
    var geminiModel: String
        get() = prefs.getString("gemini_model", GeminiProvider.DEFAULT_MODEL) ?: GeminiProvider.DEFAULT_MODEL
        set(value) = prefs.edit().putString("gemini_model", value.trim().ifEmpty { GeminiProvider.DEFAULT_MODEL }).apply()

    /** "bn-BD" or "en-US" */
    var language: String
        get() = prefs.getString("language", "bn-BD") ?: "bn-BD"
        set(value) = prefs.edit().putString("language", value).apply()
}
