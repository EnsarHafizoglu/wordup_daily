// lib/core/utils/sm2_algorithm.dart

/// SM-2 Aralıklı Tekrar Algoritması
/// Kaynak: https://www.supermemo.com/en/blog/application-of-a-computer-to-improve-the-results-obtained-in-working-with-the-supermemo-method
class SM2Result {
  final int intervalDays;
  final double easeFactor;
  final String status; // 'new' | 'learning' | 'mastered'
  final DateTime nextReviewAt;

  const SM2Result({
    required this.intervalDays,
    required this.easeFactor,
    required this.status,
    required this.nextReviewAt,
  });
}

class SM2Algorithm {
  static const double minEaseFactor = 1.3;

  /// [quality]: 0-5 arası puan (0=tamamen unutuldu, 5=mükemmel)
  ///   0, 1 → Yanlış (forgot)
  ///   3 → Güçlükle hatırladı (hard)
  ///   4 → İyi hatırladı (good)
  ///   5 → Kolaylıkla hatırladı (easy)
  static SM2Result calculate({
    required int quality,
    required int currentInterval,
    required double currentEaseFactor,
    required int correctCount,
    required int incorrectCount,
  }) {
    // Ease factor hesapla
    double newEaseFactor = currentEaseFactor +
        (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
    newEaseFactor = newEaseFactor < minEaseFactor ? minEaseFactor : newEaseFactor;

    int newInterval;

    if (quality < 3) {
      // Yanlış → Sıfırla
      newInterval = 1;
    } else if (currentInterval == 0) {
      newInterval = 1;
    } else if (currentInterval == 1) {
      newInterval = 6;
    } else {
      newInterval = (currentInterval * newEaseFactor).round();
    }

    // Status belirle
    final newCorrect = quality >= 3 ? correctCount + 1 : correctCount;
    String status;

    if (newCorrect >= 5 && newInterval >= 21) {
      status = 'mastered';
    } else if (newCorrect >= 1 || newInterval > 1) {
      status = 'learning';
    } else {
      status = 'new';
    }

    final nextReviewAt = DateTime.now().toUtc().add(Duration(days: newInterval));

    return SM2Result(
      intervalDays: newInterval,
      easeFactor: newEaseFactor,
      status: status,
      nextReviewAt: nextReviewAt,
    );
  }

  /// Kullanıcı yanıtını kalite puanına çevir
  static int qualityFromAnswer(WordAnswer answer) {
    switch (answer) {
      case WordAnswer.forgot:
        return 1;
      case WordAnswer.hard:
        return 3;
      case WordAnswer.good:
        return 4;
      case WordAnswer.easy:
        return 5;
    }
  }
}

enum WordAnswer {
  forgot, // Unuttum
  hard,   // Güçlükle hatırladım
  good,   // Hatırladım
  easy,   // Çok kolay
}
