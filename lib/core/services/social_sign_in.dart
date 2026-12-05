import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Hesap koruma için desteklenen sağlayıcılar.
enum SocialProvider { google, apple }

extension SocialProviderX on SocialProvider {
  OAuthProvider get oauth => switch (this) {
        SocialProvider.google => OAuthProvider.google,
        SocialProvider.apple => OAuthProvider.apple,
      };

  String get label => switch (this) {
        SocialProvider.google => 'Google',
        SocialProvider.apple => 'Apple',
      };

  static SocialProvider? fromName(String? name) => switch (name) {
        'google' => SocialProvider.google,
        'apple' => SocialProvider.apple,
        _ => null,
      };
}

/// Telefonun kendi giriş penceresinden alınan kimlik bilgisi.
class SocialCredential {
  const SocialCredential({
    required this.provider,
    required this.idToken,
    this.accessToken,
    this.nonce,
    this.fullName,
  });

  final SocialProvider provider;
  final String idToken;
  final String? accessToken;

  /// Apple için Supabase'e giden ham nonce.
  final String? nonce;

  /// Sağlayıcının verdiği ad (varsa kullanıcı adı önerisi için).
  final String? fullName;
}

/// Google ve Apple'ın yerel giriş pencerelerini açar.
///
/// Yerel giriş için gereken istemci kimlikleri `.env` dosyasından okunur
/// (GOOGLE_WEB_CLIENT_ID, GOOGLE_IOS_CLIENT_ID). Ayarlanmamışsa
/// [supportsNative] false döner ve uygulama tarayıcı akışına düşer.
class SocialSignIn {
  SocialSignIn._();

  static String? _env(String key) {
    if (!dotenv.isInitialized) return null;
    final value = dotenv.env[key]?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  static bool get _isIOS => !kIsWeb && Platform.isIOS;
  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  /// Bu cihazda yerel (uygulama içi) giriş penceresi kullanılabilir mi?
  static bool supportsNative(SocialProvider provider) => switch (provider) {
        SocialProvider.google => _isAndroid
            ? _env('GOOGLE_WEB_CLIENT_ID') != null
            : _isIOS && _env('GOOGLE_IOS_CLIENT_ID') != null,
        SocialProvider.apple => _isIOS,
      };

  static bool _googleReady = false;

  /// Kullanıcı vazgeçerse `null` döner.
  static Future<SocialCredential?> obtain(SocialProvider provider) =>
      switch (provider) {
        SocialProvider.google => _google(),
        SocialProvider.apple => _apple(),
      };

  static Future<SocialCredential?> _google() async {
    final signIn = GoogleSignIn.instance;
    if (!_googleReady) {
      await signIn.initialize(
        clientId: _isIOS ? _env('GOOGLE_IOS_CLIENT_ID') : null,
        serverClientId: _env('GOOGLE_WEB_CLIENT_ID'),
      );
      _googleReady = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await signIn.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException('Google kimlik bilgisi alınamadı.');
    }
    String? accessToken;
    try {
      // Ek izin penceresi açmadan, varsa erişim belirtecini de al.
      accessToken = (await account.authorizationClient
              .authorizationForScopes(const ['email', 'profile']))
          ?.accessToken;
    } catch (_) {}
    return SocialCredential(
      provider: SocialProvider.google,
      idToken: idToken,
      accessToken: accessToken,
      fullName: account.displayName,
    );
  }

  static Future<SocialCredential?> _apple() async {
    final rawNonce = _randomNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
    final AuthorizationCredentialAppleID credential;
    try {
      credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
    final idToken = credential.identityToken;
    if (idToken == null) {
      throw const AuthException('Apple kimlik bilgisi alınamadı.');
    }
    final name = [credential.givenName, credential.familyName]
        .whereType<String>()
        .where((part) => part.trim().isNotEmpty)
        .join(' ');
    return SocialCredential(
      provider: SocialProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
      fullName: name.isEmpty ? null : name,
    );
  }

  static String _randomNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)])
        .join();
  }

  /// Çıkışta Google oturumunu da kapatır (bir sonraki girişte hesap seçilsin).
  static Future<void> signOut() async {
    if (!_googleReady) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
