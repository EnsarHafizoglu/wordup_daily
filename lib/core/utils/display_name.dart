class DisplayName {
  DisplayName._();

  static String normalize(String value) {
    final name = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) {
      throw const FormatException('Ad soyad boş bırakılamaz.');
    }
    if (name.runes.length > 60) {
      throw const FormatException('Ad soyad en fazla 60 karakter olabilir.');
    }
    if (name.runes
        .any((rune) => rune < 0x20 || (rune >= 0x7f && rune <= 0x9f))) {
      throw const FormatException('Ad soyad geçersiz karakter içeriyor.');
    }
    return name;
  }
}
