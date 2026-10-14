import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final path = join(docsDir.path, 'app_data.db');
    return await openDatabase(
      path,
      version: 2,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE notes(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            content TEXT,
            created_at TEXT NOT NULL
          )
        ''');
        await _createVocabularyTables(db);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) await _createVocabularyTables(db);
      },
    );
  }

  Future<void> _createVocabularyTables(Database db) async {
    await db.execute('''
      CREATE TABLE categories(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE words(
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
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX words_category_idx ON words(category_id)');
    await db.execute('CREATE INDEX words_level_idx ON words(level)');
    await db.execute('CREATE INDEX words_favorite_idx ON words(is_favorite)');
  }

  // CRUD operations
  Future<int> insertNote(Map<String, dynamic> note) async {
    final dbClient = await db;
    return await dbClient.insert('notes', note);
  }

  Future<List<Map<String, dynamic>>> getAllNotes() async {
    final dbClient = await db;
    return await dbClient.query('notes', orderBy: 'created_at DESC');
  }

  Future<int> updateNote(int id, Map<String, dynamic> note) async {
    final dbClient = await db;
    return await dbClient
        .update('notes', note, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteNote(int id) async {
    final dbClient = await db;
    return await dbClient.delete('notes', where: 'id = ?', whereArgs: [id]);
  }
}
