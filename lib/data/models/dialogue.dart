class DialogueLine {
  final String speaker;
  final String textEn;
  final String textTr;
  final String? usageNote;

  const DialogueLine({
    required this.speaker,
    required this.textEn,
    required this.textTr,
    this.usageNote,
  });

  factory DialogueLine.fromMap(Map<String, dynamic> map) {
    return DialogueLine(
      speaker: map['speaker'] as String? ?? 'A',
      textEn: map['text_en'] as String? ?? '',
      textTr: map['text_tr'] as String? ?? '',
      usageNote: map['usage_note'] as String?,
    );
  }
}

class Dialogue {
  final String id;
  final String? scenarioId;
  final String titleEn;
  final String titleTr;
  final String scenario;
  final String level;
  final String? category;
  final int sequenceNo;
  final List<DialogueLine> lines;
  final List<String> linkedWordIds;
  final bool isFavorite;
  final bool isCompleted;

  const Dialogue({
    required this.id,
    this.scenarioId,
    required this.titleEn,
    required this.titleTr,
    required this.scenario,
    required this.level,
    this.category,
    this.sequenceNo = 0,
    required this.lines,
    this.linkedWordIds = const [],
    this.isFavorite = false,
    this.isCompleted = false,
  });

  factory Dialogue.fromMap(Map<String, dynamic> map) {
    return Dialogue(
      id: map['id'].toString(),
      scenarioId: map['scenario_id']?.toString(),
      titleEn: map['title_en'] as String? ?? '',
      titleTr: map['title_tr'] as String? ?? '',
      scenario: map['scenario'] as String? ?? '',
      level: map['level'] as String? ?? 'A1',
      category: map['category'] as String?,
      sequenceNo: (map['sequence_no'] as num?)?.toInt() ?? 0,
      lines: ((map['lines'] as List?) ?? const [])
          .map((item) => DialogueLine.fromMap(item as Map<String, dynamic>))
          .toList(),
      linkedWordIds: ((map['linked_word_ids'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
    );
  }

  Dialogue copyWith({
    bool? isFavorite,
    bool? isCompleted,
  }) {
    return Dialogue(
      id: id,
      scenarioId: scenarioId,
      titleEn: titleEn,
      titleTr: titleTr,
      scenario: scenario,
      level: level,
      category: category,
      sequenceNo: sequenceNo,
      lines: lines,
      linkedWordIds: linkedWordIds,
      isFavorite: isFavorite ?? this.isFavorite,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}
