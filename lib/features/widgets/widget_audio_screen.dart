import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/english_speech.dart';

class WidgetAudioScreen extends StatefulWidget {
  const WidgetAudioScreen({super.key, required this.word});

  final String word;

  @override
  State<WidgetAudioScreen> createState() => _WidgetAudioScreenState();
}

class _WidgetAudioScreenState extends State<WidgetAudioScreen> {
  late final FlutterTts _tts;

  @override
  void initState() {
    super.initState();
    _tts = FlutterTts();
    _tts.setSpeechRate(0.42);
    WidgetsBinding.instance.addPostFrameCallback((_) => _speak());
  }

  Future<void> _speak() => speakEnglish(_tts, widget.word);

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.appBackground,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Icon(Icons.volume_up_rounded,
                        color: Theme.of(context).colorScheme.secondary,
                        size: 48),
                  ),
                  const SizedBox(height: 24),
                  Text(widget.word,
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineLarge
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Text('İngilizce telaffuz',
                      style: TextStyle(color: context.appOnSurfaceVariant)),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: _speak,
                    icon: Icon(Icons.replay_rounded),
                    label: Text('Tekrar dinle'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 22, vertical: 14),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => context.go('/learn'),
                    child: Text('Öğrenmeye geç'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
