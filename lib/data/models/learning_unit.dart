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

  List<String> get unlearnedWordIds =>
      wordIds.where((id) => !learnedWordIds.contains(id)).toList();

  bool get canStudyWords =>
      wordsUnlocked && hasDialogue && unlearnedWordIds.isNotEmpty;

  bool get isReady => wordIds.isNotEmpty && hasDialogue;
}

class LearningPathSnapshot {
  const LearningPathSnapshot({
    required this.levelCap,
    required this.steps,
    this.requiresSignIn = false,
  });

  final String levelCap;
  final List<LearningUnitStep> steps;
  final bool requiresSignIn;

  bool get isEmpty => steps.isEmpty;

  List<String> get studyableWordIds => [
        for (final step in steps)
          if (step.wordsUnlocked) ...step.wordIds,
      ];

  LearningUnitStep? step(String id) {
    for (final item in steps) {
      if (item.id == id) return item;
    }
    return null;
  }
}
