import 'dart:math';

import '../../data/models/vocabulary_word.dart';

/// Ranks widget candidates independently of presentation/platform code.
///
/// Progress maps use the local/Supabase column names so the selector can be
/// tested with fixtures and reused for offline and signed-in users.
class WidgetWordSelector {
  const WidgetWordSelector._();

  static bool shouldKeepCurrent({
    required String? currentId,
    required Set<String> catalogIds,
    required DateTime? nextChangeAt,
    required DateTime now,
  }) {
    return currentId != null &&
        catalogIds.contains(currentId) &&
        (nextChangeAt == null || nextChangeAt.isAfter(now.toUtc()));
  }

  static List<VocabularyWord> rank({
    required List<VocabularyWord> words,
    required Map<String, Map<String, dynamic>> progress,
    required String level,
    required String mode,
    required int studiedToday,
    required int dailyGoal,
    required List<String> recentlyShownIds,
    required DateTime now,
    bool allowNew = true,
    Set<String> previouslyExposedIds = const {},
  }) {
    final levelWords = words.where((word) => word.level == level).toList();
    final pool = levelWords.isEmpty ? words : levelWords;
    final recent = recentlyShownIds.toSet();
    final goalAllowsNew = studiedToday < dailyGoal;
    final random = Random(now.microsecondsSinceEpoch);
    final randomTieBreakers = {
      for (final word in pool) word.id: random.nextInt(1 << 32),
    };

    int bucket(VocabularyWord word) {
      final row = progress[word.id];
      final status = row?['status'] as String? ?? 'new';
      final seenBefore = previouslyExposedIds.contains(word.id);
      final next =
          DateTime.tryParse(row?['next_review_at'] as String? ?? '')?.toUtc();
      final due =
          status != 'new' && (next == null || !next.isAfter(now.toUtc()));
      if (mode == 'review') {
        if (due && status == 'review') return 0;
        if (due && status == 'learning') return 1;
        if (status == 'review') return 2;
        if (status == 'learning') return 3;
        if (status == 'mastered') return 4;
        if (status == 'new' && seenBefore) return 3;
        return 8;
      }
      if (due && status == 'review') return 0;
      if (due && status == 'learning') return 1;
      if (status == 'learning' || (status == 'new' && seenBefore)) return 2;
      if (due && status == 'mastered') return 3;
      if (status == 'new' && !seenBefore && allowNew && goalAllowsNew) {
        return 4;
      }
      if (status == 'mastered') return 5;
      if (due) return 6;
      return 8;
    }

    int byDueDate(VocabularyWord a, VocabularyWord b) {
      final aDue = DateTime.tryParse(
        progress[a.id]?['next_review_at'] as String? ?? '',
      );
      final bDue = DateTime.tryParse(
        progress[b.id]?['next_review_at'] as String? ?? '',
      );
      if (aDue != null && bDue != null) {
        final dueOrder = aDue.compareTo(bDue);
        if (dueOrder != 0) return dueOrder;
        return randomTieBreakers[a.id]!.compareTo(randomTieBreakers[b.id]!);
      }
      if (aDue != null) return -1;
      if (bDue != null) return 1;
      return randomTieBreakers[a.id]!.compareTo(randomTieBreakers[b.id]!);
    }

    final ranked = pool.where((word) => bucket(word) < 8).toList()
      ..sort((a, b) {
        final priority = bucket(a).compareTo(bucket(b));
        return priority == 0 ? byDueDate(a, b) : priority;
      });
    var remainingNew = allowNew && goalAllowsNew
        ? (dailyGoal - studiedToday).clamp(0, dailyGoal)
        : 0;
    final candidates = <VocabularyWord>[];
    for (final word in ranked) {
      if (bucket(word) == 4) {
        if (remainingNew == 0) continue;
        remainingNew--;
      }
      candidates.add(word);
    }
    final fresh =
        candidates.where((word) => !recent.contains(word.id)).toList();
    // If all eligible words were shown recently, repeat the oldest eligible
    // candidate instead of starving a due review indefinitely.
    return fresh.isNotEmpty ? fresh : candidates;
  }
}
