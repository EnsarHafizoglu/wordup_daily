import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_constants.dart';

/// Seri arkadaşı, Dürt ve davet verileri. Tüm yazma işlemleri Supabase'deki
/// güvenli fonksiyonlardan geçer; uygulama tablolara doğrudan yazmaz.
class SocialRepository {
  SocialRepository(this._client);

  final SupabaseClient _client;

  static const _pendingInviteKey = 'pending_invite_code';
  static const _channel = MethodChannel('wordup_daily/social');

  Future<SocialSnapshot> fetch() async {
    final data = await _client.rpc<dynamic>('get_my_social');
    return SocialSnapshot.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Yeni bir istek gönderir. Karşı taraf zaten istemişse eşleşme hemen
  /// başlar ve `true` döner.
  Future<bool> requestBuddy(String username) async {
    try {
      final status = await _client.rpc<dynamic>(
        'request_streak_buddy',
        params: {'p_username': username.trim()},
      );
      return status == 'active' || status == 'already_buddies';
    } on PostgrestException catch (e) {
      throw SocialException(_message(e));
    }
  }

  Future<void> respond(String pairId, {required bool accept}) async {
    await _client.rpc<dynamic>(
      'respond_streak_buddy',
      params: {'p_pair_id': pairId, 'p_accept': accept},
    );
  }

  Future<void> remove(String pairId) async {
    await _client.rpc<dynamic>(
      'remove_streak_buddy',
      params: {'p_pair_id': pairId},
    );
  }

  /// `nudged`, `already_nudged` veya `already_done` döner.
  Future<String> nudge(String pairId) async {
    try {
      final result = await _client.rpc<dynamic>(
        'nudge_streak_buddy',
        params: {'p_pair_id': pairId},
      );
      return result as String? ?? 'nudged';
    } on PostgrestException catch (e) {
      throw SocialException(_message(e));
    }
  }

  Future<void> markNudgesSeen() =>
      _client.rpc<dynamic>('mark_nudges_seen').then((_) {});

  Future<InviteRedeemResult> redeemInvite(String code) async {
    try {
      final data = await _client.rpc<dynamic>(
        'redeem_invite_code',
        params: {'p_code': code},
      );
      final map = Map<String, dynamic>.from(data as Map);
      await clearPendingInvite();
      return InviteRedeemResult(
        inviterName: _name(map['display_name'], map['username']),
        rewarded: map['rewarded'] == true,
      );
    } on PostgrestException catch (e) {
      final message = _message(e);
      // Kalıcı hatalarda bekleyen kodu bırak; tekrar denemenin anlamı yok.
      if (!message.startsWith('Bağlantı')) await clearPendingInvite();
      throw SocialException(message);
    }
  }

  /// Davet linkiyle gelen kod, kullanıcı adı alınana kadar saklanır.
  static Future<void> savePendingInvite(String code) async {
    final normalized = normalizeCode(code);
    if (normalized.length != 6) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingInviteKey, normalized);
  }

  static Future<String?> pendingInvite() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pendingInviteKey);
  }

  static Future<void> clearPendingInvite() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingInviteKey);
  }

  static String normalizeCode(String code) =>
      code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// Sade, paylaşılabilir davet metni: kod, indirme linki ve tek adım.
  static String inviteMessage(String code) =>
      'WordUp Daily\'de her gün kısa bir durakla İngilizce öğreniyorum. '
      'Birlikte seri tutalım mı?\n'
      '\n'
      'Davet kodum: $code\n'
      'Uygulamayı indir: ${AppConstants.downloadUrl}\n'
      '\n'
      'Profil > Seri arkadaşları bölümüne kodu gir. İlk durağını '
      'bitirdiğinde ikimiz de 1 seri koruyucu kazanırız.';

  /// Android paylaşım penceresini açar; olmazsa metni panoya kopyalar.
  static Future<bool> share(String text) async {
    try {
      await _channel.invokeMethod<void>('share', {'text': text});
      return true;
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      return false;
    }
  }

  /// Uygulama arka plandayken gelen dürtmeyi bildirim olarak gösterir.
  static Future<void> showNudgeNotification(String fromName) async {
    try {
      await _channel.invokeMethod<void>('showNudge', {'from': fromName});
    } catch (_) {
      // Bildirim isteğe bağlı; uygulama içi uyarı yine görünür.
    }
  }

  /// Bu kullanıcıya gelen yeni dürtmeleri dinler.
  RealtimeChannel listenForNudges(
    String userId,
    void Function(Map<String, dynamic> row) onNudge,
  ) {
    return _client
        .channel('nudges-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'streak_nudges',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'to_user',
            value: userId,
          ),
          callback: (payload) => onNudge(payload.newRecord),
        )
        .subscribe();
  }

  Future<void> removeChannel(RealtimeChannel channel) =>
      _client.removeChannel(channel);

  static String _message(PostgrestException e) {
    final text = e.message;
    if (text.contains('user_not_found')) {
      return 'Bu kullanıcı adıyla kimse bulunamadı.';
    }
    if (text.contains('cannot_add_self')) {
      return 'Kendini seri arkadaşı olarak ekleyemezsin.';
    }
    if (text.contains('too_many_buddies')) {
      return 'En fazla 10 seri arkadaşın olabilir.';
    }
    if (text.contains('not_buddies')) {
      return 'Bu kişiyle artık seri arkadaşı değilsiniz.';
    }
    if (text.contains('invalid_code')) return 'Bu davet kodu geçersiz.';
    if (text.contains('own_code')) return 'Kendi davet kodunu kullanamazsın.';
    if (text.contains('already_invited')) {
      return 'Zaten bir davet kodu kullandın.';
    }
    if (text.contains('not_new_user')) {
      return 'Davet kodu yalnızca ilk haftada kullanılabilir.';
    }
    return 'Bağlantı kurulamadı. Biraz sonra tekrar dene.';
  }
}

