// lib/features/vocabulary/vocabulary_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../core/utils/english_speech.dart';
import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/vocabulary_word.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Four learning groups with a shared search filter.
// ─────────────────────────────────────────────────────────────────────────────

final _vocabFilterProvider = StateProvider.autoDispose
    .family<_VocabFilter, String>((ref, initialGroup) => _VocabFilter(
          group: const {'daily', 'review', 'learned', 'new'}
                  .contains(initialGroup)
              ? initialGroup
              : 'daily',
        ));

class _VocabFilter {
  final String group;
  final String search;

  const _VocabFilter({
    this.group = 'daily',
    this.search = '',
  });

  _VocabFilter copyWith({
    String? group,
    String? search,
  }) {
    return _VocabFilter(
      group: group ?? this.group,
      search: search ?? this.search,
    );
  }
}

final _wordListProvider = FutureProvider.autoDispose
    .family<List<VocabularyWord>, String>((ref, initialGroup) async {
  final filter = ref.watch(_vocabFilterProvider(initialGroup));
  final repo = ref.watch(vocabularyRepositoryProvider);
  return repo.getWordsForGroup(filter.group, search: filter.search);
});

// ─────────────────────────────────────────────────────────────────────────────
// TTS singleton
// ─────────────────────────────────────────────────────────────────────────────

final _ttsProvider = Provider<FlutterTts>((ref) {
  final tts = FlutterTts();
  tts.setLanguage('en-US');
  tts.setSpeechRate(0.45);
  tts.setVolume(1.0);
  ref.onDispose(tts.stop);
  return tts;
});

// ─────────────────────────────────────────────────────────────────────────────
// CEFR Meta
// ─────────────────────────────────────────────────────────────────────────────

const _cefrMeta = {
  'A1': (color: AppTheme.levelA1, label: 'Başlangıç', emoji: '🌱'),
  'A2': (color: AppTheme.levelA2, label: 'Temel', emoji: '🌿'),
  'B1': (color: AppTheme.levelB1, label: 'Orta', emoji: '🌳'),
  'B2': (color: AppTheme.levelB2, label: 'Orta-Üstü', emoji: '🦅'),
  'C1': (color: AppTheme.levelC1, label: 'İleri', emoji: '🚀'),
  'C2': (color: AppTheme.levelC2, label: 'Uzman', emoji: '👑'),
};

Color _levelColor(String level) => _cefrMeta[level]?.color ?? AppTheme.primary;

// ─────────────────────────────────────────────────────────────────────────────
// Main Screen
// ─────────────────────────────────────────────────────────────────────────────

class VocabularyScreen extends ConsumerStatefulWidget {
  const VocabularyScreen({super.key, this.initialGroup = 'daily'});

  final String initialGroup;

