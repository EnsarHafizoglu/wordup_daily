import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/vocabulary_word.dart';

/// Words looked up by id, keyed by the ids joined with commas.
final wordsByIdsProvider = FutureProvider.autoDispose
    .family<List<VocabularyWord>, String>((ref, joinedIds) async {
  if (joinedIds.isEmpty) return const [];
  final repo = ref.read(vocabularyRepositoryProvider);
  final words = await Future.wait(joinedIds.split(',').map((id) async {
    try {
      return await repo.getWord(id);
    } catch (_) {
      return null;
    }
  }));
  return words.whereType<VocabularyWord>().toList();
});

/// Shows the exact words a dialogue is waiting for, so the learner sees
/// which words unlock it.
class UnitWordChips extends ConsumerWidget {
  const UnitWordChips({
    super.key,
    required this.wordIds,
    this.learnedIds = const {},
    this.alignment = WrapAlignment.start,
  });

  final List<String> wordIds;
  final Set<String> learnedIds;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(wordsByIdsProvider(wordIds.join(','))).valueOrNull;
    if (words == null || words.isEmpty) return const SizedBox.shrink();
    return Wrap(
      alignment: alignment,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final word in words)
          _Chip(word: word, learned: learnedIds.contains(word.id)),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.word, required this.learned});

  final VocabularyWord word;
  final bool learned;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color:
            learned ? AppTheme.teal.withValues(alpha: .1) : context.appSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: learned
                ? AppTheme.teal.withValues(alpha: .4)
                : context.appOutline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(
          learned ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 15,
          color: learned ? AppTheme.teal : context.appOnSurfaceMuted,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: word.word,
                  style: TextStyle(
                      color: context.appOnSurface,
                      fontWeight: FontWeight.w800)),
              TextSpan(
                  text: '  ${word.meaningTr}',
                  style: TextStyle(color: context.appOnSurfaceVariant)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ]),
    );
  }
}
