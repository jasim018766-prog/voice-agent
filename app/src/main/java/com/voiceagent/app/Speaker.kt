package com.voiceagent.app

import android.content.Context
import android.speech.tts.TextToSpeech
import java.util.Locale

/** Text-to-speech that picks Bangla or English based on the text itself. */
class Speaker(context: Context) {

    private var ready = false
    private val tts: TextToSpeech = TextToSpeech(context.applicationContext) { status ->
        ready = status == TextToSpeech.SUCCESS
    }

    fun speak(text: String) {
        if (!ready || text.isBlank()) return
        val isBangla = text.any { it in 'ঀ'..'৿' }
        val locale = if (isBangla) Locale("bn", "BD") else Locale.US
        val result = tts.setLanguage(locale)
        if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
            tts.setLanguage(Locale.US)
        }
        tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "voiceagent")
    }

    fun stop() {
        tts.stop()
    }

    fun shutdown() {
        tts.stop()
        tts.shutdown()
    }
}
