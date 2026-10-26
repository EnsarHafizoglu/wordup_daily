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

class DialogueQuizQuestion {
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const DialogueQuizQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  factory DialogueQuizQuestion.fromMap(Map<String, dynamic> map) {
    return DialogueQuizQuestion(
      prompt: map['prompt'] as String? ?? '',
      options: ((map['options'] as List?) ?? const [])
          .map((item) => item.toString())
          .toList(),
      correctIndex: (map['correct_index'] as num?)?.toInt() ?? 0,
      explanation: map['explanation'] as String? ?? '',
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
  final List<DialogueQuizQuestion> quiz;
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
    this.quiz = const [],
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
      quiz: ((map['quiz'] as List?) ?? const [])
          .map((item) =>
              DialogueQuizQuestion.fromMap(item as Map<String, dynamic>))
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
      quiz: quiz,
      isFavorite: isFavorite ?? this.isFavorite,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class DialogueAdventureLocation {
  const DialogueAdventureLocation({
    required this.id,
    required this.titleTr,
    required this.titleEn,
    required this.descriptionTr,
    required this.iconKey,
    required this.sequenceNo,
    this.unlockAfterLocationId,
    this.scenarios = const [],
  });

  final String id;
  final String titleTr;
  final String titleEn;
  final String descriptionTr;
  final String iconKey;
  final int sequenceNo;
  final String? unlockAfterLocationId;
  final List<DialogueAdventureScenario> scenarios;
}

class DialogueAdventureScenario {
  const DialogueAdventureScenario({
    required this.id,
    required this.sequenceNo,
    required this.titleTr,
    required this.titleEn,
    required this.briefingTr,
    required this.objectiveTr,
    this.unlockAfterScenarioId,
    this.dialogue,
  });

  final String id;
  final int sequenceNo;
  final String titleTr;
  final String titleEn;
  final String briefingTr;
  final String objectiveTr;
  final String? unlockAfterScenarioId;
  final Dialogue? dialogue;
}

class DialogueLevel {
  const DialogueLevel({
    required this.code,
    required this.titleTr,
    required this.titleEn,
  });

  final String code;
  final String titleTr;
  final String titleEn;
}
