class LearningUnitStep {
  const LearningUnitStep({
    required this.id,
    required this.levelCode,
    required this.sequenceNo,
    required this.dialogueId,
    required this.titleEn,
    required this.titleTr,
    required this.wordIds,
    required this.learnedWordIds,
    required this.wordsUnlocked,
    required this.wordsComplete,
    required this.dialogueUnlocked,
    required this.dialogueCompleted,
    required this.hasDialogue,
    this.category = '',
    this.description = '',
    this.waitsForTomorrow = false,
  });

  final String id;
  final String levelCode;
  final int sequenceNo;
  final String dialogueId;
  final String titleEn;
  final String titleTr;
  final List<String> wordIds;
  final Set<String> learnedWordIds;
  final bool wordsUnlocked;
  final bool wordsComplete;
  final bool dialogueUnlocked;
  final bool dialogueCompleted;
  final bool hasDialogue;
  final String category;
  final String description;

  /// The stop before this one was finished today. Only one new stop opens
  /// per day, so this one opens at local midnight.
  final bool waitsForTomorrow;

  /// Turkish title first, English as a fallback.
  String get displayTitle => titleTr.isNotEmpty
      ? titleTr
      : titleEn.isNotEmpty
          ? titleEn
          : 'Diyalog $sequenceNo';

  List<String> get unlearnedWordIds =>
      wordIds.where((id) => !learnedWordIds.contains(id)).toList();

  bool get canStudyWords =>
      wordsUnlocked && hasDialogue && unlearnedWordIds.isNotEmpty;

  bool get isReady => wordIds.isNotEmpty && hasDialogue;
}

class LearningPathSnapshot {
  const LearningPathSnapshot({
    required this.startLevel,
    required this.steps,
    this.requiresSignIn = false,
  });

  final String startLevel;
  final List<LearningUnitStep> steps;
  final bool requiresSignIn;

  bool get isEmpty => steps.isEmpty;

  List<String> get studyableWordIds => [
        for (final step in steps)
          if (step.wordsUnlocked) ...step.wordIds,
      ];

  /// The first stop that is not finished yet: what the learner should do now.
  LearningUnitStep? get currentStep {
    for (final item in steps) {
      if (!item.dialogueCompleted && item.isReady) return item;
    }
    return null;
  }

  /// Today's stop is done and the next one opens tomorrow.
  bool get finishedForToday => currentStep?.waitsForTomorrow ?? false;

  int get completedCount => steps.where((s) => s.dialogueCompleted).length;

  LearningUnitStep? step(String id) {
    for (final item in steps) {
      if (item.id == id) return item;
    }
    return null;
  }
}
