import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/core/services/social_sign_in.dart';
import 'package:wordup_daily/features/auth/protect_account.dart';

void main() {
  test('progressSummary seri ve kelime sayısını anlatır', () {
    expect(progressSummary(streak: 3, words: 18),
        '3 günlük serin ve 18 kelimen var.');
    expect(progressSummary(streak: 0, words: 5), '5 kelimen var.');
    expect(progressSummary(streak: 0, words: 0), 'İlk durağını bitirdin.');
  });

  test('SocialProvider adları', () {
    expect(SocialProvider.google.label, 'Google');
    expect(SocialProvider.apple.label, 'Apple');
  });
}
