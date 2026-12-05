import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../auth/protect_account.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dialogue_word_lookup.dart';
import '../../core/utils/english_speech.dart';
import '../../data/models/dialogue.dart';
import '../../data/models/learning_unit.dart';
import '../../data/models/vocabulary_word.dart';
import '../../data/repositories/learning_path_repository.dart';
import '../learning/unit_word_chips.dart';
import '../../core/services/speech_recognizer.dart';
import '../../core/utils/pronunciation_match.dart';
import '../../core/widgets/premium.dart';

part 'speaking_practice.dart';

/// Everything the dialogue screen needs: the dialogue itself, or why it is
/// still locked, plus its place on the learning path.
class _DialogueScreenData {
  const _DialogueScreenData({
    this.dialogue,
    this.step,
    this.next,
    this.locked = false,
  });

  final Dialogue? dialogue;
  final LearningUnitStep? step;
  final LearningUnitStep? next;
  final bool locked;
}

Future<_DialogueScreenData> _loadScreenData(Ref ref, String id) async {
  final level = ref.read(userProfileProvider).valueOrNull?.level ?? 'A1';
  ({LearningUnitStep step, LearningUnitStep? next})? unit;
  try {
    unit = await ref
        .read(learningPathRepositoryProvider)
        .stepForDialogue(dialogueId: id, startLevel: level);
  } on LearningPathLockedException {
    return const _DialogueScreenData(locked: true);
  } catch (_) {
    unit = null;
  }
  if (unit != null && !unit.step.dialogueUnlocked) {
    return _DialogueScreenData(step: unit.step, next: unit.next, locked: true);
  }
  final dialogue = await ref
      .read(dialogueRepositoryProvider)
      .getDialogue(id, maxLevel: level, checkAccess: false);
  return _DialogueScreenData(
    dialogue: dialogue,
    step: unit?.step,
    next: unit?.next,
  );
}

final _dialogueScreenProvider =
    FutureProvider.autoDispose.family<_DialogueScreenData, String>((ref, id) {
  ref.watch(userProfileProvider.select((p) => p.valueOrNull?.level));
  return _loadScreenData(ref, id);
});

enum _Phase { intro, conversation, speaking, result }

class DialogueDetailScreen extends ConsumerStatefulWidget {
  const DialogueDetailScreen({super.key, required this.dialogueId});

  final String dialogueId;

  @override
  ConsumerState<DialogueDetailScreen> createState() =>
      _DialogueDetailScreenState();
}

class _DialogueDetailScreenState extends ConsumerState<DialogueDetailScreen> {
  final FlutterTts _tts = FlutterTts();
  final _scroll = ScrollController();

  _Phase _phase = _Phase.intro;
  int _shownLines = 0;
  final _translated = <int>{};

  /// Score of each spoken sentence; null when it was skipped.
  List<double?> _speechScores = const [];
  bool? _favorite;
  bool _saving = false;
  bool _justCompleted = false;
  LearningUnitStep? _nextAfterCompletion;

  ({int lineIndex, int tokenIndex, String word})? _selectedWord;
  DialogueWordMeaning? _wordMeaning;
  bool _lookingUpWord = false;
  int _lookupNonce = 0;

  @override
  void initState() {
    super.initState();
    _tts.setSpeechRate(0.47);
  }

  @override
  void dispose() {
    _tts.stop();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _speak(String text) => speakEnglish(_tts, text);

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _start(Dialogue dialogue) {
    if (dialogue.lines.isEmpty) {
      _afterConversation(dialogue);
      return;
    }
    setState(() {
      _phase = _Phase.conversation;
      _shownLines = 1;
      _translated.clear();
      _clearWordSelection();
    });
    _speak(dialogue.lines.first.textEn);
  }

  void _nextLine(Dialogue dialogue) {
    if (_shownLines < dialogue.lines.length) {
      setState(() {
        _shownLines++;
        _clearWordSelection();
      });
      _speak(dialogue.lines[_shownLines - 1].textEn);
      _scrollToEnd();
      return;
    }
    _afterConversation(dialogue);
  }

  void _afterConversation(Dialogue dialogue) {
    _tts.stop();
    _clearWordSelection();
    if (_practiceLines(dialogue.lines).isNotEmpty) {
      setState(() => _phase = _Phase.speaking);
      return;
    }
    _complete(dialogue);
  }

  Future<void> _complete(Dialogue dialogue) async {
    if (_saving) return;
    setState(() => _saving = true);
    final wasCompleted = dialogue.isCompleted;
    await ref.read(dialogueRepositoryProvider).markCompleted(dialogue.id);
    final level = ref.read(userProfileProvider).valueOrNull?.level ?? 'A1';
    ref.invalidate(todayDialogueCountProvider);
    ref.invalidate(dailyStudyStreakProvider);
    // Buddy streaks and invite rewards depend on finishing the stop.
    ref.invalidate(socialProvider);
    ref.invalidate(learningPathProvider(level));
    LearningUnitStep? next;
    try {
      next = (await ref
              .read(learningPathRepositoryProvider)
              .stepForDialogue(dialogueId: dialogue.id, startLevel: level))
          ?.next;
    } catch (_) {
      next = null;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _justCompleted = !wasCompleted;
      _nextAfterCompletion = next;
      _phase = _Phase.result;
    });
    // Hesabı Google/Apple'a bağlı olmayan kullanıcıya her yeni durakta
    // "İlerlemeni koru" kartı: önce sonuç ekranı görünsün.
    if (!wasCompleted && _isAnonymousAccount()) {
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      if (mounted) await maybeShowProtectAccountSheet(context, ref);
    }
  }

