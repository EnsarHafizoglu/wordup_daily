import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/core/utils/daily_study_metrics.dart';

void main() {
  test('exposure is not counted as a studied or goal-completing word', () {
    const metrics = DailyStudyMetrics(wordIds: {}, newWordIds: {});
    final seen = metrics.seenWordIds(const {'word-a', 'word-b'});

    expect(seen, {'word-a', 'word-b'});
    expect(metrics.studiedWordCount, 0);
    expect(metrics.newWordCount, 0);
  });

  test('counts distinct answered words, not duplicate answers or exposure', () {
    final metrics = DailyStudyMetrics.fromEvents(
      [
        _event('2026-10-19', 'new-word', 1),
        _event('2026-10-19', 'new-word', 1),
        _event('2026-10-19', 'review-word', 0),
        _event('2026-10-18', 'yesterday-word', 1),
      ],
      dateKey: '2026-10-19',
    );

    expect(metrics.studiedWordCount, 2);
    expect(metrics.newWordCount, 1);
    expect(metrics.wordIds, {'new-word', 'review-word'});
  });

  test('date rollover resets the day metrics while retaining historical rows',
      () {
    final metrics = DailyStudyMetrics.fromEvents(
      [
        _event('2026-10-19', 'yesterday-word', 1),
        _event('2026-10-20', 'today-word', 1),
      ],
      dateKey: '2026-10-20',
    );

    expect(metrics.studiedWordCount, 1);
    expect(metrics.newWordCount, 1);
    expect(metrics.wordIds, {'today-word'});
  });
}

Map<String, Object?> _event(String day, String id, int isNew) => {
      'study_date': day,
      'word_id': id,
      'is_new': isNew,
    };