  @override
  ConsumerState<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends ConsumerState<VocabularyScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleFavorite(VocabularyWord word) async {
    try {
      await ref
          .read(vocabularyRepositoryProvider)
          .setFavorite(word.id, !word.isFavorite);
      ref.invalidate(_wordListProvider(widget.initialGroup));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Favori kaydedilemedi. İnternet bağlantını kontrol et.'),
        ),
      );
    }
  }

  void _showDetails(VocabularyWord word) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _WordDetailSheet(
        word: word,
        onToggleFavorite: () {
          Navigator.pop(ctx);
          _toggleFavorite(word);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(_vocabFilterProvider(widget.initialGroup));
    final wordsAsync = ref.watch(_wordListProvider(widget.initialGroup));
    final groupTitle = switch (filter.group) {
      'daily' => 'Bugünkü kelimeler',
      'review' => 'Tekrar edilecekler',
      'learned' => 'Öğrenilen kelimeler',
      'new' => 'Yeni kelimeler',
      _ => 'Kelime sözlüğü',
    };

    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      appBar: AppBar(title: Text(groupTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => ref
                  .read(_vocabFilterProvider(widget.initialGroup).notifier)
                  .update((state) => state.copyWith(search: value)),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                hintText: 'İngilizce veya Türkçe ara…',
                suffixIcon: filter.search.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(_vocabFilterProvider(widget.initialGroup)
                                  .notifier)
                              .update(
                                (state) => state.copyWith(search: ''),
                              );
                        },
                      ),
                isDense: true,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                _GroupChip(
                  label: 'Bugün',
                  value: 'daily',
                  selected: filter.group == 'daily',
                  onSelected: _selectGroup,
                ),
                _GroupChip(
                  label: 'Tekrar',
                  value: 'review',
                  selected: filter.group == 'review',
                  onSelected: _selectGroup,
                ),
                _GroupChip(
                  label: 'Öğrenilen',
                  value: 'learned',
                  selected: filter.group == 'learned',
                  onSelected: _selectGroup,
                ),
                _GroupChip(
                  label: 'Yeni',
                  value: 'new',
                  selected: filter.group == 'new',
                  onSelected: _selectGroup,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                wordsAsync.valueOrNull == null
                    ? ''
                    : '${wordsAsync.valueOrNull!.length} kelime',
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: wordsAsync.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary)),
              error: (_, __) => _ErrorState(onRetry: () {
                ref.invalidate(_wordListProvider(widget.initialGroup));
              }),
              data: (words) {
                if (words.isEmpty) return _EmptyState(filter: filter);
                return _WordList(
                  words: words,
                  onTap: _showDetails,
                  onToggleFavorite: _toggleFavorite,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _selectGroup(String group) {
    ref
        .read(_vocabFilterProvider(widget.initialGroup).notifier)
        .update((state) => state.copyWith(group: group));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Learning group filter
// ─────────────────────────────────────────────────────────────────────────────

class _GroupChip extends StatelessWidget {
  final String label;
  final String value;
  final bool selected;
  final ValueChanged<String> onSelected;

  const _GroupChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(value),
        selectedColor: AppTheme.primaryLight,
        labelStyle: TextStyle(
          color: selected ? AppTheme.primaryDark : AppTheme.textSecondary,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        side: BorderSide(color: selected ? AppTheme.primary : AppTheme.border),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Word List
// ─────────────────────────────────────────────────────────────────────────────

class _WordList extends StatelessWidget {
  final List<VocabularyWord> words;
  final ValueChanged<VocabularyWord> onTap;
  final ValueChanged<VocabularyWord> onToggleFavorite;

  const _WordList({
    required this.words,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 18),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: words.length,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          indent: 48,
          color: AppTheme.border,
        ),
        itemBuilder: (context, i) {
          final word = words[i];
          return _WordCard(
            word: word,
            index: i,
            onTap: () => onTap(word),
            onToggleFavorite: () => onToggleFavorite(word),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Word Card
// ─────────────────────────────────────────────────────────────────────────────

class _WordCard extends StatelessWidget {
  final VocabularyWord word;
  final int index;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const _WordCard({
    required this.word,
    required this.index,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final color = _levelColor(word.level);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(word.level,
                    style: TextStyle(
                        color: color,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(word.word,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                  color: AppTheme.textPrimary)),
                        ),
                        if (word.pronunciation?.isNotEmpty ?? false) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(word.pronunciation!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(word.meaningTr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 14)),
                    const SizedBox(height: 3),
                    Text(word.partOfSpeech,
                        style: TextStyle(
                            color: color,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  word.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color:
                      word.isFavorite ? AppTheme.primary : AppTheme.textMuted,
                ),
                onPressed: onToggleFavorite,
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: 30 * index))
        .fadeIn(duration: 250.ms)
        .slideX(begin: 0.05, end: 0);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Word Detail Bottom Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _WordDetailSheet extends ConsumerWidget {
  final VocabularyWord word;
  final VoidCallback onToggleFavorite;

  const _WordDetailSheet({
    required this.word,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tts = ref.watch(_ttsProvider);
    final color = _levelColor(word.level);
    final meta = _cefrMeta[word.level];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Seviye banner
          Container(
            margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Text(meta?.emoji ?? '', style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text(
                  '${word.level} · ${meta?.label ?? ''}',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const Spacer(),
                Text(
                  word.categoryName,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kelime + TTS + Favori
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            word.word,
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (word.pronunciation?.isNotEmpty ?? false)
                            Text(
                              word.pronunciation!,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 14,
                              ),
                            ),
                        ],
                      ),
                    ),
                    // TTS butonu
                    IconButton.filled(
                      onPressed: () => speakEnglish(tts, word.word),
                      style: IconButton.styleFrom(
                        backgroundColor: color.withValues(alpha: 0.15),
                        foregroundColor: color,
                      ),
                      icon: const Icon(Icons.volume_up_rounded),
                      tooltip: 'Sesi dinle',
                    ),
                    const SizedBox(width: 6),
                    // Favori butonu
                    IconButton.filled(
                      onPressed: onToggleFavorite,
                      style: IconButton.styleFrom(
                        backgroundColor: word.isFavorite
                            ? AppTheme.primaryLight.withValues(alpha: 0.65)
                            : AppTheme.bgSurface,
                        foregroundColor: word.isFavorite
                            ? AppTheme.primary
                            : AppTheme.textMuted,
                      ),
                      icon: Icon(
                        word.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                      ),
                      tooltip: word.isFavorite
                          ? 'Favorilerden çıkar'
                          : 'Favorilere ekle',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Türkçe anlam
                Text(
                  word.meaningTr,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                // Konuşma türü
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.bgSurface,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    word.partOfSpeech,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // Örnek cümle
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.bgSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.format_quote_rounded,
                              size: 16, color: color),
                          const SizedBox(width: 6),
                          Text(
                            'Örnek Cümle',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: color,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => speakEnglish(tts, word.exampleEn),
                            child: Icon(Icons.volume_up_rounded,
                                size: 16, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        word.exampleEn,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textPrimary,
                          fontStyle: FontStyle.italic,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        word.exampleTr,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty & Error States
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final _VocabFilter filter;

  const _EmptyState({required this.filter});

  @override
  Widget build(BuildContext context) {
    String message;
    String emoji;
    if (filter.search.isNotEmpty) {
      message = '"${filter.search}" için sonuç bulunamadı.';
      emoji = '🔍';
    } else {
      final label = switch (filter.group) {
        'daily' => 'Bugün gösterilen kelime',
        'review' => 'Tekrar bekleyen kelime',
        'learned' => 'Öğrenilen kelime',
        'new' => 'Yeni kelime',
        _ => 'Kelime',
      };
      message = '$label bulunmuyor.';
      emoji = '📭';
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: AppTheme.textSecondary, fontSize: 15, height: 1.5),
          ),
        ],
      ).animate().fadeIn(duration: 400.ms).scale(begin: const Offset(0.9, 0.9)),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('⚠️', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 12),
          const Text(
            'Kelimeler yüklenemedi.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Yeniden Dene'),
          ),
        ],
      ),
    );
  }
}
