// lib/data/repositories/auth_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/display_name.dart';
import '../../core/utils/username.dart';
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

  /// Oturumdaki kullanıcı anonim mi (henüz e-posta bağlamamış)?
  bool get isAnonymous => currentUser?.isAnonymous ?? false;

  /// Kayıtsız başlangıç: oturum yoksa anonim kullanıcı açar, ardından
  /// kullanıcı adını profile yazar. Kullanıcı adı alınmışsa oturum açık
  /// kalır; kullanıcı başka bir adla tekrar deneyebilir.
  Future<UserProfile> startWithUsername(
    String username, {
    String? displayName,
  }) async {
    final normalized = Username.normalize(username);
    final error = Username.validate(normalized);
    if (error != null) throw UsernameException(error);

    if (currentUser == null) {
      await _client.auth.signInAnonymously();
    }
    return claimUsername(normalized, displayName: displayName);
  }

  /// Oturumdaki kullanıcının kullanıcı adını kaydeder veya değiştirir.
  Future<UserProfile> claimUsername(
    String username, {
    String? displayName,
  }) async {
    final normalized = Username.normalize(username);
    final error = Username.validate(normalized);
    if (error != null) throw UsernameException(error);
    try {
      final data = await _client.rpc<Map<String, dynamic>>(
        'claim_username',
        params: {
          'p_username': normalized,
          if (displayName != null && displayName.trim().isNotEmpty)
            'p_display_name': DisplayName.normalize(displayName),
        },
      );
      return UserProfile.fromJson(data);
    } on PostgrestException catch (e) {
      if (e.code == '23505' || e.message.contains('username_taken')) {
        throw const UsernameException(
          'Bu kullanıcı adı alınmış. Başka bir tane dene.',
        );
      }
      if (e.code == '22023' || e.message.contains('invalid_username')) {
        throw const UsernameException('Bu kullanıcı adı kurallara uymuyor.');
      }
      rethrow;
    }
  }

  /// Kullanıcı adı başkası tarafından alınmış mı? Ağ hatasında `null` döner
  /// (kontrol yapılamadı); son karar her zaman [claimUsername]'dedir.
  Future<bool?> isUsernameAvailable(String username) async {
    final normalized = Username.normalize(username);
    if (!Username.isValid(normalized)) return false;
    try {
      return await _client.rpc<bool>(
        'is_username_available',
        params: {'p_username': normalized},
      );
    } catch (_) {
      return null;
    }
  }

  /// Anonim hesabı kalıcı yapmanın ilk adımı: e-posta bağlar. Supabase
  /// adrese bir doğrulama bağlantısı gönderir; doğrulanınca hesap anonim
  /// olmaktan çıkar ve aynı kullanıcı kimliği (ve tüm verisi) korunur.
  Future<void> linkEmail(String email) async {
    await _client.auth.updateUser(UserAttributes(email: email.trim()));
  }

  /// E-posta doğrulandıktan sonra şifre belirler.
  Future<void> setPassword(String password) async {
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  /// Sunucudaki güncel kullanıcı bilgisini (ör. e-posta doğrulandı mı) çeker.
  Future<User?> refreshUser() async {
    try {
      await _client.auth.refreshSession();
    } catch (_) {
      // Çevrimdışıyken mevcut oturumla devam et.
    }
    return _client.auth.currentUser;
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

class UsernameException implements Exception {
  const UsernameException(this.message);

  final String message;

  @override
  String toString() => message;
}
