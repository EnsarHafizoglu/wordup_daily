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

  /// The stops shown on the map: the learner's current level only. The next
  /// level (for a B2 learner, C1) appears once every stop before it is done,
  /// so a B2 learner does not see C1 stops. [steps] still holds the whole
  /// path, which keeps higher-level dialogues locked.
  List<LearningUnitStep> get visibleSteps {
    final current = currentStep;
    if (current == null) return steps;
    final end = steps.lastIndexWhere((s) => s.levelCode == current.levelCode);
    return end < 0 ? steps : steps.sublist(0, end + 1);
  }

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

  /// The stop whose words the home-screen widgets show today, and the stop
  /// that opens tomorrow when today's is already finished.
  ({LearningUnitStep? today, LearningUnitStep? tomorrow}) get widgetStops {
    final current = currentStep;
    if (current == null) {
      // The whole path is finished: keep repeating the last stop.
      for (final item in steps.reversed) {
        if (item.dialogueCompleted && item.wordIds.isNotEmpty) {
          return (today: item, tomorrow: null);
        }
      }
      return (today: null, tomorrow: null);
    }
    if (current.waitsForTomorrow) {
      final index = steps.indexOf(current);
      final finishedToday = index > 0 ? steps[index - 1] : null;
      return (today: finishedToday ?? current, tomorrow: current);
    }
    return (today: current, tomorrow: null);
  }

  /// Finished stops among the ones on the map.
  int get completedCount =>
      visibleSteps.where((s) => s.dialogueCompleted).length;

  LearningUnitStep? step(String id) {
    for (final item in steps) {
      if (item.id == id) return item;
    }
    return null;
  }
}