  bool _isAnonymousAccount() {
    try {
      return ref.read(authRepositoryProvider).isAnonymous;
    } catch (_) {
      return false; // Oturum servisi yoksa (ör. testler) kart gösterilmez.
    }
  }

  void _restart() {
    setState(() {
      _phase = _Phase.intro;
      _shownLines = 0;
      _translated.clear();
      _speechScores = const [];
      _clearWordSelection();
    });
    ref.invalidate(_dialogueScreenProvider(widget.dialogueId));
  }

  void _clearWordSelection() {
    _lookupNonce++;
    _selectedWord = null;
    _wordMeaning = null;
    _lookingUpWord = false;
  }

  Future<DialogueWordMeaning?> _resolveWordMeaning({
    required String rawWord,
    required String sentence,
    required List<VocabularyWord> linkedWords,
  }) async {
    final normalized = normalizeLookupWord(rawWord);
    if (normalized.isEmpty) return null;

    // 1. Check multi-word or single-word matches in the dialogue's linked words.
    final normalizedSentence = normalizeLookupWord(sentence);
    for (final linked in linkedWords) {
      final candidate = normalizeLookupWord(linked.word);
      if (candidate.contains(' ') &&
          candidate.split(RegExp(r'\s+')).contains(normalized) &&
          normalizedSentence.contains(candidate)) {
        return DialogueWordMeaning(
          word: linked.word,
          meaningTr: linked.meaningTr,
          partOfSpeech: linked.partOfSpeech,
          pronunciation: linked.pronunciation,
          level: linked.level,
          wordId: linked.id,
          fromCatalog: true,
        );
      }
    }
    final forms = candidateWordForms(rawWord).toSet();
    for (final linked in linkedWords) {
      if (forms.contains(normalizeLookupWord(linked.word))) {
        return DialogueWordMeaning(
          word: linked.word,
          meaningTr: linked.meaningTr,
          partOfSpeech: linked.partOfSpeech,
          pronunciation: linked.pronunciation,
          level: linked.level,
          wordId: linked.id,
          fromCatalog: true,
        );
      }
    }

    // 2. Check the full local + remote vocabulary catalog.
    try {
      final catalogWord =
          await ref.read(vocabularyRepositoryProvider).findWordByText(rawWord);
      if (catalogWord != null) {
        return DialogueWordMeaning(
          word: catalogWord.word,
          meaningTr: catalogWord.meaningTr,
          partOfSpeech: catalogWord.partOfSpeech,
          pronunciation: catalogWord.pronunciation,
          level: catalogWord.level,
          wordId: catalogWord.id,
          fromCatalog: true,
        );
      }
    } catch (_) {}

    // 3. Check built-in core dialogue glossary (pronouns, verbs, contractions).
    final coreMatch = lookupCoreDialogueWord(rawWord);
    if (coreMatch != null) return coreMatch;

    // 4. Online translation fallback if available.
    final online = await fetchOnlineWordTranslation(rawWord);
    if (online != null) {
      return DialogueWordMeaning(word: rawWord, meaningTr: online);
    }
    return null;
  }

  Future<void> _selectConversationWord({
    required int lineIndex,
    required int tokenIndex,
    required String word,
    required String sentence,
    required List<VocabularyWord> linkedWords,
  }) async {
    unawaited(_speak(word));
    final current = _selectedWord;
    if (current != null &&
        current.lineIndex == lineIndex &&
        current.tokenIndex == tokenIndex) {
      setState(_clearWordSelection);
      return;
    }
    final nonce = ++_lookupNonce;
    setState(() {
      _selectedWord = (
        lineIndex: lineIndex,
        tokenIndex: tokenIndex,
        word: word,
      );
      _wordMeaning = null;
      _lookingUpWord = true;
    });
    final resolved = await _resolveWordMeaning(
      rawWord: word,
      sentence: sentence,
      linkedWords: linkedWords,
    );
    if (!mounted || nonce != _lookupNonce) return;
    setState(() {
      _wordMeaning = resolved;
      _lookingUpWord = false;
    });
  }