String _name(Object? displayName, Object? username) {
  final display = (displayName as String?)?.trim();
  if (display != null && display.isNotEmpty) return display;
  final user = username as String?;
  return user == null ? 'Arkadaşın' : '@$user';
}

class SocialException implements Exception {
  const SocialException(this.message);
  final String message;
  @override
  String toString() => message;
}

class InviteRedeemResult {
  const InviteRedeemResult({required this.inviterName, required this.rewarded});
  final String inviterName;
  final bool rewarded;
}

class SocialSnapshot {
  const SocialSnapshot({
    required this.inviteCode,
    required this.streakFreezes,
    required this.freezesUsedNow,
    required this.freezeDays,
    required this.meDoneToday,
    required this.invitedByName,
    required this.inviteRewarded,
    required this.canRedeemInvite,
    required this.invitedCount,
    required this.invitedRewardedCount,
    required this.buddies,
    required this.nudges,
  });

  final String inviteCode;
  final int streakFreezes;
  final int freezesUsedNow;

  /// `yyyy-MM-dd` biçiminde, seri koruyucuyla kurtarılan günler.
  final Set<String> freezeDays;
  final bool meDoneToday;
  final String? invitedByName;
  final bool inviteRewarded;
  final bool canRedeemInvite;
  final int invitedCount;
  final int invitedRewardedCount;
  final List<StreakBuddy> buddies;
  final List<BuddyNudge> nudges;

  List<StreakBuddy> get active =>
      buddies.where((b) => b.isActive).toList(growable: false);
  List<StreakBuddy> get incoming =>
      buddies.where((b) => b.incoming).toList(growable: false);

  factory SocialSnapshot.fromJson(Map<String, dynamic> json) {
    final invitedBy = json['invited_by'] as Map?;
    return SocialSnapshot(
      inviteCode: json['invite_code'] as String? ?? '',
      streakFreezes: (json['streak_freezes'] as num?)?.toInt() ?? 0,
      freezesUsedNow: (json['freezes_used_now'] as num?)?.toInt() ?? 0,
      freezeDays: ((json['freeze_days'] as List?) ?? const [])
          .map((d) => d.toString())
          .toSet(),
      meDoneToday: json['me_done_today'] == true,
      invitedByName: invitedBy == null
          ? null
          : _name(invitedBy['display_name'], invitedBy['username']),
      inviteRewarded: invitedBy?['rewarded'] == true,
      canRedeemInvite: json['can_redeem_invite'] == true,
      invitedCount: (json['invited_count'] as num?)?.toInt() ?? 0,
      invitedRewardedCount:
          (json['invited_rewarded_count'] as num?)?.toInt() ?? 0,
      buddies: ((json['buddies'] as List?) ?? const [])
          .map((b) => StreakBuddy.fromJson(Map<String, dynamic>.from(b as Map)))
          .toList(growable: false),
      nudges: ((json['nudges'] as List?) ?? const [])
          .map((n) => BuddyNudge.fromJson(Map<String, dynamic>.from(n as Map)))
          .toList(growable: false),
    );
  }
}

class StreakBuddy {
  const StreakBuddy({
    required this.pairId,
    required this.isActive,
    required this.incoming,
    required this.username,
    required this.displayName,
    required this.jointStreak,
    required this.buddyDoneToday,
    required this.nudgedToday,
  });

  final String pairId;
  final bool isActive;

  /// Bekleyen istek karşı taraftan geldiyse true.
  final bool incoming;
  final String? username;
  final String? displayName;
  final int jointStreak;
  final bool buddyDoneToday;
  final bool nudgedToday;

  String get name => _name(displayName, username);
  String get initial {
    final source = (displayName?.trim().isNotEmpty ?? false)
        ? displayName!.trim()
        : (username ?? '?');
    return source.isEmpty ? '?' : source.substring(0, 1).toUpperCase();
  }

  factory StreakBuddy.fromJson(Map<String, dynamic> json) => StreakBuddy(
        pairId: json['pair_id'] as String,
        isActive: json['status'] == 'active',
        incoming: json['incoming'] == true,
        username: json['username'] as String?,
        displayName: json['display_name'] as String?,
        jointStreak: (json['joint_streak'] as num?)?.toInt() ?? 0,
        buddyDoneToday: json['buddy_done_today'] == true,
        nudgedToday: json['nudged_today'] == true,
      );
}

class BuddyNudge {
  const BuddyNudge({required this.id, required this.name});
  final int id;
  final String name;

  factory BuddyNudge.fromJson(Map<String, dynamic> json) => BuddyNudge(
        id: (json['id'] as num).toInt(),
        name: _name(json['display_name'], json['username']),
      );
}
