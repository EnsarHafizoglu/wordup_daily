import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// One listening attempt: partial text while the learner speaks, then a
/// final transcript. A null final text means nothing was understood.
abstract class SpeechRecognizer {
  /// Asks for the microphone and checks the device has a recognizer.
  Future<bool> initialize();

  Future<void> listen({
    required void Function(String text) onPartial,
    required void Function(String? text) onDone,
  });

  Future<void> stop();

  Future<void> cancel();
}

/// Device speech recognition, in English.
class DeviceSpeechRecognizer implements SpeechRecognizer {
  final SpeechToText _speech = SpeechToText();
  String? _localeId;
  void Function(String? text)? _onDone;
  String _lastText = '';
  bool _finished = true;

  @override
  Future<bool> initialize() async {
    try {
      final ok = await _speech.initialize(
        onError: _handleError,
        onStatus: _handleStatus,
      );
      if (!ok) return false;
      final locales = await _speech.locales();
      String? pick(bool Function(String id) test) {
        for (final locale in locales) {
          if (test(locale.localeId)) return locale.localeId;
        }
        return null;
      }

      _localeId = pick((id) => id == 'en_US' || id == 'en-US') ??
          pick((id) => id.toLowerCase().startsWith('en')) ??
          'en_US';
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> listen({
    required void Function(String text) onPartial,
    required void Function(String? text) onDone,
  }) async {
    _onDone = onDone;
    _lastText = '';
    _finished = false;
    try {
      await _speech.listen(
        onResult: (SpeechRecognitionResult result) {
          _lastText = result.recognizedWords;
          if (result.finalResult) {
            _finish();
          } else {
            onPartial(_lastText);
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: _localeId,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 12),
          pauseFor: const Duration(seconds: 3),
        ),
      );
    } catch (_) {
      _finish();
    }
  }

  void _handleStatus(String status) {
    if (status == SpeechToText.doneStatus) _finish();
  }

  void _handleError(SpeechRecognitionError error) => _finish();

  void _finish() {
    if (_finished) return;
    _finished = true;
    final text = _lastText.trim();
    _onDone?.call(text.isEmpty ? null : text);
  }

  @override
  Future<void> stop() => _speech.stop();

  @override
  Future<void> cancel() async {
    _finished = true;
    await _speech.cancel();
  }
}

final speechRecognizerProvider =
    Provider<SpeechRecognizer>((ref) => DeviceSpeechRecognizer());