  Future<void> _toggleFavorite(Dialogue dialogue) async {
    final value = !(_favorite ?? dialogue.isFavorite);
    setState(() => _favorite = value);
    await ref.read(dialogueRepositoryProvider).setFavorite(dialogue.id, value);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(value
            ? 'Diyalog favorilerine eklendi.'
            : 'Diyalog favorilerden çıkarıldı.'),
      ));
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dialogues');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(_dialogueScreenProvider(widget.dialogueId));
    final dialogue = data.valueOrNull?.dialogue;
    return Scaffold(
      backgroundColor: context.appBackground,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kapat',
          icon: const Icon(Icons.close_rounded),
          onPressed: _close,
        ),
        title: Text(_phaseTitle),
        actions: [
          if (dialogue != null)
            IconButton(
              tooltip: (_favorite ?? dialogue.isFavorite)
                  ? 'Favorilerden çıkar'
                  : 'Favorilere ekle',
              onPressed: () => _toggleFavorite(dialogue),
              icon: Icon(
                (_favorite ?? dialogue.isFavorite)
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color:
                    (_favorite ?? dialogue.isFavorite) ? AppTheme.coral : null,
              ),
            ),
        ],
        bottom: dialogue == null || _phase == _Phase.intro
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(34),
                child: _StageIndicator(
                  phase: _phase,
                  hasSpeaking: _practiceLines(dialogue.lines).isNotEmpty,
                ),
              ),
      ),
      body: data.when(
        loading: () => const SkeletonPage(),
        error: (_, __) => _MessageView(
          icon: Icons.cloud_off_rounded,
          title: 'Diyalog yüklenemedi',
          message: 'İnternet bağlantını kontrol edip yeniden dene.',
          primaryLabel: 'Yeniden dene',
          onPrimary: () =>
              ref.invalidate(_dialogueScreenProvider(widget.dialogueId)),
        ),
        data: (screen) {
          if (screen.locked) return _LockedView(step: screen.step);
          final dialogue = screen.dialogue;
          if (dialogue == null) {
            return _MessageView(
              icon: Icons.search_off_rounded,
              title: 'Diyalog bulunamadı',
              message: 'Bu diyalog kaldırılmış ya da henüz hazır değil.',
              primaryLabel: 'Öğrenme yoluna dön',
              onPrimary: () => context.go('/dialogues'),
            );
          }
          final wordIds = screen.step?.wordIds ?? dialogue.linkedWordIds;
          final linkedWords = wordIds.isEmpty
              ? const <VocabularyWord>[]
              : ref
                      .watch(wordsByIdsProvider(wordIds.join(',')))
                      .valueOrNull ??
                  const <VocabularyWord>[];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                child: KeyedSubtree(
                  key: ValueKey(_phase),
                  child: switch (_phase) {
                    _Phase.intro => _IntroView(
                        dialogue: dialogue,
                        step: screen.step,
                        onStart: () => _start(dialogue),
                      ),
                    _Phase.conversation => _ConversationView(
                        dialogue: dialogue,
                        shownLines: _shownLines,
                        translated: _translated,
                        controller: _scroll,
                        busy: _saving,
                        selectedWord: _selectedWord,
                        wordMeaning: _wordMeaning,
                        lookingUpWord: _lookingUpWord,
                        onSelectWord: (lineIndex, tokenIndex, word) =>
                            _selectConversationWord(
                          lineIndex: lineIndex,
                          tokenIndex: tokenIndex,
                          word: word,
                          sentence: dialogue.lines[lineIndex].textEn,
                          linkedWords: linkedWords,
                        ),
                        onDismissWord: () => setState(_clearWordSelection),
                        onToggleTranslation: (index) => setState(() {
                          if (!_translated.remove(index)) {
                            _translated.add(index);
                          }
                        }),
                        onSpeak: _speak,
                        onNext: () => _nextLine(dialogue),
                      ),
                    _Phase.speaking => _SpeakingPractice(
                        lines: _practiceLines(dialogue.lines),
                        busy: _saving,
                        onSpeak: _speak,
                        onStopSpeaking: _tts.stop,
                        onLookupWord: (word, sentence) => _resolveWordMeaning(
                          rawWord: word,
                          sentence: sentence,
                          linkedWords: linkedWords,
                        ),
                        onFinished: (scores) {
                          _speechScores = scores;
                          _complete(dialogue);
                        },
                      ),
                    _Phase.result => _ResultView(
                        dialogue: dialogue,
                        speechScores: _speechScores,
                        firstTime: _justCompleted,
                        inPath: screen.step != null,
                        next: _nextAfterCompletion,
                        onReplay: _restart,
                      ),
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String get _phaseTitle => switch (_phase) {
        _Phase.intro => 'Diyalog',
        _Phase.conversation => 'Konuşma',
        _Phase.speaking => 'Sesli tekrar',
        _Phase.result => 'Tamamlandı',
      };
}

// ── Shared pieces ───────────────────────────────────────────────────────────

/// Three-step indicator so the learner always knows where they are.
class _StageIndicator extends StatelessWidget {
  const _StageIndicator({required this.phase, required this.hasSpeaking});

  final _Phase phase;
  final bool hasSpeaking;

  @override
  Widget build(BuildContext context) {
    final stages = [
      (_Phase.conversation, 'Konuşma'),
      if (hasSpeaking) (_Phase.speaking, 'Sesli tekrar'),
      (_Phase.result, 'Sonuç'),
    ];
    final current = stages.indexWhere((s) => s.$1 == phase);
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < stages.length; i++) ...[
            if (i > 0)
              Container(
                width: 18,
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: i <= current ? primary : context.appOutline,
              ),
            Flexible(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < current
                        ? AppTheme.teal
                        : i == current
                            ? primary
                            : context.appOutline,
                  ),
                  child: i < current
                      ? const Icon(Icons.check_rounded,
                          size: 12, color: Colors.white)
                      : Text('${i + 1}',
                          style: TextStyle(
                              color: i == current
                                  ? Colors.white
                                  : context.appOnSurfaceMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(stages[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: i == current
                              ? context.appOnSurface
                              : context.appOnSurfaceMuted,
                          fontSize: 12,
                          fontWeight: i == current
                              ? FontWeight.w800
                              : FontWeight.w600)),
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

/// A full-width action pinned to the bottom of the screen.
class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? leading;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      decoration: BoxDecoration(
        color: context.appSurface,
        border: Border(top: BorderSide(color: context.appOutline)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: busy ? null : onPressed,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    textStyle: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w800),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                                child: Text(label,
                                    overflow: TextOverflow.ellipsis)),
                            if (icon != null) ...[
                              const SizedBox(width: 8),
                              Icon(icon, size: 20),
                            ],
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.accent,
    this.extra,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Color? accent;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? Theme.of(context).colorScheme.primary;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: .12),
                ),
                child: Icon(icon, size: 36, color: color),
              ),
              const SizedBox(height: 18),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: context.appOnSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: context.appOnSurfaceVariant,
                      fontSize: 14,
                      height: 1.5)),
              if (extra != null) ...[
                const SizedBox(height: 16),
                extra!,
              ],
              if (primaryLabel != null) ...[
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: onPrimary,
                    child: Text(primaryLabel!),
                  ),
                ),
              ],
              if (secondaryLabel != null) ...[
                const SizedBox(height: 8),
                TextButton(
                    onPressed: onSecondary, child: Text(secondaryLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LockedView extends StatelessWidget {
  const _LockedView({required this.step});

  final LearningUnitStep? step;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    if (step != null && step.waitsForTomorrow) {
      return _MessageView(
        icon: Icons.nightlight_round,
        accent: AppTheme.accentDark,
        title: 'Yarın açılacak',
        message: 'Bugünün durağını bitirdin. Günde bir yeni durak açılıyor; '
            '“${step.displayTitle}” yarın seni bekliyor.',
        primaryLabel: 'Öğrenme yoluna dön',
        onPrimary: () => context.go('/learn'),
      );
    }
    if (step != null && step.wordsUnlocked && step.canStudyWords) {
      final remaining = step.unlearnedWordIds.length;
      return _MessageView(
        icon: Icons.lock_outline_rounded,
        accent: AppTheme.accentDark,
        title: 'Önce kelimeleri öğren',
        message: '“${step.displayTitle}” diyaloğu, içinde geçen kelimeleri '
            'öğrendiğinde açılır. İşaretli olanları zaten biliyorsun; '
            'kalan $remaining kelimeyi öğren:',
        extra: UnitWordChips(
          wordIds: step.wordIds,
          learnedIds: step.learnedWordIds,
          alignment: WrapAlignment.center,
        ),
        primaryLabel: 'Kelimeleri öğren',
        onPrimary: () =>
            context.go('/learn?unitId=${Uri.encodeComponent(step.id)}'),
        secondaryLabel: 'Öğrenme yoluna dön',
        onSecondary: () => context.go('/dialogues'),
      );
    }
    return _MessageView(
      icon: Icons.lock_outline_rounded,
      accent: AppTheme.accentDark,
      title: 'Bu diyalog henüz kilitli',
      message: step == null
          ? 'Bu diyalog şu anki seviyenin ilerisinde. Öğrenme yolundaki '
              'sıradaki durakla devam et.'
          : 'Önce öğrenme yolundaki önceki durağı tamamla. Sıradaki adımın '
              'öğrenme yolunda işaretli.',
      primaryLabel: 'Sıradaki adımı gör',
      onPrimary: () => context.go('/dialogues'),
    );
  }
}

// ── Intro ───────────────────────────────────────────────────────────────────

class _IntroView extends ConsumerWidget {
  const _IntroView({
    required this.dialogue,
    required this.step,
    required this.onStart,
  });

  final Dialogue dialogue;
  final LearningUnitStep? step;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title =
        dialogue.titleTr.isNotEmpty ? dialogue.titleTr : dialogue.titleEn;
    final wordIds = step?.wordIds ?? dialogue.linkedWordIds;
    final hasSpeaking = _practiceLines(dialogue.lines).isNotEmpty;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                decoration:
                    context.heroDecoration(radius: AppTheme.radiusLg + 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      _HeroChip(label: dialogue.level),
                      if ((dialogue.category ?? '').isNotEmpty)
                        _HeroChip(label: dialogue.category!),
                      if (dialogue.isCompleted)
                        const _HeroChip(
                            label: 'Tamamlandı',
                            icon: Icons.check_circle_rounded),
                    ]),
                    const SizedBox(height: 14),
                    Text(title,
                        style: TextStyle(
                            color: context.heroFg,
                            fontSize: 26,
                            height: 1.12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.4)),
                    if (dialogue.titleTr.isNotEmpty &&
                        dialogue.titleEn.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(dialogue.titleEn,
                          style: TextStyle(
                              color: context.heroFgSoft,
                              fontSize: 14,
                              fontWeight: FontWeight.w600)),
                    ],
                    if (dialogue.scenario.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.accent.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.flag_rounded,
                                size: 18, color: context.heroAccent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Görevin: ${dialogue.scenario}',
                                style: TextStyle(
                                    color: context.heroFg,
                                    fontSize: 14,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const _SectionLabel('NASIL İLERLER?'),
              const SizedBox(height: 10),
              // The three steps side by side: the intro fits on one screen.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Expanded(
                      child: _HowToTile(
                          number: 1,
                          icon: Icons.headphones_rounded,
                          title: 'Dinle',
                          body: 'Repliğe dokun, Türkçesini gör.'),
                    ),
                    if (hasSpeaking) ...[
                      const SizedBox(width: 8),
                      const Expanded(
                        child: _HowToTile(
                            number: 2,
                            icon: Icons.mic_none_rounded,
                            title: 'Sesli söyle',
                            body: 'Telaffuzun kelime kelime ölçülür.'),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HowToTile(
                          number: hasSpeaking ? 3 : 2,
                          icon: Icons.lock_open_rounded,
                          title: 'Kilidi aç',
                          body: step == null
                              ? 'İlerlemen kaydedilir.'
                              : 'Sonraki durak açılır.'),
                    ),
                  ],
                ),
              ),
              if (wordIds.isNotEmpty) ...[
                const SizedBox(height: 18),
                const _SectionLabel('BU DİYALOGDAKİ KELİMELER'),
                const SizedBox(height: 10),
                UnitWordChips(
                  wordIds: wordIds,
                  learnedIds: step?.learnedWordIds ?? const {},
                ),
              ],
            ],
          ),
        ),
        _BottomAction(
          label: dialogue.isCompleted ? 'Tekrar oyna' : 'Diyaloğu başlat',
          icon: Icons.play_arrow_rounded,
          onPressed: onStart,
        ),
      ],
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppTheme.accent.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: context.heroAccent),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: TextStyle(
                  color: context.heroFg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ]),
      );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(
          color: context.appOnSurfaceMuted,
          fontSize: 11,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w800));
}

