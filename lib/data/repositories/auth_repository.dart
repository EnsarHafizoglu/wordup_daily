// lib/data/repositories/auth_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/display_name.dart';
import '../../core/utils/username.dart';
import '../../core/services/social_sign_in.dart';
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

  /// Hesabı ve sunucudaki tüm verisini kalıcı olarak siler, ardından oturumu
  /// kapatır.
  Future<void> deleteAccount() async {
    await _client.rpc<void>('delete_my_account');
    await SocialSignIn.signOut();
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Kullanıcı silindiği için sunucu oturumu zaten geçersiz.
    }
  }

  // Çıkış Yap
  Future<void> signOut() async {
    await SocialSignIn.signOut();
    await _client.auth.signOut();
  }

  // ── Google / Apple ile hesap koruma ──────────────────────────────────────

  /// Tarayıcı ile giriş/bağlama sonrası uygulamaya dönüş adresi.
  static const oauthRedirect = 'wordupdaily:///login-callback';

  /// Hesaba bağlı Google/Apple kimlikleri.
  List<SocialProvider> get linkedProviders => [
        for (final identity
            in currentUser?.identities ?? const <UserIdentity>[])
          if (SocialProviderX.fromName(identity.provider) case final p?) p,
      ];

  /// Bağlı hesabın e-posta adresi (gösterim için).
  String? get linkedEmail {
    final email = currentUser?.email;
    return email == null || email.isEmpty ? null : email;
  }

  /// Google/Apple ile devam eder.
  ///
  /// Oturumdaki kullanıcı anonimse kimlik bu hesaba **bağlanır**: kullanıcı
  /// adı, seri ve ilerleme aynen kalır. Oturum yoksa giriş yapılır; hesap
  /// yoksa yeni hesap açılır.
  Future<SocialAuthResult> continueWith(SocialProvider provider) async {
    if (isAnonymous) return linkProvider(provider);
    if (!SocialSignIn.supportsNative(provider)) {
      // Yerel pencere yoksa tarayıcıda devam edilir; sonuç uygulamaya
      // dönüşte oturum olayıyla gelir.
      await _client.auth
          .signInWithOAuth(provider.oauth, redirectTo: oauthRedirect);
      return const SocialAuthResult(SocialAuthOutcome.browserOpened);
    }

    final credential = await SocialSignIn.obtain(provider);
    if (credential == null) {
      return const SocialAuthResult(SocialAuthOutcome.cancelled);
    }
    await signInWithCredential(credential);
    return SocialAuthResult(SocialAuthOutcome.signedIn, credential: credential);
  }

  /// Google/Apple kimliğini oturumdaki hesaba bağlar (anonim ya da kayıtlı).
  /// Böylece aynı kişi iki yolla da aynı hesaba girer, ikinci bir boş hesap
  /// açılmaz.
  Future<SocialAuthResult> linkProvider(SocialProvider provider) async {
    if (!SocialSignIn.supportsNative(provider)) {
      await _client.auth
          .linkIdentity(provider.oauth, redirectTo: oauthRedirect);
      return const SocialAuthResult(SocialAuthOutcome.browserOpened);
    }
    final credential = await SocialSignIn.obtain(provider);
    if (credential == null) {
      return const SocialAuthResult(SocialAuthOutcome.cancelled);
    }
    try {
      await _client.auth.linkIdentityWithIdToken(
        provider: provider.oauth,
        idToken: credential.idToken,
        accessToken: credential.accessToken,
        nonce: credential.nonce,
      );
      return SocialAuthResult(SocialAuthOutcome.linked, credential: credential);
    } on AuthException catch (e) {
      if (isIdentityInUse(e)) {
        return SocialAuthResult(SocialAuthOutcome.identityInUse,
            credential: credential);
      }
      rethrow;
    }
  }

  /// Hesap az önce (bu girişle) mi açıldı? Yanlışlıkla açılan boş hesabı
  /// ayırt etmek için.
  bool get isFreshAccount {
    final created = DateTime.tryParse(currentUser?.createdAt ?? '');
    if (created == null) return false;
    return DateTime.now().toUtc().difference(created.toUtc()) <
        const Duration(minutes: 15);
  }

  /// Yanlışlıkla açılan, henüz kullanıcı adı bile seçilmemiş boş hesabı
  /// siler ve oturumu kapatır.
  Future<void> discardFreshAccount() async {
    if (!isFreshAccount) {
      throw StateError('Yalnızca yeni açılmış boş hesap silinebilir.');
    }
    await deleteAccount();
  }

  /// Kimlik başka bir hesaba bağlıysa o hesaba geçer. Bu cihazdaki anonim
  /// hesabın ilerlemesi geride kalır.
  Future<void> signInWithCredential(SocialCredential credential) =>
      _client.auth.signInWithIdToken(
        provider: credential.provider.oauth,
        idToken: credential.idToken,
        accessToken: credential.accessToken,
        nonce: credential.nonce,
      );

  static bool isIdentityInUse(AuthException e) {
    final code = e.code ?? '';
    final message = e.message.toLowerCase();
    return code == 'identity_already_exists' ||
        message.contains('identity is already linked') ||
        message.contains('already linked to another user');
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

enum SocialAuthOutcome {
  /// Anonim hesap Google/Apple'a bağlandı; her şey aynı hesapta.
  linked,

  /// Google/Apple ile giriş yapıldı (mevcut veya yeni hesap).
  signedIn,

  /// Kullanıcı pencereyi kapattı.
  cancelled,

  /// Tarayıcı açıldı; sonuç uygulamaya dönüşte gelecek.
  browserOpened,

  /// Bu Google/Apple hesabı zaten başka bir Wordrive hesabına bağlı.
  identityInUse,
}

class SocialAuthResult {
  const SocialAuthResult(this.outcome, {this.credential});

  final SocialAuthOutcome outcome;
  final SocialCredential? credential;
}

class UsernameException implements Exception {
  const UsernameException(this.message);

  final String message;

  @override
  String toString() => message;
}
