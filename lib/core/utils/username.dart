// lib/core/utils/username.dart

/// Kullanıcı adı kuralları. Sunucudaki `profiles_username_format` kısıtı ve
/// `claim_username` fonksiyonu ile aynı kuralları uygular.
class Username {
  Username._();

  static const minLength = 3;
  static const maxLength = 20;

  static final _pattern = RegExp(r'^[a-z0-9](?:[a-z0-9_.]{1,18}[a-z0-9])$');

  static const _turkishMap = {
    'ç': 'c',
    'Ç': 'c',
    'ğ': 'g',
    'Ğ': 'g',
    'ı': 'i',
    'I': 'i',
    'İ': 'i',
    'ö': 'o',
    'Ö': 'o',
    'ş': 's',
    'Ş': 's',
    'ü': 'u',
    'Ü': 'u',
  };

  /// Yazılan metni kullanıcı adı biçimine çevirir: Türkçe harfleri sadeleştirir,
  /// küçük harfe çevirir, boşlukları `_` yapar. Kurala uymayan karakterleri
  /// silmez; [validate] bunları kullanıcıya açıkça söyler.
  static String normalize(String input) {
    final buffer = StringBuffer();
    for (final char in input.trim().split('')) {
      buffer.write(_turkishMap[char] ?? char);
    }
    return buffer.toString().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
  }

  /// Hata mesajı döner; geçerliyse `null`.
  static String? validate(String input) {
    final value = normalize(input);
    if (value.isEmpty) return 'Bir kullanıcı adı yaz.';
    if (value.length < minLength) {
      return 'Kullanıcı adı en az $minLength karakter olmalı.';
    }
    if (value.length > maxLength) {
      return 'Kullanıcı adı en fazla $maxLength karakter olabilir.';
    }
    if (!RegExp(r'^[a-z0-9_.]+$').hasMatch(value)) {
      return 'Sadece harf, rakam, "_" ve "." kullanabilirsin.';
    }
    if (!_pattern.hasMatch(value)) {
      return 'Kullanıcı adı harf veya rakamla başlayıp bitmeli.';
    }
    return null;
  }

  static bool isValid(String input) => validate(input) == null;
}
