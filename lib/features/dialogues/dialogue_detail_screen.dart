import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/english_speech.dart';
import '../../data/models/dialogue.dart';
import '../../data/models/vocabulary_word.dart';

final _dialogueTtsProvider = Provider<FlutterTts>((ref) {
  final tts = FlutterTts();
  tts.setLanguage('en-US');
  tts.setSpeechRate(0.47);
  ref.onDispose(tts.stop);
  return tts;
});

final _dialogueDetailProvider =
    FutureProvider.autoDispose.family<Dialogue?, String>((ref, id) {
  return ref.watch(dialogueRepositoryProvider).getDialogue(id);
});

Future<Map<String, Map<String, String>>> _voicesForSpeakers(
  FlutterTts tts,
  List<DialogueLine> lines,
) async {
  final speakerNames = lines.map((line) => line.speaker).toSet().toList();
  final result = <String, Map<String, String>>{};
  try {
    final rawVoices = await tts.getVoices as List? ?? const [];
    final voices = rawVoices
        .whereType<Map>()
        .map((voice) => voice.map(
            (key, value) => MapEntry(key.toString(), value?.toString() ?? '')))
        .where(
            (voice) => (voice['locale'] ?? '').toLowerCase().startsWith('en'))
        .toList();
    if (voices.isEmpty) return result;

    String voiceKey(Map<String, String> voice) =>
        '${voice['name'] ?? ''}|${voice['locale'] ?? ''}';
    final used = <String>{};
    for (var i = 0; i < speakerNames.length; i++) {
      final wantFemale = i == 0;
      final preferredList = voices.where((voice) {
        final name = (voice['name'] ?? '').toLowerCase();
        final matchesGender = wantFemale
            ? name.contains('female') ||
                name.contains('woman') ||
                name.contains('sfg')
            : (name.contains('male') && !name.contains('female')) ||
                name.contains('man') ||
                name.contains('sfb');
        return matchesGender && !used.contains(voiceKey(voice));
      }).toList();
      final exactEnglish = voices
          .where((voice) =>
              (voice['locale'] ?? '').toLowerCase() == 'en-us' &&
              !used.contains(voiceKey(voice)))
          .toList();
      final anyOther =
          voices.where((voice) => !used.contains(voiceKey(voice))).toList();
      final picked = (preferredList.isNotEmpty ? preferredList.first : null) ??
          (exactEnglish.isNotEmpty ? exactEnglish.first : null) ??
          (anyOther.isNotEmpty ? anyOther.first : voices[i % voices.length]);
      used.add(voiceKey(picked));
      final name = picked['name'] ?? '';
      final locale = picked['locale'] ?? 'en-US';
      if (name.isNotEmpty) {
        result[speakerNames[i]] = {'name': name, 'locale': locale};
      }
    }
  } catch (_) {
    // Some Android TTS engines do not expose their installed voice list.
  }
  return result;
}

class DialogueDetailScreen extends ConsumerStatefulWidget {
  const DialogueDetailScreen({super.key, required this.dialogueId});

  final String dialogueId;

  @override
  ConsumerState<DialogueDetailScreen> createState() =>
      _DialogueDetailScreenState();
}

class _DialogueDetailScreenState extends ConsumerState<DialogueDetailScreen> {
  final _showTranslation = <int>{};
  bool _quizStarted = false;
  int _quizIndex = 0;
  int? _selectedOption;
  int _correctAnswers = 0;
  bool _quizFinished = false;

  Future<void> _speak(String text) async {
    await speakEnglish(ref.read(_dialogueTtsProvider), text);
  }

  Future<void> _speakAll(Dialogue dialogue) async {
    final tts = ref.read(_dialogueTtsProvider);
    await tts.stop();
    await tts.setLanguage('en-US');
    await tts.awaitSpeakCompletion(true);
    final voices = await _voicesForSpeakers(tts, dialogue.lines);
    for (final line in dialogue.lines) {
      final voice = voices[line.speaker];
      if (voice != null) await tts.setVoice(voice);
      await tts.speak(line.textEn);
    }
  }

  Future<void> _toggleFavorite(Dialogue dialogue) async {
    await ref
        .read(dialogueRepositoryProvider)
        .setFavorite(dialogue.id, !dialogue.isFavorite);
    ref.invalidate(_dialogueDetailProvider(widget.dialogueId));
  }

