import 'package:flutter_test/flutter_test.dart';
import 'package:wordup_daily/core/utils/username.dart';

void main() {
  test('normalizes Turkish letters, case and spaces', () {
    expect(Username.normalize('  Şule Çağ  '), 'sule_cag');
    expect(Username.normalize('İclalEbrar'), 'iclalebrar');
    expect(Username.normalize('IŞIK'), 'isik');
    expect(Username.normalize('Ensar.Ö'), 'ensar.o');
  });

  test('accepts valid usernames', () {
    for (final value in ['ens', 'ensar_25', 'a.b.c', 'Ensar', 'x' * 20]) {
      expect(Username.validate(value), isNull, reason: value);
    }
  });

  test('rejects invalid usernames with a message', () {
    expect(Username.validate(''), isNotNull);
    expect(Username.validate('ab'), contains('en az'));
    expect(Username.validate('x' * 21), contains('en fazla'));
    expect(Username.validate('ensar!'), contains('Sadece'));
    expect(Username.validate('_ensar'), contains('başlayıp'));
    expect(Username.validate('ensar.'), contains('başlayıp'));
  });
}
