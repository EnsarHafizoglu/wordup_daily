import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/daily_review_repository.dart';
import '../../database/database_helper.dart';

class MemoryGameReminderService {
  MemoryGameReminderService._();

  static const hourKey = 'memory_game_reminder_hour';
  static const minuteKey = 'memory_game_reminder_minute';
  static const enabledKey = 'memory_game_reminder_enabled';
  static const _channel = MethodChannel('wordup_daily/memory_game_reminder');

  static Future<void> initialize({bool requestPermission = false}) async {
    if (requestPermission) {
      await _channel.invokeMethod<bool>('requestPermission');
    }
  }

  static Future<void> scheduleDaily({
    required int hour,
    required int minute,
    bool completedToday = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(enabledKey) == false) {
      await cancel();
      return;
    }
    final studyWordCount =
        await DailyReviewRepository(DatabaseHelper()).getTodayStudyWordCount();
    await prefs.setString(
      'memory_game_words_date',
      DailyReviewRepository.dateKey(),
    );
    await prefs.setInt('memory_game_today_word_count', studyWordCount);
    if (studyWordCount < 2) {
      await cancel();
      return;
    }
    await _channel.invokeMethod<void>('scheduleDaily', {
      'hour': hour,
      'minute': minute,
      'completedToday': completedToday,
    });
  }

  static Future<void> cancel() => _channel.invokeMethod<void>('cancel');
}
