import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/providers.dart';
import '../../data/repositories/social_repository.dart';

/// Uygulama açıkken seri arkadaşından gelen dürtmeleri anında yakalar.
///
/// Uygulama ön plandaysa ana ekrandaki kart güncellenir; arka plandaysa
/// telefon bildirimi gösterilir. Uygulama tamamen kapalıyken gelen dürtmeler
/// bir sonraki açılışta ana ekranda görünür.
class NudgeListener extends ConsumerStatefulWidget {
  const NudgeListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NudgeListener> createState() => _NudgeListenerState();
}

class _NudgeListenerState extends ConsumerState<NudgeListener>
    with WidgetsBindingObserver {
  RealtimeChannel? _channel;
  String? _userId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _subscribe();
  }

  void _subscribe() {
    final User? user;
    try {
      user = ref.read(supabaseClientProvider).auth.currentUser;
    } catch (_) {
      return; // Supabase hazır değil (ör. testler).
    }
    if (user == null) {
      _unsubscribe();
      return;
    }
    if (user.id == _userId) return;
    _unsubscribe();
    _userId = user.id;
    try {
      _channel = ref
          .read(socialRepositoryProvider)
          .listenForNudges(user.id, (_) => _onNudge());
    } catch (error) {
      debugPrint('Nudge listener failed: $error');
    }
  }

  void _unsubscribe() {
    final channel = _channel;
    _channel = null;
    _userId = null;
    if (channel != null) {
      ref.read(socialRepositoryProvider).removeChannel(channel);
    }
  }

  Future<void> _onNudge() async {
    if (!mounted) return;
    ref.invalidate(socialProvider);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == AppLifecycleState.resumed) return;
    final snapshot = await ref.read(socialProvider.future);
    final name = snapshot?.nudges.isNotEmpty == true
        ? snapshot!.nudges.first.name
        : 'Seri arkadaşın';
    await SocialRepository.showNudgeNotification(name);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Uygulamaya geri dönünce dürtmeleri ve ortak serileri tazele.
    if (state == AppLifecycleState.resumed) {
      _subscribe();
      ref.invalidate(socialProvider);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Oturum değişince (çıkış/giriş) dinleyiciyi yenile.
    ref.listen(currentUserProvider, (_, __) => _subscribe());
    return widget.child;
  }
}