  Future<void> _completeDialogue(Dialogue dialogue) async {
    await ref.read(dialogueRepositoryProvider).markCompleted(dialogue.id);
    ref.invalidate(_dialogueDetailProvider(widget.dialogueId));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diyalog tamamlandı olarak kaydedildi.')),
    );
  }

  Future<void> _favoriteLinkedWords(Dialogue dialogue) async {
    final vocab = ref.read(vocabularyRepositoryProvider);
    for (final id in dialogue.linkedWordIds) {
      try {
        final word = await vocab.getWord(id);
        if (word != null) await vocab.setFavorite(word.id, true);
      } catch (_) {}
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Diyalogdaki ifadeler favorilere eklendi.'),
      ),
    );
    ref.read(todayStudyWordsRevisionProvider.notifier).state++;
  }

  Future<void> _advanceQuiz(Dialogue dialogue) async {
    final selected = _selectedOption;
    if (selected == null) return;
    final question = dialogue.quiz[_quizIndex];
    if (selected == question.correctIndex) {
      _correctAnswers++;
    }
    if (_quizIndex >= dialogue.quiz.length - 1) {
      await ref.read(dialogueRepositoryProvider).markCompleted(dialogue.id);
      ref.invalidate(_dialogueDetailProvider(widget.dialogueId));
      if (!mounted) return;
      setState(() => _quizFinished = true);
      return;
    }
    setState(() {
      _quizIndex++;
      _selectedOption = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncDialogue = ref.watch(_dialogueDetailProvider(widget.dialogueId));
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(
        title: const Text('Diyalog'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/words?type=dialogue');
            }
          },
        ),
      ),
      body: asyncDialogue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: OutlinedButton(
            onPressed: () =>
                ref.invalidate(_dialogueDetailProvider(widget.dialogueId)),
            child: const Text('Yeniden dene'),
          ),
        ),
        data: (dialogue) {
          if (dialogue == null) {
            return const Center(child: Text('Diyalog bulunamadı.'));
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _quizStarted
                  ? _QuizView(
                      dialogue: dialogue,
                      index: _quizIndex,
                      selected: _selectedOption,
                      correctCount: _correctAnswers,
                      finished: _quizFinished,
                      onSelect: (value) =>
                          setState(() => _selectedOption = value),
                      onAdvance: () => _advanceQuiz(dialogue),
                      onClose: () => context.go('/words?type=dialogue'),
                    )
                  : _ConversationView(
                      dialogue: dialogue,
                      showTranslation: _showTranslation,
                      onToggleTranslation: (index) {
                        setState(() {
                          if (_showTranslation.contains(index)) {
                            _showTranslation.remove(index);
                          } else {
                            _showTranslation.add(index);
                          }
                        });
                      },
                      onSpeakLine: (line) => _speak(line.textEn),
                      onSpeakAll: () => _speakAll(dialogue),
                      onFavorite: () => _toggleFavorite(dialogue),
                      onFavoritePhrases: () => _favoriteLinkedWords(dialogue),
                      onComplete: dialogue.isCompleted
                          ? null
                          : () => _completeDialogue(dialogue),
                      onStartQuiz: dialogue.quiz.isEmpty
                          ? null
                          : () => setState(() {
                                _quizStarted = true;
                                _quizIndex = 0;
                                _selectedOption = null;
                                _correctAnswers = 0;
                                _quizFinished = false;
                              }),
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _ConversationView extends ConsumerWidget {
  const _ConversationView({
    required this.dialogue,
    required this.showTranslation,
    required this.onToggleTranslation,
    required this.onSpeakLine,
    required this.onSpeakAll,
    required this.onFavorite,
    required this.onFavoritePhrases,
    required this.onComplete,
    required this.onStartQuiz,
  });

  final Dialogue dialogue;
  final Set<int> showTranslation;
  final ValueChanged<int> onToggleTranslation;
  final ValueChanged<DialogueLine> onSpeakLine;
  final VoidCallback onSpeakAll;
  final VoidCallback onFavorite;
  final VoidCallback onFavoritePhrases;
  final VoidCallback? onComplete;
  final VoidCallback? onStartQuiz;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Text(
          dialogue.titleEn,
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          dialogue.titleTr,
          style: TextStyle(color: context.appOnSurfaceVariant, fontSize: 15),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Chip(label: dialogue.level, color: scheme.primary),
            const _Chip(label: 'Diyalog', color: AppTheme.coral),
            if (dialogue.isCompleted)
              const _Chip(label: 'Tamamlandı', color: AppTheme.success),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          dialogue.scenario,
          style: TextStyle(
            color: context.appOnSurfaceVariant,
            height: 1.4,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onSpeakAll,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Baştan dinle'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: onFavorite,
              tooltip: dialogue.isFavorite
                  ? 'Favorilerden çıkar'
                  : 'Favorilere ekle',
              icon: Icon(
                dialogue.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...List.generate(dialogue.lines.length, (index) {
          final line = dialogue.lines[index];
          final mine = index.isOdd;
          return Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                decoration: BoxDecoration(
                  color: mine
                      ? scheme.primary.withValues(alpha: .12)
                      : context.appSurface,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(mine ? 18 : 6),
                    bottomRight: Radius.circular(mine ? 6 : 18),
                  ),
                  border: Border.all(color: context.appOutline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.speaker,
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      line.textEn,
                      style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    if (showTranslation.contains(index)) ...[
                      const SizedBox(height: 6),
                      Text(
                        line.textTr,
                        style: TextStyle(
                          color: context.appOnSurfaceVariant,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      if (line.usageNote != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          line.usageNote!,
                          style: TextStyle(
                            color: context.appOnSurfaceMuted,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => onToggleTranslation(index),
                          child: Text(
                            showTranslation.contains(index)
                                ? 'Türkçeyi gizle'
                                : 'Türkçeyi göster',
                          ),
                        ),
                        IconButton(
                          tooltip: 'Bu repliği dinle',
                          onPressed: () => onSpeakLine(line),
                          icon: const Icon(Icons.volume_up_rounded, size: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onFavoritePhrases,
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('İfadeleri favorilere ekle'),
        ),
        _LinkedWords(ids: dialogue.linkedWordIds),
        const SizedBox(height: 12),
        if (onComplete != null)
          FilledButton.icon(
            onPressed: onComplete,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Diyaloğu tamamlandı olarak işaretle'),
          ),
        if (onStartQuiz != null)
          FilledButton.icon(
            onPressed: onStartQuiz,
            icon: const Icon(Icons.quiz_outlined),
            label: const Text('Anlama testine geç'),
          ),
      ],
    );
  }
}

class _LinkedWords extends ConsumerWidget {
  const _LinkedWords({required this.ids});

  final List<String> ids;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ids.isEmpty) return const SizedBox.shrink();
    return FutureBuilder<List<VocabularyWord>>(
      future: Future.wait(ids.map((id) async {
        final word = await ref.read(vocabularyRepositoryProvider).getWord(id);
        return word;
      })).then((items) => items.whereType<VocabularyWord>().toList()),
      builder: (context, snapshot) {
        final words = snapshot.data ?? const <VocabularyWord>[];
        if (words.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bu diyalogdaki ifadeler',
                style: TextStyle(
                  color: context.appOnSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ...words.map(
                (word) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(word.word),
                  subtitle: Text(word.meaningTr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/learn?wordId=${word.id}'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuizView extends StatelessWidget {
  const _QuizView({
    required this.dialogue,
    required this.index,
    required this.selected,
    required this.correctCount,
    required this.finished,
    required this.onSelect,
    required this.onAdvance,
    required this.onClose,
  });

  final Dialogue dialogue;
  final int index;
  final int? selected;
  final int correctCount;
  final bool finished;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdvance;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    if (finished) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Test bitti',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              '$correctCount / ${dialogue.quiz.length} doğru',
              style: TextStyle(color: context.appOnSurfaceVariant),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: onClose,
              child: const Text('Kütüphaneye dön'),
            ),
          ],
        ),
      );
    }
    final question = dialogue.quiz[index];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text(
          'Soru ${index + 1} / ${dialogue.quiz.length}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          question.prompt,
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        ...List.generate(question.options.length, (optionIndex) {
          final isSelected = selected == optionIndex;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => onSelect(optionIndex),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                backgroundColor: isSelected
                    ? Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: .12)
                    : context.appSurface,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              child: Text(question.options[optionIndex]),
            ),
          );
        }),
        if (selected != null) ...[
          const SizedBox(height: 8),
          Text(
            question.explanation,
            style: TextStyle(color: context.appOnSurfaceVariant, height: 1.4),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: selected == null ? null : onAdvance,
          child: Text(
            index >= dialogue.quiz.length - 1 ? 'Bitir' : 'Sonraki',
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style:
            TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
  }
}
