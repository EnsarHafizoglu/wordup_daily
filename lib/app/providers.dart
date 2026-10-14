// lib/app/providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/word_repository.dart';
import '../data/repositories/vocabulary_repository.dart';
import '../data/models/user_profile.dart';
import '../database/database_helper.dart';

// Supabase Client Provider
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

// Repository Providers
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

final wordRepositoryProvider = Provider<WordRepository>((ref) {
  return WordRepository(ref.watch(supabaseClientProvider));
});

final vocabularyRepositoryProvider = Provider<VocabularyRepository>((ref) {
  return VocabularyRepository(DatabaseHelper());
});

// Auth State Provider
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

// Current User Provider
final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.whenOrNull(
    data: (state) => state.session?.user,
  );
});

// User Profile Provider
final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  final authRepo = ref.watch(authRepositoryProvider);
  return authRepo.fetchProfile(user.id);
});

// User Stats Provider
final userStatsProvider = FutureProvider<Map<String, int>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return {'total': 0, 'new': 0, 'learning': 0, 'mastered': 0};

  final wordRepo = ref.watch(wordRepositoryProvider);
  return wordRepo.fetchUserStats(user.id);
});

// Due Words Provider — bugün tekrar edilecek kelimeler
final dueWordsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];

  final wordRepo = ref.watch(wordRepositoryProvider);
  return wordRepo.fetchDueWords(user.id);
});

// Selected CEFR Level Provider (Learning ekranı için)
final selectedLevelProvider = StateProvider<String>((ref) => 'A1');
