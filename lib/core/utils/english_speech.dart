import 'package:flutter_tts/flutter_tts.dart';

/// Speaks only English learning content, regardless of the device's current TTS locale.
Future<void> speakEnglish(FlutterTts tts, String text) async {
  final phrase = text.trim();
  if (phrase.isEmpty) return;
  await tts.stop();
  await tts.setLanguage('en-US');
  await tts.speak(phrase);
}
