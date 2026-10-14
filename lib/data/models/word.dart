// lib/data/models/word.dart

class Word {
  final String id;
  final String word;
  final String meaningTr;
  final String level;
  final String exampleEn;
  final String exampleTr;
  final String? pronunciation;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Word({
    required this.id,
    required this.word,
    required this.meaningTr,
    required this.level,
    required this.exampleEn,
    required this.exampleTr,
    this.pronunciation,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Word.fromJson(Map<String, dynamic> json) {
    return Word(
      id: json['id'] as String,
      word: json['word'] as String,
      meaningTr: json['meaning_tr'] as String,
      level: json['level'] as String,
      exampleEn: json['example_en'] as String,
      exampleTr: json['example_tr'] as String,
      pronunciation: json['pronunciation'] as String?,
      isActive: json['is_active'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'word': word,
        'meaning_tr': meaningTr,
        'level': level,
        'example_en': exampleEn,
        'example_tr': exampleTr,
        if (pronunciation != null) 'pronunciation': pronunciation,
        'is_active': isActive,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  Word copyWith({
    String? word,
    String? meaningTr,
    String? level,
    String? exampleEn,
    String? exampleTr,
    String? pronunciation,
    bool? isActive,
  }) {
    return Word(
      id: id,
      word: word ?? this.word,
      meaningTr: meaningTr ?? this.meaningTr,
      level: level ?? this.level,
      exampleEn: exampleEn ?? this.exampleEn,
      exampleTr: exampleTr ?? this.exampleTr,
      pronunciation: pronunciation ?? this.pronunciation,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Word && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Word(id: $id, word: $word, level: $level)';
}
