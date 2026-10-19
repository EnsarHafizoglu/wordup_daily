import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/core/utils/display_name.dart';

void main() {
  test('trims and normalizes whitespace while preserving Turkish names', () {
    expect(DisplayName.normalize('  İpek   Çelik  '), 'İpek Çelik');
  });

  test('rejects an empty or whitespace-only name', () {
    expect(() => DisplayName.normalize('   '), throwsFormatException);
  });

  test('rejects names longer than the profile field limit', () {
    expect(() => DisplayName.normalize('a' * 61), throwsFormatException);
  });

  test('rejects control characters', () {
    expect(() => DisplayName.normalize('Ada\u0000 Lovelace'),
        throwsFormatException);
  });
}
