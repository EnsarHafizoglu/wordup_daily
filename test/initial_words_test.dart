import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled catalog supports a 15-word session at every level', () async {
    final catalog = jsonDecode(
      await rootBundle.loadString('assets/initial_words.json'),
    ) as Map<String, dynamic>;
    final words = (catalog['words'] as List).cast<Map<String, dynamic>>();

    for (final level in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) {
      expect(
        words.where((word) => word['level'] == level).length,
        greaterThanOrEqualTo(15),
        reason: '$level must have enough distinct words for the largest goal',
      );
    }

    final ids = words.map((word) => word['id'] as String).toSet();
    expect(ids, hasLength(words.length));
  });
}
