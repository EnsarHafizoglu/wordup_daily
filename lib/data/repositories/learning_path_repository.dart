import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/learning_unit.dart';
import 'vocabulary_repository.dart';

class LearningPathRepository {
  LearningPathRepository(this._client, this._vocabularyRepository);

  final SupabaseClient _client;
  final VocabularyRepository _vocabularyRepository;

  static const _learnedStatuses = {'learning', 'review', 'mastered'};

  Future<LearningPathSnapshot> getPath({required String levelCap}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return LearningPathSnapshot(
        levelCap: levelCap,
        steps: const [],
        requiresSignIn: true,
      );
    }

    final levelRows = (await _client
            .from('dialogue_levels')
            .select('code,sort_order')
            .eq('is_active', true)
            .order('sort_order') as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    final levelOrder = <String, int>{
      for (final row in levelRows)
        row['code'].toString(): (row['sort_order'] as num).toInt(),
    };
    final capOrder = levelOrder[levelCap];
    if (capOrder == null) {
      return LearningPathSnapshot(levelCap: levelCap, steps: const []);
    }
    final includedLevels = levelOrder.entries
        .where((entry) => entry.value <= capOrder)
        .map((entry) => entry.key)
        .toList();
    if (includedLevels.isEmpty) {
      return LearningPathSnapshot(levelCap: levelCap, steps: const []);
    }

    final unitRows = (await _client
            .from('learning_units')
            .select('id,level_code,sequence_no,dialogue_id')
            .inFilter('level_code', includedLevels) as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList()
      ..sort((a, b) {
        final levelComparison = (levelOrder[a['level_code']] ?? 0).compareTo(
          levelOrder[b['level_code']] ?? 0,
        );
        if (levelComparison != 0) return levelComparison;
        return (a['sequence_no'] as num).compareTo(b['sequence_no'] as num);
      });
    if (unitRows.isEmpty) {
      return LearningPathSnapshot(levelCap: levelCap, steps: const []);
    }

    final unitIds = unitRows.map((row) => row['id'].toString()).toList();
    final dialogueIds = unitRows
        .map((row) => row['dialogue_id'])
        .where((id) => id != null)
        .toList();
    final wordRows = (await _client
            .from('learning_unit_words')
            .select('unit_id,word_id,sequence_no')
            .inFilter('unit_id', unitIds) as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    wordRows.sort(
        (a, b) => (a['sequence_no'] as num).compareTo(b['sequence_no'] as num));
    final wordIds = wordRows.map((row) => row['word_id'].toString()).toSet();

    final learnedIds = <String>{};
    if (wordIds.isNotEmpty) {
      final remoteProgress = (await _client
              .from('user_word_progress')
              .select('word_id,status')
              .eq('user_id', userId)
              .inFilter('word_id', wordIds.toList()) as List)
          .map((row) => Map<String, dynamic>.from(row as Map));
      learnedIds.addAll(
        remoteProgress
            .where((row) => _learnedStatuses.contains(row['status']))
            .map((row) => row['word_id'].toString()),
      );
      final localProgress = await _vocabularyRepository.getLocalProgress();
      for (final wordId in wordIds) {
        if (_learnedStatuses.contains(localProgress[wordId]?['status'])) {
          learnedIds.add(wordId);
        }
      }
    }

    final dialogueProgress = dialogueIds.isEmpty
        ? <Map<String, dynamic>>[]
        : (await _client
                .from('user_dialogue_progress')
                .select('dialogue_id,is_completed')
                .eq('user_id', userId)
                .inFilter('dialogue_id', dialogueIds) as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
    final completedDialogueIds = dialogueProgress
        .where((row) => row['is_completed'] == true)
        .map((row) => row['dialogue_id'].toString())
        .toSet();

    final wordIdsByUnit = <String, List<String>>{};
    for (final row in wordRows) {
      wordIdsByUnit
          .putIfAbsent(row['unit_id'].toString(), () => <String>[])
          .add(row['word_id'].toString());
    }

    final steps = <LearningUnitStep>[];
    var previousDialogueCompleted = true;
    for (final row in unitRows) {
      final unitId = row['id'].toString();
      final dialogueId = row['dialogue_id']?.toString() ?? '';
      final ids = wordIdsByUnit[unitId] ?? const <String>[];
      final learnedForUnit = ids.where(learnedIds.contains).toSet();
      // The learning-unit FK is enough to identify an associated dialogue.
      // Locked dialogue rows are hidden by RLS, so do not query their content
      // just to decide whether the unit's words are available.
      final hasDialogue = dialogueId.isNotEmpty;
      final wordsComplete =
          ids.isNotEmpty && learnedForUnit.length == ids.length;
      final wordsUnlocked = previousDialogueCompleted && hasDialogue;
      final dialogueCompleted = completedDialogueIds.contains(dialogueId);
      final dialogueUnlocked = wordsUnlocked && wordsComplete;

      steps.add(LearningUnitStep(
        id: unitId,
        levelCode: row['level_code'].toString(),
        sequenceNo: (row['sequence_no'] as num).toInt(),
        dialogueId: dialogueId,
        titleEn: '',
        titleTr: '',
        wordIds: List.unmodifiable(ids),
        learnedWordIds: Set.unmodifiable(learnedForUnit),
        wordsUnlocked: wordsUnlocked,
        wordsComplete: wordsComplete,
        dialogueUnlocked: dialogueUnlocked,
        dialogueCompleted: dialogueCompleted,
        hasDialogue: hasDialogue,
      ));
      previousDialogueCompleted =
          dialogueCompleted && wordsComplete && hasDialogue;
    }

    return LearningPathSnapshot(
      levelCap: levelCap,
      steps: List.unmodifiable(steps),
    );
  }

  Future<List<String>> getStudyableWordIds({required String levelCap}) async {
    final path = await getPath(levelCap: levelCap);
    return path.studyableWordIds.toSet().toList();
  }

  Future<List<String>> getUnlearnedWordIds({
    required String unitId,
    required String levelCap,
  }) async {
    final path = await getPath(levelCap: levelCap);
    final step = path.step(unitId);
    if (step == null || !step.wordsUnlocked || !step.hasDialogue) {
      return const [];
    }
    return step.unlearnedWordIds;
  }

  Future<Set<String>> getLockedDialogueIds({
    required String levelCap,
  }) async {
    final units =
        (await _client.from('learning_units').select('dialogue_id') as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .where((row) => row['dialogue_id'] != null)
            .map((row) => row['dialogue_id'].toString())
            .toSet();
    if (units.isEmpty) return const {};
    final path = await getPath(levelCap: levelCap);
    final unlocked = path.steps
        .where((step) => step.dialogueUnlocked)
        .map((step) => step.dialogueId)
        .toSet();
    return units.difference(unlocked);
  }

  Future<bool?> dialogueAccess({
    required String dialogueId,
    required String levelCap,
  }) async {
    final unit = await _client
        .from('learning_units')
        .select('id')
        .eq('dialogue_id', dialogueId)
        .maybeSingle();
    if (unit == null) return null;
    final path = await getPath(levelCap: levelCap);
    final step = path.step(unit['id'].toString());
    return step?.dialogueUnlocked ?? false;
  }
}