class _HowToTile extends StatelessWidget {
  const _HowToTile({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
  });

  final int number;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(11, 11, 11, 12),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: context.appOutline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 18, color: context.heroAccent),
              const Spacer(),
              Text('$number',
                  style: AppTheme.display(
                      color: context.heroAccent.withValues(alpha: .55),
                      fontSize: 16)),
            ]),
            const SizedBox(height: 8),
            Text(title,
                style: TextStyle(
                    color: context.appOnSurface,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(body,
                style: TextStyle(
                    color: context.appOnSurfaceVariant,
                    fontSize: 11.5,
                    height: 1.3)),
          ],
        ),
      );
}

// ── Conversation ────────────────────────────────────────────────────────────

/// The learner's own lines go on the right, like a chat app.
bool _isLearnerSpeaker(String speaker, List<DialogueLine> lines) {
  const learner = {'you', 'sen', 'me', 'ben'};
  final hasLearner =
      lines.any((l) => learner.contains(l.speaker.trim().toLowerCase()));
  if (hasLearner) return learner.contains(speaker.trim().toLowerCase());
  final speakers = <String>[];
  for (final line in lines) {
    if (!speakers.contains(line.speaker)) speakers.add(line.speaker);
  }
  return speakers.length > 1 && speaker == speakers[1];
}

