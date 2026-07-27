import 'package:chat_app/core/constants/constants.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PresenceService with WidgetsBindingObserver {
  PresenceService._();
  static final PresenceService instance = PresenceService._();

  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);

    supabase.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn || data.event == AuthChangeEvent.initialSession) {
        if (data.session != null) goOnline();
      }
    });

    if (supabase.auth.currentSession != null) {
      goOnline();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (supabase.auth.currentSession == null) return;
    switch (state) {
      case AppLifecycleState.resumed:
        goOnline();
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        goOffline();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void> goOnline() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    try {
      await supabase.from('profiles').update({'status': 'online'}).eq('id', user.id);
    } catch (_) {
      // Best-effort — presence is a nice-to-have, never worth surfacing an error for.
    }
  }

  /// Call this explicitly right before signing out, so `last_seen_at` is
  /// recorded while the session (and its RLS access) is still valid.
  Future<void> goOffline() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    try {
      await supabase.from('profiles').update({
        'status': 'offline',
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', user.id);
    } catch (_) {
      // Best-effort.
    }
  }
}
