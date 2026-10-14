import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/router.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'database/database_helper.dart';
import 'data/repositories/vocabulary_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
  );

  final databaseHelper = DatabaseHelper();
  await databaseHelper.db;
  await VocabularyRepository(databaseHelper).initialize();
  runApp(
    const ProviderScope(
      child: WordUpApp(),
    ),
  );
}

class WordUpApp extends ConsumerWidget {
  const WordUpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'WordUp Daily',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
