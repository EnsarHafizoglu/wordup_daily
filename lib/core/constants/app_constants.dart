// lib/core/constants/app_constants.dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  AppConstants._();

  static String get supabaseUrl => dotenv.env['SUPABASE_URL']!;
  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY']!;

  static const String appName = 'WordUp Daily';
  static const String appVersion = '1.0.0';

  // CEFR Seviyeleri
  static const List<String> cefrLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

  // SM-2 algoritması sabit değerleri
  static const double easinessFactor = 2.5;
  static const double easyBonus = 1.3;
  static const int minIntervalDays = 1;
}
