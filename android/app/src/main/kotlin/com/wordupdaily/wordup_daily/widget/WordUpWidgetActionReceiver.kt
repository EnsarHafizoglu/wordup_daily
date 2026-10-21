package com.wordupdaily.wordup_daily.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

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
                val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("widget_surprise_revealed", !prefs.getBoolean("widget_surprise_revealed", false))
                    .apply()
                BaseWordUpWidgetProvider.refreshAll(context)
            }
            "com.wordupdaily.wordup_daily.WIDGET_SPEAK" -> {
                val word = (intent.getStringExtra("widget_text")
                    ?: intent.getStringExtra("widget_word"))?.trim().orEmpty()
                if (word.isNotEmpty()) {
                    val pending = goAsync()
                    WordUpWidgetSpeech.speak(context.applicationContext, word) { pending.finish() }
                }
            }
        }
    }

}