String _speakerLabel(String speaker) => switch (speaker.trim().toLowerCase()) {
      'you' || 'me' => 'Sen',
      'staff' => 'Görevli',
      'driver' => 'Şoför',
      'waiter' => 'Garson',
      'doctor' => 'Doktor',
      'pharmacist' => 'Eczacı',
      'receptionist' => 'Resepsiyon',
      'cashier' => 'Kasiyer',
      _ => speaker,
    };

/// The sentences worth saying out loud: the learner's own lines, at most 3.
List<DialogueLine> _practiceLines(List<DialogueLine> lines) {
  final own = [
    for (final line in lines)
      if (_isLearnerSpeaker(line.speaker, lines) &&
          line.textEn.trim().isNotEmpty)
        line,
  ];
  return (own.isNotEmpty
          ? own
          : lines.where((line) => line.textEn.trim().isNotEmpty))
      .take(3)
      .toList();
}

class _ConversationView extends StatelessWidget {
  const _ConversationView({
    required this.dialogue,
    required this.shownLines,
    required this.translated,
    required this.controller,
    required this.busy,
    required this.selectedWord,
    required this.wordMeaning,
    required this.lookingUpWord,
    required this.onSelectWord,
    required this.onDismissWord,
    required this.onToggleTranslation,
    required this.onSpeak,
    required this.onNext,
  });

