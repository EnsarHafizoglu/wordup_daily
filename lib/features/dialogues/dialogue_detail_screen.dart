import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/english_speech.dart';
import '../../data/models/dialogue.dart';
import '../../data/models/vocabulary_word.dart';
import 'dialogue_world_screen.dart';

final _dialogueTtsProvider = Provider<FlutterTts>((ref) {
  final tts = FlutterTts();
  tts.setLanguage('en-US');
  tts.setSpeechRate(0.47);
  ref.onDispose(tts.stop);
  return tts;
});

final _dialogueDetailProvider =
    FutureProvider.autoDispose.family<Dialogue?, String>((ref, id) {
  final level = ref.watch(userProfileProvider).valueOrNull?.level ?? 'A1';
  return ref.watch(dialogueRepositoryProvider).getDialogue(id, maxLevel: level);
});

IconData _placeIcon(String? category) {
  final value = (category ?? '').toLowerCase();
  if (value.contains('kafe') || value.contains('cafe')) {
    return Icons.local_cafe_rounded;
  }
  if (value.contains('otel') || value.contains('hotel')) {
    return Icons.hotel_rounded;
  }
  if (value.contains('eczane') || value.contains('pharmacy')) {
    return Icons.local_pharmacy_rounded;
  }
  if (value.contains('havalimanı') || value.contains('airport')) {
    return Icons.flight_rounded;
  }
  if (value.contains('otobüs') || value.contains('bus')) {
    return Icons.directions_bus_rounded;
  }
  if (value.contains('tren') || value.contains('train')) {
    return Icons.train_rounded;
  }
  if (value.contains('market') || value.contains('mağaza')) {
    return Icons.shopping_bag_rounded;
  }
  if (value.contains('restoran') || value.contains('restaurant')) {
    return Icons.restaurant_rounded;
  }
  if (value.contains('kütüphane') || value.contains('library')) {
    return Icons.local_library_rounded;
  }
  if (value.contains('şehir') || value.contains('city')) {
    return Icons.location_city_rounded;
  }
  return Icons.place_rounded;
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
  int _lineIndex = 0;
  String? _autoSpokenDialogueId;
  bool _dialogueFinished = false;

  Future<void> _speak(String text) async {
    await speakEnglish(ref.read(_dialogueTtsProvider), text);
  }

  Future<void> _nextLine(Dialogue dialogue) async {
    if (_lineIndex < dialogue.lines.length - 1) {
      final nextIndex = _lineIndex + 1;
      setState(() {
        _lineIndex = nextIndex;
        _showTranslation.remove(nextIndex);
      });
      await _speak(dialogue.lines[nextIndex].textEn);
      return;
    }
    if (dialogue.quiz.isNotEmpty) {
      setState(() {
        _quizStarted = true;
        _quizIndex = 0;
        _selectedOption = null;
        _correctAnswers = 0;
        _quizFinished = false;
      });
    } else if (!dialogue.isCompleted) {
      await _completeDialogue(dialogue);
      if (mounted) setState(() => _dialogueFinished = true);
    } else {
      setState(() => _dialogueFinished = true);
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
    ref.invalidate(dailyFeaturedProvider);
    ref.invalidate(dialogueAdventurePathProvider);
    final level = ref.read(userProfileProvider).valueOrNull?.level ?? 'A1';
    ref.invalidate(learningPathProvider(level));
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
      ref.invalidate(dailyFeaturedProvider);
      ref.invalidate(dialogueAdventurePathProvider);
      final level = ref.read(userProfileProvider).valueOrNull?.level ?? 'A1';
      ref.invalidate(learningPathProvider(level));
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
              context.go('/dialogues');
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
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Bu diyalog henüz açık değil. Önce bağlı kelimeleri çalışıp önceki diyaloğu tamamla.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (dialogue.lines.isNotEmpty &&
              _autoSpokenDialogueId != dialogue.id) {
            _autoSpokenDialogueId = dialogue.id;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_quizStarted) {
                _speak(dialogue.lines[_lineIndex].textEn);
              }
            });
          }
          return DialogueGameBackdrop(
            scene: DialogueBackdropScene.conversation,
            accent: Theme.of(context).colorScheme.tertiary,
            child: Center(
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
                        onClose: () => context.go('/dialogues'),
                      )
                    : _ConversationView(
                        dialogue: dialogue,
                        currentLineIndex: _lineIndex,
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
                        onSpeakAll: () => _speak(dialogue.lines.isEmpty
                            ? ''
                            : dialogue.lines[_lineIndex].textEn),
                        onNextLine: () => _nextLine(dialogue),
                        finished: _dialogueFinished,
                        onFavorite: () => _toggleFavorite(dialogue),
                        onFavoritePhrases: () => _favoriteLinkedWords(dialogue),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LessonGuideCard extends StatelessWidget {
  const _LessonGuideCard();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.tertiary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.appSurface.withValues(alpha: .95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: .24)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: .1),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.school_rounded, color: accent, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bu derste',
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(
                  'Diyaloğu dinle, repliklere dokunup çevirileri keşfet, mini sınavla öğrendiklerini pekiştir.',
                  style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 11,
                      height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationView extends ConsumerWidget {
  const _ConversationView({
    required this.dialogue,
    required this.currentLineIndex,
    required this.showTranslation,
    required this.onToggleTranslation,
    required this.onSpeakLine,
    required this.onSpeakAll,
    required this.onNextLine,
    required this.finished,
    required this.onFavorite,
    required this.onFavoritePhrases,
  });

  final Dialogue dialogue;
  final int currentLineIndex;
  final Set<int> showTranslation;
  final ValueChanged<int> onToggleTranslation;
  final ValueChanged<DialogueLine> onSpeakLine;
  final VoidCallback onSpeakAll;
  final VoidCallback onNextLine;
  final bool finished;
  final VoidCallback onFavorite;
  final VoidCallback onFavoritePhrases;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(19, 18, 19, 17),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: Theme.of(context).brightness == Brightness.dark
                  ? const [Color(0xFF29483D), Color(0xFF1F302B)]
                  : const [Color(0xFF3D7660), Color(0xFF294F43)],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: .15),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -12,
                top: -16,
                child: Icon(
                  _placeIcon(dialogue.category),
                  size: 92,
                  color: Colors.white.withValues(alpha: .07),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_stories_rounded,
                          size: 14, color: Color(0xFFE8C891)),
                      const SizedBox(width: 7),
                      Text(
                        '${dialogue.level}  ·  ${dialogue.category?.toUpperCase() ?? 'HİKÂYE'}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: .75),
                          fontSize: 9,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Spacer(),
                      if (dialogue.isCompleted)
                        const Icon(Icons.check_circle_rounded,
                            color: Color(0xFFB6D7B9), size: 18),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Text(
                    dialogue.titleEn,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          height: 1.12,
                        ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    dialogue.titleTr,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .78),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (dialogue.scenario.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: .12)),
                      ),
                      child: Text(
                        dialogue.scenario,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: .92),
                          height: 1.4,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _LessonGuideCard(),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onSpeakAll,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Tekrar dinle'),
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
        const SizedBox(height: 19),
        Row(
          children: [
            Text(
              'KONUŞMA',
              style: TextStyle(
                color: context.appOnSurfaceMuted,
                fontSize: 9,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.coral,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              dialogue.lines.isEmpty
                  ? 'Replik yok'
                  : 'Replik ${currentLineIndex + 1} / ${dialogue.lines.length}',
              style: TextStyle(
                color: context.appOnSurfaceMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Icon(Icons.touch_app_rounded,
                size: 13, color: context.appOnSurfaceMuted),
            const SizedBox(width: 4),
            Text('Çeviri için dokun',
                style:
                    TextStyle(color: context.appOnSurfaceMuted, fontSize: 10)),
          ],
        ),
        const SizedBox(height: 13),
        if (dialogue.lines.isNotEmpty) ...[
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(.04, .02),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Builder(
                key: ValueKey(currentLineIndex),
                builder: (context) {
                  final index =
                      currentLineIndex.clamp(0, dialogue.lines.length - 1);
                  final line = dialogue.lines[index];
                  final mine = index.isOdd;
                  final bubbleColor = mine
                      ? scheme.primaryContainer.withValues(alpha: .92)
                      : context.appSurface;
                  return Align(
                    alignment:
                        mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .84,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (!mine) ...[
                              _SpeakerAvatar(label: line.speaker, mine: false),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Container(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 11, 10, 7),
                                decoration: BoxDecoration(
                                  color: bubbleColor,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(20),
                                    topRight: const Radius.circular(20),
                                    bottomLeft: Radius.circular(mine ? 20 : 6),
                                    bottomRight: Radius.circular(mine ? 6 : 20),
                                  ),
                                  border: Border.all(
                                    color: mine
                                        ? scheme.primary.withValues(alpha: .22)
                                        : context.appOutline,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: .045),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      line.speaker.toUpperCase(),
                                      style: TextStyle(
                                        color: mine
                                            ? scheme.primary
                                            : AppTheme.coral,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 9,
                                        letterSpacing: .8,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      line.textEn,
                                      style: TextStyle(
                                        color: context.appOnSurface,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                      ),
                                    ),
                                    if (showTranslation.contains(index)) ...[
                                      const SizedBox(height: 9),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(9),
                                        decoration: BoxDecoration(
                                          color: context.appBackground
                                              .withValues(alpha: .7),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(line.textTr,
                                                style: TextStyle(
                                                  color: context
                                                      .appOnSurfaceVariant,
                                                  fontSize: 13,
                                                  height: 1.35,
                                                )),
                                            if (line.usageNote != null) ...[
                                              const SizedBox(height: 5),
                                              Text(line.usageNote!,
                                                  style: TextStyle(
                                                    color: context
                                                        .appOnSurfaceMuted,
                                                    fontSize: 11,
                                                    height: 1.35,
                                                  )),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 2),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 5),
                                            minimumSize: const Size(0, 30),
                                          ),
                                          onPressed: () =>
                                              onToggleTranslation(index),
                                          icon: Icon(
                                            showTranslation.contains(index)
                                                ? Icons.translate_rounded
                                                : Icons.translate_outlined,
                                            size: 15,
                                          ),
                                          label: Text(
                                            showTranslation.contains(index)
                                                ? 'Gizle'
                                                : 'Çeviri',
                                            style:
                                                const TextStyle(fontSize: 11),
                                          ),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          constraints:
                                              const BoxConstraints.tightFor(
                                                  width: 32, height: 30),
                                          tooltip: 'Bu repliği dinle',
                                          onPressed: () => onSpeakLine(line),
                                          icon: const Icon(
                                              Icons.volume_up_rounded,
                                              size: 18),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (mine) ...[
                              const SizedBox(width: 8),
                              _SpeakerAvatar(label: line.speaker, mine: true),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: finished ? null : onNextLine,
            icon: Icon(currentLineIndex >= dialogue.lines.length - 1
                ? (dialogue.quiz.isNotEmpty
                    ? Icons.quiz_rounded
                    : Icons.check_rounded)
                : Icons.arrow_forward_rounded),
            label: Text(finished
                ? 'Diyalog tamamlandı'
                : currentLineIndex >= dialogue.lines.length - 1
                    ? (dialogue.quiz.isNotEmpty
                        ? 'Sorulara geç'
                        : 'Diyaloğu bitir')
                    : 'Sonraki replik'),
          ),
        ] else if (dialogue.quiz.isNotEmpty) ...[
          FilledButton.icon(
            onPressed: finished ? null : () => onNextLine(),
            icon: const Icon(Icons.quiz_rounded),
            label: Text(finished ? 'Diyalog tamamlandı' : 'Sorulara geç'),
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onFavoritePhrases,
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('İfadeleri favorilere ekle'),
        ),
        _LinkedWords(ids: dialogue.linkedWordIds),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _SpeakerAvatar extends StatelessWidget {
  const _SpeakerAvatar({required this.label, required this.mine});

  final String label;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final color = mine ? Theme.of(context).colorScheme.primary : AppTheme.coral;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: .14),
        border: Border.all(color: color.withValues(alpha: .28)),
      ),
      child: Text(
        label.characters.first.toUpperCase(),
        style:
            TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900),
      ),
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
