// lib/data/repositories/auth_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/display_name.dart';
import '../models/user_profile.dart';

class AuthRepository {
  final SupabaseClient _client;
  final Map<String, Future<UserProfile>> _profileUpdatesInFlight = {};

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
  }) {
    final normalizedName =
        displayName == null ? null : DisplayName.normalize(displayName);
    if (level != null &&
        !{'A1', 'A2', 'B1', 'B2', 'C1', 'C2'}.contains(level)) {
      throw ArgumentError.value(level, 'level', 'Geçersiz İngilizce seviyesi.');
    }
    if (dailyGoal != null && (dailyGoal < 1 || dailyGoal > 100)) {
      throw ArgumentError.value(
        dailyGoal,
        'dailyGoal',
        'Günlük hedef 1 ile 100 arasında olmalı.',
      );
    }
    if (normalizedName == null && level == null && dailyGoal == null) {
      throw ArgumentError('Güncellenecek profil alanı belirtilmedi.');
    }

    final key = '$userId|$normalizedName|$level|$dailyGoal';
    final pending = _profileUpdatesInFlight[key];
    if (pending != null) return pending;

    final operation = _updateProfile(
      userId: userId,
      displayName: normalizedName,
      level: level,
      dailyGoal: dailyGoal,
    );
    _profileUpdatesInFlight[key] = operation;
    return operation.whenComplete(() {
      if (identical(_profileUpdatesInFlight[key], operation)) {
        _profileUpdatesInFlight.remove(key);
      }
    });
  }

  Future<UserProfile> _updateProfile({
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
    final profile =
        data == null ? await fetchProfile(userId) : UserProfile.fromJson(data);
    if (profile == null ||
        (displayName != null && profile.displayName != displayName) ||
        (level != null && profile.level != level) ||
        (dailyGoal != null && profile.dailyGoal != dailyGoal)) {
      throw StateError(
        'Profil güncellenemedi veya güncel değer doğrulanamadı.',
      );
    }
    return profile;
  }
}
