package com.wordupdaily.wordup_daily

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar
import java.util.Locale

internal object DailyMemoryGameAlarm {
    private const val CHANNEL_ID = "daily_memory_game"
    private const val NOTIFICATION_ID = 4201
    private const val ALARM_REQUEST_CODE = 4201
    private const val PREFERENCES = "FlutterSharedPreferences"

    fun schedule(context: Context, hour: Int, minute: Int, completedToday: Boolean) {
        val now = Calendar.getInstance()
        val next = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (completedToday || !next.after(now)) next.add(Calendar.DAY_OF_YEAR, 1)

        val intent = Intent(context, DailyMemoryGameReceiver::class.java)
            .setAction("com.wordupdaily.wordup_daily.DAILY_MEMORY_GAME")
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.setInexactRepeating(
            AlarmManager.RTC_WAKEUP,
            next.timeInMillis,
            AlarmManager.INTERVAL_DAY,
            pendingIntent
        )
    }

    fun cancel(context: Context) {
        val intent = Intent(context, DailyMemoryGameReceiver::class.java)
            .setAction("com.wordupdaily.wordup_daily.DAILY_MEMORY_GAME")
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager)
            .cancel(pendingIntent)
        pendingIntent.cancel()
    }

    fun rescheduleFromPreferences(context: Context) {
        val prefs = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        // Flutter's SharedPreferences plugin may persist integer values as Long.
        val hour = (prefs.all["flutter.memory_game_reminder_hour"] as? Number)?.toInt() ?: -1
        val minute = (prefs.all["flutter.memory_game_reminder_minute"] as? Number)?.toInt() ?: -1
        if (hour !in 0..23 || minute !in 0..59) return
        if (!prefs.getBoolean("flutter.memory_game_reminder_enabled", true)) return
        val today = java.text.SimpleDateFormat("yyyy-MM-dd", Locale.US)
            .format(Calendar.getInstance().time)
        val completedToday = prefs.getString("flutter.memory_game_completed_date", null) == today
        schedule(context, hour, minute, completedToday)
    }

    fun showNotification(context: Context, hasWords: Boolean) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Günlük hafıza oyunu",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply { description = "Günlük kelime tekrarını hatırlatır." }
            )
        }
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle(
                if (hasWords) "Günlük hafıza tekrarı" else "Günlük öğrenme zamanı"
            )
            .setContentText(
                if (hasWords) {
                    "Bugün öğrendiğin kelimeleri eşleştirme oyunuyla pekiştir."
                } else {
                    "Wordrive'da kısa bir İngilizce çalışması için hazır mısın?"
                }
            )
            .setContentIntent(contentIntent)
            .setAutoCancel(true)
            .build()
        manager.notify(NOTIFICATION_ID, notification)
    }
}

class DailyMemoryGameReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_PRIVATE
        )
        val today = java.text.SimpleDateFormat("yyyy-MM-dd", Locale.US)
            .format(Calendar.getInstance().time)
        val studyWordCount = (prefs.all["flutter.memory_game_today_word_count"] as? Number)
            ?.toInt() ?: 0
        val hasWords = prefs.getString("flutter.memory_game_words_date", null) == today &&
            studyWordCount >= 2
        val completedToday = prefs.getString("flutter.memory_game_completed_date", null) == today
        val enabled = prefs.getBoolean("flutter.memory_game_reminder_enabled", true)
        if (!enabled || completedToday) return
        DailyMemoryGameAlarm.showNotification(context, hasWords)
    }
}

class DailyMemoryGameBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        DailyMemoryGameAlarm.rescheduleFromPreferences(context)
    }
}
