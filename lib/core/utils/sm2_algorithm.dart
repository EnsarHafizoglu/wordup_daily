// lib/core/utils/sm2_algorithm.dart

/// SM-2 Aralıklı Tekrar Algoritması
/// Kaynak: https://www.supermemo.com/en/blog/application-of-a-computer-to-improve-the-results-obtained-in-working-with-the-supermemo-method
class SM2Result {
  final int intervalDays;
  final double easeFactor;
  final String status; // 'new' | 'learning' | 'review' | 'mastered'
  final int reviewStreak;
  final DateTime nextReviewAt;

  const SM2Result({
    required this.intervalDays,
    required this.easeFactor,
    required this.status,
    required this.reviewStreak,
    required this.nextReviewAt,
  });
}

class SM2Algorithm {
  static const double minEaseFactor = 1.3;
  static const List<int> reviewIntervalsDays = [1, 3, 7, 14, 30];

  /// [quality]: 0-5 arası SM-2 puanı. Arayüz yanıtları 1 (bilemedim)
  /// ve 4 (bildim) olarak eşlenir.
  static SM2Result calculate({
    required int quality,
    required int currentInterval,
    required double currentEaseFactor,
    required int correctCount,
    required int incorrectCount,
    String currentStatus = 'new',
    int currentReviewStreak = 0,
    DateTime? reviewedAt,
  }) {
    if (quality < 0 || quality > 5) {
      throw ArgumentError.value(quality, 'quality', '0-5 arasında olmalı');
    }

    // Ease factor hesapla
    double newEaseFactor = currentEaseFactor +
        (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
    newEaseFactor =
        newEaseFactor < minEaseFactor ? minEaseFactor : newEaseFactor;

    final newCorrect = quality >= 3 ? correctCount + 1 : correctCount;
    final newReviewStreak = quality >= 3 ? currentReviewStreak + 1 : 0;
    final intervalIndex = quality < 3
        ? 0
        : (currentReviewStreak + 1).clamp(1, reviewIntervalsDays.length - 1);
    final newInterval = quality < 3 ? 0 : reviewIntervalsDays[intervalIndex];
    String status;

    if (newReviewStreak >= reviewIntervalsDays.length) {
      status = 'mastered';
    } else if (quality < 3) {
      status = 'review';
    } else if (newCorrect > 0) {
      status = 'learning';
    } else {
      status = 'new';
    }

    final nextReviewAt = quality < 3
        ? (reviewedAt ?? DateTime.now()).toUtc()
        : (reviewedAt ?? DateTime.now())
            .toUtc()
            .add(Duration(days: newInterval));

    return SM2Result(
      intervalDays: newInterval,
      easeFactor: newEaseFactor,
      status: status,
      reviewStreak: newReviewStreak,
      nextReviewAt: nextReviewAt,
    );
  }

  /// Kullanıcı yanıtını kalite puanına çevir
  static int qualityFromAnswer(WordAnswer answer) {
    switch (answer) {
      case WordAnswer.forgot:
        return 1;
      case WordAnswer.remembered:
        return 4;
    }
  }
}

enum WordAnswer {
  forgot,
  remembered,
}
