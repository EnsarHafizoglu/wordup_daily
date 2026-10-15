package com.wordupdaily.wordup_daily.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

class WordUpWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            "com.wordupdaily.wordup_daily.WIDGET_STREAK_REFRESH" -> {
                BaseWordUpWidgetProvider.refreshAll(context)
            }
            "com.wordupdaily.wordup_daily.WIDGET_NEXT" -> {
                val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
                BaseWordUpWidgetProvider.advanceSelection(context, prefs)
                BaseWordUpWidgetProvider.refreshAll(context)
            }
            "com.wordupdaily.wordup_daily.WIDGET_RECALL" -> {
                val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("widget_recall_revealed", !prefs.getBoolean("widget_recall_revealed", false))
                    .apply()
                BaseWordUpWidgetProvider.refreshAll(context)
            }
            "com.wordupdaily.wordup_daily.WIDGET_SURPRISE_REVEAL" -> {
                context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
                    .edit().putBoolean("widget_surprise_revealed", true).apply()
                BaseWordUpWidgetProvider.refreshAll(context)
            }
            "com.wordupdaily.wordup_daily.WIDGET_SPEAK" -> {
                val word = (intent.getStringExtra("widget_text")
                    ?: intent.getStringExtra("widget_word"))?.trim().orEmpty()
                if (word.isNotEmpty()) speak(context.applicationContext, word, goAsync())
            }
        }
    }

    private fun speak(context: Context, word: String, pending: PendingResult) {
        val completed = AtomicBoolean(false)
        lateinit var engine: TextToSpeech
        fun finish() {
            if (!completed.compareAndSet(false, true)) return
            runCatching { engine.stop() }
            runCatching { engine.shutdown() }
            pending.finish()
        }

        engine = TextToSpeech(context) { status ->
            if (status != TextToSpeech.SUCCESS) {
                finish()
                return@TextToSpeech
            }
            val language = engine.setLanguage(Locale.US)
            if (language == TextToSpeech.LANG_MISSING_DATA || language == TextToSpeech.LANG_NOT_SUPPORTED) {
                finish()
                return@TextToSpeech
            }
            engine.setSpeechRate(0.42f)
            engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) = Unit
                override fun onDone(utteranceId: String?) = finish()
                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = finish()
                override fun onError(utteranceId: String?, errorCode: Int) = finish()
            })
            val utteranceId = "wordup-widget-${System.nanoTime()}"
            val result = engine.speak(word, TextToSpeech.QUEUE_FLUSH, Bundle(), utteranceId)
            if (result == TextToSpeech.ERROR) finish()
        }
    }
}
