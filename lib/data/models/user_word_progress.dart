// lib/data/models/user_word_progress.dart

class UserWordProgress {
  final String id;
  final String userId;
  final String wordId;
  final String status; // 'new' | 'learning' | 'review' | 'mastered'
  final int correctCount;
  final int incorrectCount;
  final DateTime? lastReviewedAt;
  final DateTime nextReviewAt;
  final int intervalDays;
  final int reviewStreak;
  final double easeFactor;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserWordProgress({
    required this.id,
    required this.userId,
    required this.wordId,
    required this.status,
    required this.correctCount,
    required this.incorrectCount,
    this.lastReviewedAt,
    required this.nextReviewAt,
    required this.intervalDays,
    this.reviewStreak = 0,
    required this.easeFactor,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserWordProgress.fromJson(Map<String, dynamic> json) {
    return UserWordProgress(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      wordId: json['word_id'] as String,
      status: json['status'] as String,
      correctCount: json['correct_count'] as int,
      incorrectCount: json['incorrect_count'] as int,
      lastReviewedAt: json['last_reviewed_at'] != null
          ? DateTime.parse(json['last_reviewed_at'] as String)
          : null,
      nextReviewAt: DateTime.parse(json['next_review_at'] as String),
      intervalDays: json['interval_days'] as int,
      reviewStreak:
          json['review_streak'] as int? ?? (json['correct_count'] as int? ?? 0),
      easeFactor: (json['ease_factor'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'word_id': wordId,
        'status': status,
        'correct_count': correctCount,
        'incorrect_count': incorrectCount,
        if (lastReviewedAt != null)
          'last_reviewed_at': lastReviewedAt!.toIso8601String(),
        'next_review_at': nextReviewAt.toIso8601String(),
        'interval_days': intervalDays,
        'review_streak': reviewStreak,
        'ease_factor': easeFactor,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  bool get isDueForReview => nextReviewAt.isBefore(DateTime.now().toUtc());

  UserWordProgress copyWith({
    String? status,
    int? correctCount,
    int? incorrectCount,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
    int? intervalDays,
    int? reviewStreak,
    double? easeFactor,
  }) {
    return UserWordProgress(
      id: id,
      userId: userId,
      wordId: wordId,
      status: status ?? this.status,
      correctCount: correctCount ?? this.correctCount,
      incorrectCount: incorrectCount ?? this.incorrectCount,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      intervalDays: intervalDays ?? this.intervalDays,
      reviewStreak: reviewStreak ?? this.reviewStreak,
      easeFactor: easeFactor ?? this.easeFactor,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
