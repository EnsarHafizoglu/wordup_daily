package com.wordupdaily.wordup_daily.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject
import com.wordupdaily.wordup_daily.MainActivity
import com.wordupdaily.wordup_daily.R
import java.util.Calendar
import java.text.SimpleDateFormat
import java.util.Locale

open class BaseWordUpWidgetProvider : HomeWidgetProvider() {
    protected open val style = WidgetStyle.DAILY

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        render(context, appWidgetManager, appWidgetIds, widgetData, style)
    }

    companion object {
        private const val PREFS = "HomeWidgetPreferences"
        private const val NEXT_ACTION = "com.wordupdaily.wordup_daily.WIDGET_NEXT"
        private const val STREAK_REFRESH_ACTION = "com.wordupdaily.wordup_daily.WIDGET_STREAK_REFRESH"
        private const val SPEAK_ACTION = "com.wordupdaily.wordup_daily.WIDGET_SPEAK"

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val providers = listOf(
                WordUpExampleWidgetProvider::class.java to WidgetStyle.DAILY,
                WordUpMinimalWidgetProvider::class.java to WidgetStyle.MINI,
                WordUpJournalWidgetProvider::class.java to WidgetStyle.LARGE,
                WordUpRecallWidgetProvider::class.java to WidgetStyle.RECALL
            )
            providers.forEach { (provider, style) ->
                val ids = manager.getAppWidgetIds(ComponentName(context, provider))
                if (ids.isNotEmpty()) render(context, manager, ids, prefs, style)
            }
        }

        private fun render(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray,
            prefs: SharedPreferences,
            style: WidgetStyle
        ) {
            scheduleNext(context, prefs)
            val words = runCatching {
                JSONArray(prefs.getString("widget_word_catalog", "[]"))
            }.getOrDefault(JSONArray())
            val day = Calendar.getInstance().get(Calendar.DAY_OF_YEAR) - 1
            val offset = prefs.getInt("widget_word_offset", 0)
            val index = if (words.length() > 0) Math.floorMod(day + offset, words.length()) else 0
            val selectedId = prefs.getString("widget_current_word_id", "").orEmpty()
            val selected = (0 until words.length()).firstOrNull {
                words.optJSONObject(it)?.optString("id") == selectedId
            }
            val item = if (words.length() > 0) words.optJSONObject(selected ?: index) else null
            val word = item?.optString("word")?.takeIf { it.isNotBlank() } ?: "WordUp Daily"
            val level = item?.optString("level")?.takeIf { it.isNotBlank() } ?: "A1"
            val levelColor = when (level.uppercase(Locale.ROOT)) {
                "A1" -> android.graphics.Color.rgb(125, 154, 112)
                "A2" -> android.graphics.Color.rgb(113, 139, 104)
                "B1" -> android.graphics.Color.rgb(86, 135, 127)
                "B2" -> android.graphics.Color.rgb(63, 107, 101)
                "C1" -> android.graphics.Color.rgb(189, 112, 87)
                "C2" -> android.graphics.Color.rgb(184, 135, 67)
                else -> android.graphics.Color.rgb(119, 122, 88)
            }
            val count = prefs.getInt("widget_study_count", 0)
            val goal = prefs.getInt("widget_daily_goal", 10).coerceAtLeast(1)
            val streak = activeStreak(prefs)
            val layout = when (style) {
                WidgetStyle.MINI -> R.layout.wordup_widget_mini
                WidgetStyle.DAILY -> R.layout.wordup_widget
                WidgetStyle.LARGE -> R.layout.wordup_widget_large
                WidgetStyle.RECALL -> R.layout.wordup_widget_recall
            }

            ids.forEach { id ->
                val views = RemoteViews(context.packageName, layout)
                views.setTextViewText(R.id.widget_word, word)
                views.setTextViewText(R.id.widget_meaning, item?.optString("meaning_tr") ?: "Günün kelimesi")
                views.setTextViewText(R.id.widget_level, level)
                views.setTextColor(R.id.widget_level, levelColor)
                views.setTextViewText(R.id.widget_streak, "🔥 $streak gün")
                if (style == WidgetStyle.LARGE) {
                    views.setTextViewText(R.id.widget_date, SimpleDateFormat("EEEE, MMM d", Locale.ENGLISH).format(Calendar.getInstance().time))
                    views.setTextViewText(R.id.widget_progress_text, "$count / $goal Words")
                    views.setProgressBar(R.id.widget_progress, 100, (count * 100 / goal).coerceIn(0, 100), false)
                }
                if (style == WidgetStyle.DAILY) {
                    views.setTextViewText(R.id.widget_example_en, item?.optString("example_en") ?: "")
                    views.setTextViewText(R.id.widget_example_tr, item?.optString("example_tr") ?: "")
                }
                if (style == WidgetStyle.LARGE) {
                    views.setTextViewText(R.id.widget_example, item?.optString("example_en") ?: "")
                    views.setTextViewText(R.id.widget_example_tr, item?.optString("example_tr") ?: "")
                    views.setTextViewText(R.id.widget_pronunciation, item?.optString("pronunciation") ?: "")
                    val revealed = prefs.getBoolean("widget_surprise_revealed", false)
                    views.setViewVisibility(R.id.widget_meaning, if (revealed) android.view.View.VISIBLE else android.view.View.GONE)
                    views.setViewVisibility(R.id.widget_example_tr, if (revealed) android.view.View.VISIBLE else android.view.View.GONE)
                    views.setTextViewText(R.id.widget_surprise_prompt, if (revealed) "Anlamı ve çevirisi gösterildi." else "Örnek cümleden anlamını tahmin et!")
                    views.setTextViewText(R.id.widget_reveal_button, if (revealed) "Cevap Açıldı ✓" else "Sürprizi Aç ✨")
                    views.setViewVisibility(R.id.widget_reveal_button, if (revealed) android.view.View.GONE else android.view.View.VISIBLE)
                }
                if (style == WidgetStyle.RECALL) {
                    val revealed = prefs.getBoolean("widget_recall_revealed", false)
                    views.setTextViewText(
                        R.id.widget_recall_answer,
                        if (revealed) item?.optString("meaning_tr") ?: "" else "••••••••••••"
                    )
                    views.setTextViewText(R.id.widget_recall_action_text, if (revealed) "Tekrarla" else "Cevabı gör")
                    views.setContentDescription(R.id.widget_recall_action_text, if (revealed) "Cevabı gizle" else "Cevabı göster")
                    views.setTextViewText(R.id.widget_recall_example, item?.optString("example_en") ?: "")
                    views.setTextViewText(R.id.widget_recall_example_tr, item?.optString("example_tr") ?: "")
                    views.setViewVisibility(R.id.widget_recall_example_tr, if (revealed) android.view.View.VISIBLE else android.view.View.GONE)
                    views.setTextViewText(R.id.widget_recall_feedback, if (revealed) "Tekrar kaydı için uygulamada çalış." else "Önce anlamı tahmin et, sonra cevabı aç!")
                }
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    openLearnIntent(context, id, item?.optString("id").orEmpty())
                )
                views.setOnClickPendingIntent(R.id.widget_speak, speakIntent(context, id, word))
                if (style == WidgetStyle.DAILY) {
                    views.setOnClickPendingIntent(
                        R.id.widget_speak_example,
                        speakIntent(context, id + 100000, item?.optString("example_en").orEmpty())
                    )
                }
                views.setOnClickPendingIntent(R.id.widget_next, nextIntent(context, id))
                if (style == WidgetStyle.RECALL) {
                    views.setOnClickPendingIntent(R.id.widget_recall_action_text, recallIntent(context, id))
                }
                if (style == WidgetStyle.LARGE) {
                    views.setOnClickPendingIntent(
                        R.id.widget_speak_example,
                        speakIntent(context, id + 100000, item?.optString("example_en").orEmpty())
                    )
                    views.setOnClickPendingIntent(R.id.widget_reveal_button, surpriseIntent(context, id))
                }
                manager.updateAppWidget(id, views)
            }
        }

        private fun openLearnIntent(context: Context, id: Int, wordId: String): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                data = Uri.parse("wordupdaily:///learn?source=widget&wordId=$wordId")
            }
            return PendingIntent.getActivity(
                context, id * 3, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun speakIntent(context: Context, id: Int, word: String): PendingIntent {
            val intent = Intent(context, WordUpWidgetActionReceiver::class.java).apply {
                action = SPEAK_ACTION
                putExtra("widget_text", word)
            }
            return PendingIntent.getBroadcast(
                context, id * 3 + 1, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun nextIntent(context: Context, id: Int): PendingIntent {
            val intent = Intent(context, WordUpWidgetActionReceiver::class.java).apply {
                action = NEXT_ACTION
            }
            return PendingIntent.getBroadcast(
                context, id * 3 + 2, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        fun advanceSelection(context: Context, prefs: SharedPreferences) {
            val order = runCatching {
                JSONArray(prefs.getString("widget_selection_order", "[]"))
            }.getOrDefault(JSONArray())
            if (order.length() == 0) return
            val currentId = prefs.getString("widget_current_word_id", "").orEmpty()
            val currentIndex = (0 until order.length()).firstOrNull {
                order.optString(it) == currentId
            } ?: -1
            val nextId = order.optString((currentIndex + 1) % order.length())
            val recent = runCatching {
                JSONArray(prefs.getString("widget_recent_ids", "[]"))
            }.getOrDefault(JSONArray())
            val updatedRecent = JSONArray()
            for (index in 0 until recent.length()) {
                val id = recent.optString(index)
                if (id != nextId) updatedRecent.put(id)
            }
            updatedRecent.put(nextId)
            while (updatedRecent.length() > 8) updatedRecent.remove(0)
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT)
                .format(Calendar.getInstance().time)
            val shownToday = if (prefs.getString("widget_shown_date", "") == today) runCatching {
                JSONArray(prefs.getString("widget_shown_today", "[]"))
            }.getOrDefault(JSONArray()) else JSONArray()
            if ((0 until shownToday.length()).none { shownToday.optString(it) == nextId }) {
                shownToday.put(nextId)
            }
            val seenIds = runCatching {
                JSONArray(prefs.getString("widget_seen_word_ids", "[]"))
            }.getOrDefault(JSONArray())
            val seenBefore = (0 until seenIds.length()).any { seenIds.optString(it) == nextId }
            if (!seenBefore) {
                seenIds.put(nextId)
            }
            val newShownDate = prefs.getString("widget_new_shown_date", "")
            val newShown = if (newShownDate == today) runCatching {
                JSONArray(prefs.getString("widget_new_shown_today", "[]"))
            }.getOrDefault(JSONArray()) else JSONArray()
            val progress = runCatching {
                JSONObject(prefs.getString("widget_progress_catalog", "{}"))
            }.getOrDefault(JSONObject())
            val status = progress.optJSONObject(nextId)?.optString("status", "new") ?: "new"
            val studyDate = prefs.getString("widget_study_date", "")
            val studyCount = if (studyDate == today) prefs.getInt("widget_study_count", 0) else 0
            val dailyGoal = prefs.getInt("widget_daily_goal", 10).coerceAtLeast(0)
            if (!seenBefore && status == "new" && maxOf(studyCount, newShown.length()) < dailyGoal) {
                newShown.put(nextId)
            }
            val now = System.currentTimeMillis()
            val mode = prefs.getString("widget_mode", "smart")
            val hours = prefs.getInt("widget_interval_hours", 2)
            val nextAt = if (mode == "daily") {
                Calendar.getInstance().apply {
                    add(Calendar.DAY_OF_YEAR, 1)
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }.timeInMillis
            } else if (hours <= 0) Long.MAX_VALUE else now + hours * 60L * 60L * 1000L
            prefs.edit()
                .putString("widget_current_word_id", nextId)
                .putString("widget_recent_ids", updatedRecent.toString())
                .putString("widget_seen_word_ids", seenIds.toString())
                .putString("widget_shown_date", today)
                .putString("widget_shown_today", shownToday.toString())
                .putString("widget_new_shown_date", today)
                .putString("widget_new_shown_today", newShown.toString())
                .putString("widget_selected_at", java.time.Instant.ofEpochMilli(now).toString())
                .putString(
                    "widget_next_change_at",
                    if (nextAt == Long.MAX_VALUE) "9999-12-31T00:00:00Z"
                    else java.time.Instant.ofEpochMilli(nextAt).toString()
                )
                .putBoolean("widget_recall_revealed", false)
                .putBoolean("widget_surprise_revealed", false)
                .apply()
            if (nextAt != Long.MAX_VALUE) {
                val alarmIntent = Intent(context, WordUpWidgetActionReceiver::class.java).apply {
                    action = NEXT_ACTION
                }
                val alarm = PendingIntent.getBroadcast(
                    context, 9876, alarmIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val manager = context.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
                manager.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, nextAt, alarm)
            }
        }

        private fun scheduleNext(context: Context, prefs: SharedPreferences) {
            scheduleStreakRefresh(context)
            val alarmIntent = Intent(context, WordUpWidgetActionReceiver::class.java).apply {
                action = NEXT_ACTION
            }
            val alarm = PendingIntent.getBroadcast(
                context, 9876, alarmIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val manager = context.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
            val nextAt = runCatching {
                java.time.Instant.parse(
                    prefs.getString("widget_next_change_at", "").orEmpty()
                ).toEpochMilli()
            }.getOrNull()
            if (nextAt == null || nextAt > System.currentTimeMillis() + 24L * 365 * 24 * 60 * 60 * 1000) {
                manager.cancel(alarm)
                return
            }
            manager.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, nextAt, alarm)
        }

        private fun scheduleStreakRefresh(context: Context) {
            val intent = Intent(context, WordUpWidgetActionReceiver::class.java).apply {
                action = STREAK_REFRESH_ACTION
            }
            val pending = PendingIntent.getBroadcast(
                context, 9877, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val nextMidnight = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 5)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
            alarm.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, nextMidnight, pending)
        }

        private fun activeStreak(prefs: SharedPreferences): Int {
            val lastStudyDate = prefs.getString("widget_streak_last_study_date", "").orEmpty()
            if (lastStudyDate.isBlank()) return 0
            val dateFormat = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT)
            val today = Calendar.getInstance()
            val yesterday = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -1) }
            val isActive = lastStudyDate == dateFormat.format(today.time) ||
                lastStudyDate == dateFormat.format(yesterday.time)
            return if (isActive) prefs.getInt("widget_streak_count", 0) else 0
        }

        private fun recallIntent(context: Context, id: Int): PendingIntent {
            val intent = Intent(context, WordUpWidgetActionReceiver::class.java).apply {
                action = "com.wordupdaily.wordup_daily.WIDGET_RECALL"
            }
            return PendingIntent.getBroadcast(
                context, id * 3 + 3, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun surpriseIntent(context: Context, id: Int): PendingIntent {
            val intent = Intent(context, WordUpWidgetActionReceiver::class.java).apply {
                action = "com.wordupdaily.wordup_daily.WIDGET_SURPRISE_REVEAL"
            }
            return PendingIntent.getBroadcast(
                context, id * 7 + 4,
                intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

    }
}

enum class WidgetStyle { MINI, DAILY, LARGE, RECALL }

class WordUpExampleWidgetProvider : BaseWordUpWidgetProvider() {
    override val style = WidgetStyle.DAILY
}

class WordUpMinimalWidgetProvider : BaseWordUpWidgetProvider() {
    override val style = WidgetStyle.MINI
}

class WordUpJournalWidgetProvider : BaseWordUpWidgetProvider() {
    override val style = WidgetStyle.LARGE
}

class WordUpRecallWidgetProvider : BaseWordUpWidgetProvider() {
    override val style = WidgetStyle.RECALL
}