  final Dialogue dialogue;
  final int shownLines;
  final Set<int> translated;
  final ScrollController controller;
  final bool busy;
  final ({int lineIndex, int tokenIndex, String word})? selectedWord;
  final DialogueWordMeaning? wordMeaning;
  final bool lookingUpWord;
  final void Function(int lineIndex, int tokenIndex, String word) onSelectWord;
  final VoidCallback onDismissWord;
  final ValueChanged<int> onToggleTranslation;
  final ValueChanged<String> onSpeak;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final lines = dialogue.lines;
    final isLast = shownLines >= lines.length;
    final current = lines[(shownLines - 1).clamp(0, lines.length - 1)];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
          child: Row(children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: shownLines / lines.length,
                  minHeight: 6,
                  backgroundColor: context.appOutline,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('$shownLines / ${lines.length}',
                style: TextStyle(
                    color: context.appOnSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w800)),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            itemCount: shownLines + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.touch_app_rounded,
                          size: 15, color: context.appOnSurfaceMuted),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Kelimeye dokun: anlamını gör ve dinle',
                          style: TextStyle(
                              color: context.appOnSurfaceMuted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                );
              }
              final lineIndex = index - 1;
              final line = lines[lineIndex];
              return _ChatBubble(
                key: ValueKey(lineIndex),
                line: line,
                mine: _isLearnerSpeaker(line.speaker, lines),
                active: lineIndex == shownLines - 1,
                showTranslation: translated.contains(lineIndex),
                selectedTokenIndex: selectedWord?.lineIndex == lineIndex
                    ? selectedWord!.tokenIndex
                    : null,
                onTapWord: (tokenIndex, word) =>
                    onSelectWord(lineIndex, tokenIndex, word),
                onTap: () => onToggleTranslation(lineIndex),
                onSpeak: () => onSpeak(line.textEn),
              );
            },
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: selectedWord == null
              ? const SizedBox.shrink()
              : _WordMeaningCard(
                  tappedWord: selectedWord!.word,
                  meaning: wordMeaning,
                  loading: lookingUpWord,
                  onSpeak: () =>
                      onSpeak(wordMeaning?.word ?? selectedWord!.word),
                  onClose: onDismissWord,
                ),
        ),
        _BottomAction(
          busy: busy,
          leading: IconButton.filledTonal(
            tooltip: 'Tekrar dinle',
            iconSize: 24,
            style: IconButton.styleFrom(
              fixedSize: const Size(54, 54),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => onSpeak(current.textEn),
            icon: const Icon(Icons.volume_up_rounded),
          ),
          label: !isLast
              ? 'Devam'
              : _practiceLines(lines).isNotEmpty
                  ? 'Sesli tekrara geç'
                  : 'Diyaloğu bitir',
          icon: !isLast
              ? Icons.arrow_forward_rounded
              : _practiceLines(lines).isNotEmpty
                  ? Icons.mic_rounded
                  : Icons.check_rounded,
          onPressed: onNext,
        ),
      ],
    );
  }
}

class _WordMeaningCard extends StatelessWidget {
  const _WordMeaningCard({
    required this.tappedWord,
    required this.meaning,
    required this.loading,
    required this.onSpeak,
    required this.onClose,
  });

