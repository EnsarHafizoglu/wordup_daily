package com.wordupdaily.wordup_daily.widget

import android.content.Context
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

/** Keeps Android's speech engine warm while the app process is alive. */
object WordUpWidgetSpeech {
    private data class QueuedSpeech(val text: String, val finish: () -> Unit)

    private var engine: TextToSpeech? = null
    private var ready = false
    private val queued = mutableListOf<QueuedSpeech>()
    private val active = mutableMapOf<String, () -> Unit>()

    @Synchronized
    fun warmUp(context: Context) {
        if (engine != null) return
        engine = TextToSpeech(context.applicationContext) { status ->
            val tts = synchronized(this) { engine } ?: return@TextToSpeech
            if (status != TextToSpeech.SUCCESS) {
                val failed = synchronized(this) {
                    ready = false
                    engine = null
                    queued.toList().also { queued.clear() }
                }
                runCatching { tts.shutdown() }
                failed.forEach { it.finish() }
                return@TextToSpeech
            }

            val language = tts.setLanguage(Locale.US)
            if (language == TextToSpeech.LANG_MISSING_DATA || language == TextToSpeech.LANG_NOT_SUPPORTED) {
                val failed = synchronized(this) {
                    engine = null
                    queued.toList().also { queued.clear() }
                }
                runCatching { tts.shutdown() }
                failed.forEach { it.finish() }
                return@TextToSpeech
            }

            tts.setSpeechRate(0.78f)
            tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) = Unit
                override fun onDone(utteranceId: String?) = finishUtterance(utteranceId)
                override fun onStop(utteranceId: String?, interrupted: Boolean) = finishUtterance(utteranceId)
                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = finishUtterance(utteranceId)
                override fun onError(utteranceId: String?, errorCode: Int) = finishUtterance(utteranceId)
            })

            val waiting = synchronized(this) {
                ready = true
                queued.toList().also { queued.clear() }
            }
            waiting.forEach { speakReady(tts, it) }
        }
    }

    fun speak(context: Context, text: String, onFinished: () -> Unit) {
        val request = QueuedSpeech(text, onFinished)
        val tts = synchronized(this) {
            if (!ready || engine == null) {
                queued.add(request)
                null
            } else engine
        }
        if (tts == null) warmUp(context) else speakReady(tts, request)
    }

    private fun speakReady(tts: TextToSpeech, request: QueuedSpeech) {
        val id = "wordup-widget-${System.nanoTime()}"
        val once = AtomicBoolean(false)
        val finish = {
            if (once.compareAndSet(false, true)) {
                synchronized(this) { active.remove(id) }
                request.finish()
            }
        }
        synchronized(this) { active[id] = finish }
        if (tts.speak(request.text, TextToSpeech.QUEUE_FLUSH, Bundle(), id) == TextToSpeech.ERROR) finish()
    }

    private fun finishUtterance(id: String?) {
        if (id == null) return
        val finish = synchronized(this) { active.remove(id) }
        finish?.invoke()
    }
}
