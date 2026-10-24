class WordSense {
  final String meaningTr;
  final String? exampleEn;
  final String? exampleTr;
  final String? note;

  const WordSense({
    required this.meaningTr,
    this.exampleEn,
    this.exampleTr,
    this.note,
  });

  factory WordSense.fromMap(Map<String, dynamic> map) {
    return WordSense(
      meaningTr: map['meaning_tr'] as String? ?? '',
      exampleEn: map['example_en'] as String?,
      exampleTr: map['example_tr'] as String?,
      note: map['note'] as String?,
    );
  }
}
