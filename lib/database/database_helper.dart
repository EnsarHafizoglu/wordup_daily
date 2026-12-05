import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _db;
  static Future<Database>? _dbFuture;

  Future<Database> get db async {
    if (_db != null) return _db!;
    return _dbFuture ??= _initDb().then((database) {
      _db = database;
      return database;
    });
  }

  Future<Database> _initDb() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final path = join(docsDir.path, 'app_data.db');
    return await openDatabase(
      path,
      version: 13,
      onCreate: (Database db, int version) async {
        await _createVocabularyTables(db);
        await _createDailyReviewTables(db);
        await _createDailyStudyTables(db);
        await _createMatchingGameResultsTable(db);
        await _createDailyMemoryGameTable(db);
        await _createAccountScopedTables(db);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) await _createVocabularyTables(db);
        if (oldVersion < 3) {
          // Upgrade in place: preserve the vocabulary and any existing progress.
          await _createVocabularyTables(db);
        }
        if (oldVersion < 4) await _createLearningProgressTable(db);
        if (oldVersion < 5) {
          final columns =
              await db.rawQuery('PRAGMA table_info(local_word_progress)');
          if (!columns.any((column) => column['name'] == 'review_streak')) {
            await db.execute(
              'ALTER TABLE local_word_progress ADD COLUMN review_streak INTEGER NOT NULL DEFAULT 0',
            );
          }
        }
        if (oldVersion < 6) await _createDailyReviewTables(db);
        if (oldVersion < 7) await _createDailyStudyTables(db);
        if (oldVersion < 8) await _createMatchingGameResultsTable(db);
        if (oldVersion < 9) await _createDailyMemoryGameTable(db);
        if (oldVersion < 10) await _createAccountScopedTables(db);
        if (oldVersion < 11) await _addStudySessionModeColumns(db);
        if (oldVersion < 12) await _addSortOrderColumn(db);
        if (oldVersion < 13) await _addStudyOutcomeColumns(db);
      },
    );
  }

  Future<void> _createVocabularyTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS categories(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS words(
        id TEXT PRIMARY KEY,
        word TEXT NOT NULL COLLATE NOCASE UNIQUE,
        meaning_tr TEXT NOT NULL,
        example_en TEXT NOT NULL,
        example_tr TEXT NOT NULL,
        pronunciation TEXT,
        part_of_speech TEXT NOT NULL,
        category_id TEXT NOT NULL REFERENCES categories(id),
        level TEXT NOT NULL CHECK(level IN ('A1', 'A2', 'B1', 'B2', 'C1', 'C2')),
        is_favorite INTEGER NOT NULL DEFAULT 0 CHECK(is_favorite IN (0, 1)),
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS words_category_idx ON words(category_id)');
    await db
        .execute('CREATE INDEX IF NOT EXISTS words_level_idx ON words(level)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS words_favorite_idx ON words(is_favorite)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS words_sort_order_idx ON words(sort_order)');
    await _createLearningProgressTable(db);
  }

  Future<void> _createLearningProgressTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_word_progress(
        word_id TEXT PRIMARY KEY,
        status TEXT NOT NULL DEFAULT 'new',
        correct_count INTEGER NOT NULL DEFAULT 0,
        incorrect_count INTEGER NOT NULL DEFAULT 0,
        last_reviewed_at TEXT,
        next_review_at TEXT NOT NULL,
        interval_days INTEGER NOT NULL DEFAULT 0,
        ease_factor REAL NOT NULL DEFAULT 2.5,
        review_streak INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS local_progress_due_idx ON local_word_progress(next_review_at)');
  }

  Future<void> _createDailyReviewTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_word_exposures(
        exposure_date TEXT NOT NULL,
        word_id TEXT NOT NULL REFERENCES words(id) ON DELETE CASCADE,
        first_seen_at TEXT NOT NULL,
        PRIMARY KEY(exposure_date, word_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_quiz_sessions(
        quiz_date TEXT PRIMARY KEY,
        word_ids_json TEXT NOT NULL,
        answers_json TEXT NOT NULL DEFAULT '{}',
        current_index INTEGER NOT NULL DEFAULT 0,
        answer_revealed INTEGER NOT NULL DEFAULT 0,
        mode TEXT NOT NULL DEFAULT 'newWords',
        status TEXT NOT NULL DEFAULT 'in_progress',
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createDailyStudyTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_study_events(
        study_date TEXT NOT NULL,
        word_id TEXT NOT NULL REFERENCES words(id) ON DELETE CASCADE,
        is_new INTEGER NOT NULL DEFAULT 0 CHECK(is_new IN (0, 1)),
        remembered INTEGER CHECK(remembered IN (0, 1)),
        studied_at TEXT NOT NULL,
        PRIMARY KEY(study_date, word_id)
      )
    ''');
  }

  Future<void> _addStudySessionModeColumns(DatabaseExecutor db) async {
    for (final table in [
      'daily_quiz_sessions',
      'account_daily_quiz_sessions'
    ]) {
      final columns = await db.rawQuery('PRAGMA table_info($table)');
      if (!columns.any((column) => column['name'] == 'mode')) {
        await db.execute(
          "ALTER TABLE $table ADD COLUMN mode TEXT NOT NULL DEFAULT 'newWords'",
        );
      }
    }
  }

  Future<void> _addStudyOutcomeColumns(DatabaseExecutor db) async {
    for (final table in [
      'daily_study_events',
      'account_daily_study_events',
    ]) {
      final columns = await db.rawQuery('PRAGMA table_info($table)');
      if (columns.any((column) => column['name'] == 'remembered')) continue;
      await db.execute(
        'ALTER TABLE $table ADD COLUMN remembered INTEGER CHECK(remembered IN (0, 1))',
      );
    }
  }

  Future<void> _addSortOrderColumn(DatabaseExecutor db) async {
    final columns = await db.rawQuery('PRAGMA table_info(words)');
    if (!columns.any((column) => column['name'] == 'sort_order')) {
      await db.execute(
        'ALTER TABLE words ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS words_sort_order_idx ON words(sort_order)',
      );
    }
  }

  Future<void> _createMatchingGameResultsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS matching_game_results(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        completed_at TEXT NOT NULL,
        correct_pairs INTEGER NOT NULL,
        wrong_attempts INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createDailyMemoryGameTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_memory_game_completions(
        game_date TEXT PRIMARY KEY,
        completed_at TEXT NOT NULL,
        correct_pairs INTEGER NOT NULL,
        wrong_attempts INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createAccountScopedTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_word_progress(
        user_id TEXT NOT NULL,
        word_id TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'new',
        correct_count INTEGER NOT NULL DEFAULT 0,
        incorrect_count INTEGER NOT NULL DEFAULT 0,
        last_reviewed_at TEXT,
        next_review_at TEXT NOT NULL,
        interval_days INTEGER NOT NULL DEFAULT 0,
        ease_factor REAL NOT NULL DEFAULT 2.5,
        review_streak INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY(user_id, word_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_daily_word_exposures(
        user_id TEXT NOT NULL,
        exposure_date TEXT NOT NULL,
        word_id TEXT NOT NULL,
        first_seen_at TEXT NOT NULL,
        PRIMARY KEY(user_id, exposure_date, word_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_daily_study_events(
        user_id TEXT NOT NULL,
        study_date TEXT NOT NULL,
        word_id TEXT NOT NULL,
        is_new INTEGER NOT NULL DEFAULT 0 CHECK(is_new IN (0, 1)),
        remembered INTEGER CHECK(remembered IN (0, 1)),
        studied_at TEXT NOT NULL,
        PRIMARY KEY(user_id, study_date, word_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_daily_quiz_sessions(
        user_id TEXT NOT NULL,
        quiz_date TEXT NOT NULL,
        word_ids_json TEXT NOT NULL,
        answers_json TEXT NOT NULL DEFAULT '{}',
        current_index INTEGER NOT NULL DEFAULT 0,
        answer_revealed INTEGER NOT NULL DEFAULT 0,
        mode TEXT NOT NULL DEFAULT 'newWords',
        status TEXT NOT NULL DEFAULT 'in_progress',
        updated_at TEXT NOT NULL,
        PRIMARY KEY(user_id, quiz_date)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_matching_game_results(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        completed_at TEXT NOT NULL,
        correct_pairs INTEGER NOT NULL,
        wrong_attempts INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_daily_memory_game_completions(
        user_id TEXT NOT NULL,
        game_date TEXT NOT NULL,
        completed_at TEXT NOT NULL,
        correct_pairs INTEGER NOT NULL,
        wrong_attempts INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL,
        PRIMARY KEY(user_id, game_date)
      )
    ''');
  }

  /// Silinen hesabın bu cihazdaki tüm kayıtlarını temizler.
  Future<void> deleteAccountData(String userId) async {
    final database = await db;
    final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name LIKE 'account_%'");
    await database.transaction((txn) async {
      for (final row in tables) {
        await txn.delete(row['name'] as String,
            where: 'user_id = ?', whereArgs: [userId]);
      }
    });
  }
}