  final String tappedWord;
  final DialogueWordMeaning? meaning;
  final bool loading;
  final VoidCallback onSpeak;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final accent = context.heroAccent;
    final title = meaning?.word ?? tappedWord;
    final metaParts = <String>[
      if (meaning?.level != null && meaning!.level!.isNotEmpty) meaning!.level!,
      if (meaning?.partOfSpeech != null && meaning!.partOfSpeech!.isNotEmpty)
        meaning!.partOfSpeech!,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Container(
        decoration: context.heroDecoration(radius: 20),
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.display(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.heroFg,
                          ),
                        ),
                      ),
                      if (meaning?.pronunciation?.isNotEmpty ?? false) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            meaning!.pronunciation!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.heroFgSoft,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                      if (metaParts.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.accent.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            metaParts.join(' · '),
                            style: AppTheme.font(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (loading)
                    Row(
                      children: [
                        SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Anlam aranıyor…',
                          style: TextStyle(
                            color: context.heroFgSoft,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      meaning?.meaningTr ??
                          'Bu kelime sözlükte bulunamadı.',
                      style: AppTheme.font(
                        color: meaning != null
                            ? context.heroFg
                            : context.heroFgSoft,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Kelimeyi dinle',
              onPressed: onSpeak,
              icon: Icon(Icons.volume_up_rounded, color: accent, size: 21),
            ),
            IconButton(
              tooltip: 'Kapat',
              onPressed: onClose,
              icon: Icon(Icons.close_rounded,
                  color: context.heroFgSoft, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatefulWidget {
  const _ChatBubble({
    super.key,
    required this.line,
    required this.mine,
    required this.active,
    required this.showTranslation,
    required this.selectedTokenIndex,
    required this.onTapWord,
    required this.onTap,
    required this.onSpeak,
  });

  final DialogueLine line;
  final bool mine;
  final bool active;
  final bool showTranslation;
  final int? selectedTokenIndex;
  final void Function(int tokenIndex, String word) onTapWord;
  final VoidCallback onTap;
  final VoidCallback onSpeak;

  @override
  State<_ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<_ChatBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..forward();

  late List<DialogueTextToken> _tokens;
  final Map<int, TapGestureRecognizer> _recognizers = {};

  @override
  void initState() {
    super.initState();
    _rebuildTokens();
  }

  @override
  void didUpdateWidget(covariant _ChatBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.line.textEn != widget.line.textEn) {
      _rebuildTokens();
    }
  }

  void _rebuildTokens() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    _recognizers.clear();
    _tokens = tokenizeDialogueText(widget.line.textEn);
    for (var i = 0; i < _tokens.length; i++) {
      final token = _tokens[i];
      if (!token.isWord) continue;
      _recognizers[i] = TapGestureRecognizer()
        ..onTap = () => widget.onTapWord(i, token.core);
    }
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mine = widget.mine;
    final primary = Theme.of(context).colorScheme.primary;
    final accent = mine ? primary : AppTheme.accentDark;
    final bubbleColor = mine
        ? primary.withValues(alpha: context.isDarkMode ? .28 : .1)
        : context.appSurface;
    final animation =
        CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic);
    final bubble = Material(
      color: bubbleColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(mine ? 18 : 4),
          bottomRight: Radius.circular(mine ? 4 : 18),
        ),
        side: BorderSide(
          color: widget.active
              ? accent.withValues(alpha: .55)
              : context.appOutline,
          width: widget.active ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(_speakerLabel(widget.line.speaker),
                      style: TextStyle(
                          color: accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
                ),
                InkResponse(
                  onTap: widget.onTap,
                  radius: 18,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      Icons.translate_rounded,
                      size: 17,
                      color: widget.showTranslation
                          ? accent
                          : context.appOnSurfaceMuted,
                    ),
                  ),
                ),
                InkResponse(
                  onTap: widget.onSpeak,
                  radius: 20,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.volume_up_rounded,
                        size: 19, color: context.appOnSurfaceMuted),
                  ),
                ),
              ]),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text.rich(
                  TextSpan(
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 17,
                        height: 1.45,
                        fontWeight: FontWeight.w600),
                    children: [
                      for (var i = 0; i < _tokens.length; i++) ...[
                        if (_tokens[i].leading.isNotEmpty)
                          TextSpan(text: _tokens[i].leading),
                        if (_tokens[i].isWord)
                          TextSpan(
                            text: _tokens[i].core,
                            recognizer: _recognizers[i],
                            style: widget.selectedTokenIndex == i
                                ? TextStyle(
                                    backgroundColor: AppTheme.accent.withValues(
                                        alpha: context.isDarkMode ? .28 : .24),
                                    color: context.isDarkMode
                                        ? AppTheme.primaryOnDark
                                        : AppTheme.onGold,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppTheme.accent,
                                    decorationThickness: 1.8,
                                  )
                                : null,
                          ),
                        if (_tokens[i].trailing.isNotEmpty)
                          TextSpan(text: _tokens[i].trailing),
                      ],
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.topLeft,
                child: widget.showTranslation
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8, right: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Divider(height: 1, color: context.appOutline),
                            const SizedBox(height: 8),
                            Text(widget.line.textTr,
                                style: TextStyle(
                                    color: context.appOnSurfaceVariant,
                                    fontSize: 14,
                                    height: 1.4)),
                            if ((widget.line.usageNote ?? '').isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('💡 ${widget.line.usageNote}',
                                  style: TextStyle(
                                      color: context.appOnSurfaceMuted,
                                      fontSize: 12,
                                      height: 1.35)),
                            ],
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(mine ? .06 : -.06, .1),
          end: Offset.zero,
        ).animate(animation),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment:
                mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!mine) ...[
                _Avatar(speaker: widget.line.speaker, color: accent),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: bubble,
                ),
              ),
              if (mine) ...[
                const SizedBox(width: 8),
                _Avatar(speaker: widget.line.speaker, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.speaker, required this.color});

  final String speaker;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final label = _speakerLabel(speaker);
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: .14),
      ),
      child: Text(
        label.isEmpty ? '?' : label.characters.first.toUpperCase(),
        style:
            TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800),
      ),
    );
  }
}

