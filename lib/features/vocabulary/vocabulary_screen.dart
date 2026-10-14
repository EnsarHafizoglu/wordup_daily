import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/models/vocabulary_word.dart';

class VocabularyScreen extends ConsumerStatefulWidget {
  const VocabularyScreen({super.key});

  @override
  ConsumerState<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends ConsumerState<VocabularyScreen> {
  final _searchController = TextEditingController();
  List<WordCategory> _categories = [];
  List<VocabularyWord> _words = [];
  String? _categoryId;
  bool _favoritesOnly = false;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadWords() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final repository = ref.read(vocabularyRepositoryProvider);
      final categories = await repository.getCategories();
      final words = await repository.getWords(
        search: _searchController.text,
        categoryId: _categoryId,
        favoritesOnly: _favoritesOnly,
      );
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _words = words;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Kelimeler yüklenemedi. Yeniden deneyebilirsin.';
      });
    }
  }

  Future<void> _toggleFavorite(VocabularyWord word) async {
    try {
      await ref
          .read(vocabularyRepositoryProvider)
          .setFavorite(word.id, !word.isFavorite);
      await _loadWords();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Favori durumu kaydedilemedi.')),
      );
    }
  }

  void _showDetails(VocabularyWord word) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(word.word,
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(word.meaningTr,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              Text(
                  '${word.partOfSpeech} · ${word.level} · ${word.categoryName}'),
              if (word.pronunciation?.isNotEmpty ?? false) ...[
                const SizedBox(height: 8),
                Text(word.pronunciation!),
              ],
              const SizedBox(height: 20),
              Text(word.exampleEn,
                  style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 6),
              Text(word.exampleTr),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton.filledTonal(
                  tooltip: word.isFavorite
                      ? 'Favorilerden çıkar'
                      : 'Favorilere ekle',
                  onPressed: () {
                    Navigator.pop(context);
                    _toggleFavorite(word);
                  },
                  icon: Icon(
                    word.isFavorite ? Icons.favorite : Icons.favorite_border,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelimeler'),
        actions: [
          IconButton(
            tooltip:
                _favoritesOnly ? 'Tüm kelimeleri göster' : 'Favorileri göster',
            onPressed: () {
              setState(() => _favoritesOnly = !_favoritesOnly);
              _loadWords();
            },
            icon: Icon(
              _favoritesOnly ? Icons.favorite : Icons.favorite_border,
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: (_) => _loadWords(),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'İngilizce veya Türkçe ara',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _categoryId ?? '',
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Tüm kategoriler'),
                          ),
                          ..._categories.map(
                            (category) => DropdownMenuItem(
                              value: category.id,
                              child: Text(
                                category.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _categoryId =
                              value?.isEmpty ?? true ? null : value);
                          _loadWords();
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('${_words.length} kelime'),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadWords,
              icon: const Icon(Icons.refresh),
              label: const Text('Yeniden dene'),
            ),
          ],
        ),
      );
    }
    if (_words.isEmpty) {
      return Center(
        child: Text(
          _favoritesOnly
              ? 'Henüz favori kelimen yok.'
              : _searchController.text.isEmpty
                  ? 'Bu kategoride kelime bulunmuyor.'
                  : 'Aramana uygun kelime bulunamadı.',
          textAlign: TextAlign.center,
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: _words.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final word = _words[index];
        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          title: Text(
            word.word,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text('${word.meaningTr} · ${word.partOfSpeech}'),
          leading: CircleAvatar(
            child: Text(word.level, style: const TextStyle(fontSize: 12)),
          ),
          trailing: IconButton(
            tooltip: word.isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
            onPressed: () => _toggleFavorite(word),
            icon: Icon(
              word.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: word.isFavorite ? Colors.redAccent : null,
            ),
          ),
          onTap: () => _showDetails(word),
        );
      },
    );
  }
}
