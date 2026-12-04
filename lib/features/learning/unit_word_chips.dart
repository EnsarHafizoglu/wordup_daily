import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium.dart';
import '../../data/models/vocabulary_word.dart';

/// Words looked up by id, keyed by the ids joined with commas. Kept for a
/// while after the card closes so the Learn tab opens with its chips ready.
final wordsByIdsProvider = FutureProvider.autoDispose
    .family<List<VocabularyWord>, String>((ref, joinedIds) async {
  ref.cacheFor(const Duration(minutes: 10));
  if (joinedIds.isEmpty) return const [];
  return ref
      .read(vocabularyRepositoryProvider)
      .getWordsByIds(joinedIds.split(','));
});

/// Shows the exact words a dialogue is waiting for, so the learner sees
/// which words unlock it.
///
/// While the words load, shimmering placeholder chips hold their place so
/// the card does not jump; the real chips then fade in.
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
    if (wordIds.isEmpty) return const SizedBox.shrink();
    final async = ref.watch(wordsByIdsProvider(wordIds.join(',')));
    final words = async.valueOrNull;
    final Widget child;
    if (words == null) {
      child = Shimmer(
        key: const ValueKey('loading'),
        child: Wrap(
          alignment: alignment,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < wordIds.length; i++)
              SkeletonBox(
                width: 92.0 + (i * 37 % 5) * 14,
                height: 34,
                radius: 12,
              ),
          ],
        ),
      );
    } else if (words.isEmpty) {
      child = const SizedBox.shrink(key: ValueKey('empty'));
    } else {
      child = Wrap(
        key: const ValueKey('words'),
        alignment: alignment,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final word in words)
            _Chip(word: word, learned: learnedIds.contains(word.id)),
        ],
      );
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topLeft,
          children: [...previous, if (current != null) current],
        ),
        child: child,
      ),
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
