package com.wordupdaily.wordup_daily

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import com.wordupdaily.wordup_daily.widget.WordUpWidgetSpeech

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        WordUpWidgetSpeech.warmUp(applicationContext)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "wordup_daily/memory_game_reminder"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            NOTIFICATION_PERMISSION_REQUEST
                        )
                    }
                    result.success(true)
                }
                "scheduleDaily" -> {
                    val hour = call.argument<Int>("hour")
                    val minute = call.argument<Int>("minute")
                    if (hour == null || minute == null) {
                        result.error("invalid_time", "A reminder time is required", null)
                    } else {
                        DailyMemoryGameAlarm.schedule(
                            this,
                            hour,
                            minute,
                            call.argument<Boolean>("completedToday") ?: false
                        )
                        result.success(null)
                    }
                }
                "cancel" -> {
                    DailyMemoryGameAlarm.cancel(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    companion object {
        private const val NOTIFICATION_PERMISSION_REQUEST = 4202
    }
}