// ── Result ──────────────────────────────────────────────────────────────────

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.dialogue,
    required this.speechScores,
    required this.firstTime,
    required this.inPath,
    required this.next,
    required this.onReplay,
  });

  final Dialogue dialogue;
  final List<double?> speechScores;
  final bool firstTime;
  final bool inPath;
  final LearningUnitStep? next;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    final total = speechScores.length;
    final tried = speechScores.whereType<double>().length;
    final good = speechScores.whereType<double>().where((v) => v >= .7).length;
    final next = this.next;
    final String nextLabel;
    final VoidCallback onNext;
    String? nextDescription;
    final restUntilTomorrow = next != null && next.waitsForTomorrow;
    if (restUntilTomorrow) {
      nextLabel = 'Öğrenme yoluna dön';
      nextDescription = 'Bugünlük bitti! Günde bir yeni durak açılıyor. '
          '“${next.displayTitle}” yarın seni bekliyor.';
      onNext = () => context.go('/learn');
    } else if (next != null && next.canStudyWords) {
      nextLabel = 'Sıradaki kelimeleri öğren';
      nextDescription = '“${next.displayTitle}” diyaloğunu açmak için '
          '${next.unlearnedWordIds.length} yeni kelime öğren.';
      onNext =
          () => context.go('/learn?unitId=${Uri.encodeComponent(next.id)}');
    } else if (next != null &&
        next.dialogueUnlocked &&
        !next.dialogueCompleted) {
      nextLabel = 'Sıradaki diyaloğa geç';
      nextDescription = '“${next.displayTitle}” seni bekliyor.';
      onNext = () => context.pushReplacement(
          '/dialogues/${Uri.encodeComponent(next.dialogueId)}');
    } else {
      nextLabel = 'Öğrenme yoluna dön';
      nextDescription = inPath && next == null
          ? 'Bu seviyedeki tüm durakları bitirdin. Harika iş!'
          : null;
      onNext = () => context.go('/dialogues');
    }
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
            children: [
              Center(
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.goldGradient,
                    ),
                    boxShadow: AppTheme.goldShadow,
                  ),
                  child: const Icon(Icons.emoji_events_rounded,
                      size: 46, color: AppTheme.onGold),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                firstTime ? 'Diyalog tamamlandı!' : 'Tekrar tamamlandı!',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: context.appOnSurface,
                    fontSize: 24,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                dialogue.titleTr.isNotEmpty
                    ? dialogue.titleTr
                    : dialogue.titleEn,
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: context.appOnSurfaceVariant, fontSize: 15),
              ),
              if (total > 0) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.appSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: context.appOutline),
                  ),
                  child: Row(children: [
                    Icon(Icons.mic_rounded,
                        color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Sesli tekrar',
                          style: TextStyle(
                              color: context.appOnSurface,
                              fontWeight: FontWeight.w700)),
                    ),
                    Text(tried == 0 ? 'Atlandı' : '$good / $total cümle doğru',
                        style: TextStyle(
                            color: tried > 0 && good == total
                                ? AppTheme.teal
                                : AppTheme.accentDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.teal.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(children: [
                  const Icon(Icons.cloud_done_rounded, color: AppTheme.teal),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      inPath && firstTime && !restUntilTomorrow
                          ? 'İlerlemen kaydedildi ve sıradaki durak açıldı.'
                          : 'İlerlemen kaydedildi.',
                      style: TextStyle(
                          color: context.appOnSurface,
                          fontWeight: FontWeight.w600,
                          height: 1.35),
                    ),
                  ),
                ]),
              ),
              if (nextDescription != null) ...[
                const SizedBox(height: 22),
                const _SectionLabel('SIRADAKİ ADIM'),
                const SizedBox(height: 8),
                Text(nextDescription,
                    style: TextStyle(
                        color: context.appOnSurface,
                        fontSize: 15,
                        height: 1.45,
                        fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 18),
              Center(
                child: TextButton.icon(
                  onPressed: onReplay,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Bu diyaloğu tekrar oyna'),
                ),
              ),
              if (nextLabel != 'Öğrenme yoluna dön')
                Center(
                  child: TextButton(
                    onPressed: () => context.go('/dialogues'),
                    child: const Text('Öğrenme yoluna dön'),
                  ),
                ),
            ],
          ),
        ),
        _BottomAction(
          label: nextLabel,
          icon: Icons.arrow_forward_rounded,
          onPressed: onNext,
        ),
      ],
    );
  }
}
