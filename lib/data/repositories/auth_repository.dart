// lib/data/repositories/auth_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';

class AuthRepository {
  final SupabaseClient _client;

  AuthRepository(this._client);

  // Mevcut oturumu döner (null = giriş yapılmamış)
  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;
  bool get isAuthenticated => currentUser != null;

  // Auth durum değişikliklerini izle
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // E-posta + Şifre ile Kayıt
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    return _client.auth.signUp(
      email: email,
      password: password,
      data: displayName != null ? {'full_name': displayName} : null,
    );
  }

  // E-posta + Şifre ile Giriş
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  // Şifre Sıfırlama E-postası Gönder
  Future<void> sendPasswordResetEmail(String email) async {
    await _client.auth.resetPasswordForEmail(email);
  }

  // Çıkış Yap
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  // Kullanıcı profilini getir
  Future<UserProfile?> fetchProfile(String userId) async {
    final data =
        await _client.from('profiles').select().eq('id', userId).maybeSingle();

    if (data == null) return null;
    return UserProfile.fromJson(data);
  }

  // Kullanıcı profilini güncelle
  Future<UserProfile> updateProfile({
    required String userId,
    String? displayName,
    String? level,
    int? dailyGoal,
  }) async {
    final updates = <String, dynamic>{
      if (displayName != null) 'display_name': displayName,
      if (level != null) 'level': level,
      if (dailyGoal != null) 'daily_goal': dailyGoal,
    };

    final data = await _client
        .from('profiles')
        .update(updates)
        .eq('id', userId)
        .select()
        .maybeSingle();

    final profileRow = data ??
        await _client
            .from('profiles')
            .upsert(
              {'id': userId, ...updates},
              onConflict: 'id',
            )
            .select()
            .single();

    if (displayName != null) {
      try {
        await _client.auth.updateUser(
          UserAttributes(data: {'full_name': displayName, 'name': displayName}),
        );
      } catch (_) {
        // The profile row is the app's source of truth; metadata is a fallback.
      }
    }

    return UserProfile.fromJson(profileRow);
  }
}
