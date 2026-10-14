class VocabularyWord {
  final String id;
  final String word;
  final String meaningTr;
  final String exampleEn;
  final String exampleTr;
  final String? pronunciation;
  final String partOfSpeech;
  final String categoryId;
  final String categoryName;
  final String level;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VocabularyWord({
    required this.id,
    required this.word,
    required this.meaningTr,
    required this.exampleEn,
    required this.exampleTr,
    required this.pronunciation,
    required this.partOfSpeech,
    required this.categoryId,
    required this.categoryName,
    required this.level,
    required this.isFavorite,
    required this.createdAt,
    required this.updatedAt,
  });

  factory VocabularyWord.fromMap(Map<String, dynamic> map) {
    return VocabularyWord(
      id: map['id'] as String,
      word: map['word'] as String,
      meaningTr: map['meaning_tr'] as String,
      exampleEn: map['example_en'] as String,
      exampleTr: map['example_tr'] as String,
      pronunciation: map['pronunciation'] as String?,
      partOfSpeech: map['part_of_speech'] as String,
      categoryId: map['category_id'] as String,
      categoryName: map['category_name'] as String,
      level: map['level'] as String,
      isFavorite: (map['is_favorite'] as int) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  VocabularyWord copyWith({
    String? categoryId,
    String? categoryName,
    bool? isFavorite,
  }) {
    return VocabularyWord(
      id: id,
      word: word,
      meaningTr: meaningTr,
      exampleEn: exampleEn,
      exampleTr: exampleTr,
      pronunciation: pronunciation,
      partOfSpeech: partOfSpeech,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      level: level,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class WordCategory {
  final String id;
  final String name;

  const WordCategory({required this.id, required this.name});

  factory WordCategory.fromMap(Map<String, dynamic> map) {
    return WordCategory(id: map['id'] as String, name: map['name'] as String);
  }
}
