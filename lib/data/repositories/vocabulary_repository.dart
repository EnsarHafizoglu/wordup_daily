import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../database/database_helper.dart';
import '../models/vocabulary_word.dart';

class VocabularyRepository {
  final DatabaseHelper _databaseHelper;

  VocabularyRepository(this._databaseHelper);

  Future<void> initialize() async {
    final database = await _databaseHelper.db;
    final seed = jsonDecode(
      await rootBundle.loadString('assets/initial_words.json'),
    ) as Map<String, dynamic>;
    final categories = seed['categories'] as List<dynamic>;
    final words = seed['words'] as List<dynamic>;
    final now = DateTime.now().toUtc().toIso8601String();

    await database.transaction((txn) async {
      for (final item in categories) {
        final category = item as Map<String, dynamic>;
        await txn.insert(
          'categories',
          {'id': category['id'], 'name': category['name'], 'created_at': now},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      for (final item in words) {
        final word = item as Map<String, dynamic>;
        await txn.insert(
          'words',
          {
            ...word,
            'is_favorite': 0,
            'created_at': now,
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  Future<List<WordCategory>> getCategories() async {
    final database = await _databaseHelper.db;
    final rows =
        await database.query('categories', orderBy: 'name COLLATE NOCASE');
    return rows.map(WordCategory.fromMap).toList();
  }

  Future<List<VocabularyWord>> getWords({
    String search = '',
    String? categoryId,
    String? level,
    bool favoritesOnly = false,
    bool descending = false,
  }) async {
    final database = await _databaseHelper.db;
    final where = <String>[];
    final whereArgs = <Object>[];
    if (categoryId != null) {
      where.add('w.category_id = ?');
      whereArgs.add(categoryId);
    }
    if (level != null) {
      where.add('w.level = ?');
      whereArgs.add(level);
    }
    if (favoritesOnly) where.add('w.is_favorite = 1');

    final rows = await database.rawQuery('''
      SELECT w.*, c.name AS category_name
      FROM words w
      JOIN categories c ON c.id = w.category_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY w.word COLLATE NOCASE ${descending ? 'DESC' : 'ASC'}
    ''', whereArgs);
    final normalizedSearch = normalizeSearchText(search.trim());
    return rows
        .map(VocabularyWord.fromMap)
        .where((word) =>
            normalizedSearch.isEmpty ||
            normalizeSearchText('${word.word} ${word.meaningTr}')
                .contains(normalizedSearch))
        .toList();
  }

  Future<VocabularyWord?> getWord(String id) async {
    final database = await _databaseHelper.db;
    final rows = await database.rawQuery('''
      SELECT w.*, c.name AS category_name
      FROM words w
      JOIN categories c ON c.id = w.category_id
      WHERE w.id = ?
      LIMIT 1
    ''', [id]);
    return rows.isEmpty ? null : VocabularyWord.fromMap(rows.first);
  }

  Future<void> setFavorite(String id, bool isFavorite) async {
    final database = await _databaseHelper.db;
    await database.update(
      'words',
      {
        'is_favorite': isFavorite ? 1 : 0,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateCategory(String wordId, String categoryId) async {
    final database = await _databaseHelper.db;
    await database.update(
      'words',
      {
        'category_id': categoryId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [wordId],
    );
  }

  static String normalizeSearchText(String value) =>
      value.toLowerCase().replaceAll('\u0307', '').replaceAll('ı', 'i');
}
