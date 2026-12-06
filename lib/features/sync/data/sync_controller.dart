import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase/supabase.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/preferences_provider.dart';
import '../../../core/services/secure_store.dart';
import 'sync_service.dart';
import 'sync_store.dart';

const _kUrl = 'sb_url';
const _kKey = 'sb_key';
const _kEmail = 'sb_email';
const _kRefresh = 'sb_refresh';
const _kAuto = 'sync_auto';
const _kLastOk = 'sync_last_ok';

enum AuthOutcome { ok, confirmEmail, failed }

class SyncState {
  const SyncState({
    this.loaded = false,
    this.configured = false,
    this.signedIn = false,
    this.email,
    this.busy = false,
    this.autoSync = false,
    this.lastSyncMs,
    this.errorCode,
    this.detail,
    this.info,
    this.pulled = 0,
    this.pushed = 0,
  });

  final bool loaded;
  final bool configured;
  final bool signedIn;
  final String? email;
  final bool busy;
  final bool autoSync;
  final int? lastSyncMs;

  /// url, fields, secure, sync, auth
  final String? errorCode;
  final String? detail;

  /// ok, confirm
  final String? info;
  final int pulled;
  final int pushed;

  SyncState copyWith({
    bool? loaded,
    bool? configured,
    bool? signedIn,
    String? email,
    bool clearEmail = false,
    bool? busy,
    bool? autoSync,
    int? lastSyncMs,
    String? errorCode,
    String? detail,
    String? info,
    int? pulled,
    int? pushed,
    bool clearMessages = false,
  }) {
    return SyncState(
      loaded: loaded ?? this.loaded,
      configured: configured ?? this.configured,
      signedIn: signedIn ?? this.signedIn,
      email: clearEmail ? null : (email ?? this.email),
      busy: busy ?? this.busy,
      autoSync: autoSync ?? this.autoSync,
      lastSyncMs: lastSyncMs ?? this.lastSyncMs,
      errorCode: errorCode ?? (clearMessages ? null : this.errorCode),
      detail: detail ?? (clearMessages ? null : this.detail),
      info: info ?? (clearMessages ? null : this.info),
      pulled: pulled ?? this.pulled,
      pushed: pushed ?? this.pushed,
    );
  }
}

String _short(Object e) {
  String text;
  if (e is PostgrestException) {
    text = e.message;
  } else if (e is AuthException) {
    text = e.message;
  } else {
    text = e.toString();
  }
  return text.length > 220 ? '${text.substring(0, 220)}…' : text;
}

/// Optional Supabase synchronization. Everything works offline without it.
class SyncController extends Notifier<SyncState> {
  late SecureStore _secure;
  SupabaseClient? _client;
  StreamSubscription<AuthState>? _authSub;
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _disposed = false;

  @override
  SyncState build() {
    _secure = ref.read(secureStoreProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    _lifecycle = AppLifecycleListener(onResume: _auto);
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
      _authSub?.cancel();
      _lifecycle?.dispose();
      _closeClient();
    });
    Future.microtask(_restore);
    return SyncState(
      autoSync: prefs.getBool(_kAuto) ?? false,
      lastSyncMs: prefs.getInt(_kLastOk),
    );
  }

  void _set(SyncState s) {
    if (!_disposed) state = s;
  }

  // ----------------------------------------------------------------- setup

  Future<void> _restore() async {
    final url = await _secure.read(_kUrl);
    final key = await _secure.read(_kKey);
    final email = await _secure.read(_kEmail);
    final refresh = await _secure.read(_kRefresh);
    if (_disposed) return;
    if (url == null || key == null) {
      _set(state.copyWith(loaded: true));
      return;
    }
    _openClient(url, key);
    _set(state.copyWith(
      loaded: true,
      configured: true,
      signedIn: refresh != null,
      email: email,
    ));
    _scheduleTimer();
    if (state.signedIn) unawaited(_auto());
  }

  void _openClient(String url, String key) {
    _closeClient();
    final c = SupabaseClient(
      url,
      key,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
    _client = c;
    _authSub = c.auth.onAuthStateChange.listen((data) {
      final rt = data.session?.refreshToken;
      if (rt != null) unawaited(_secure.write(_kRefresh, rt));
    });
  }

  void _closeClient() {
    _authSub?.cancel();
    _authSub = null;
    final c = _client;
    _client = null;
    if (c != null) {
      try {
        unawaited(c.dispose());
      } catch (_) {
        // Already closed.
      }
    }
  }

  void _scheduleTimer() {
    _timer?.cancel();
    _timer = null;
    if (state.signedIn && state.autoSync) {
      _timer = Timer.periodic(const Duration(minutes: 5), (_) => _auto());
    }
  }

  Future<void> _auto() async {
    if (state.autoSync && state.signedIn && !state.busy) await syncNow();
  }

  /// Restores the session from the stored refresh token when needed.
  Future<bool> _ensureSession() async {
    final c = _client;
    if (c == null) return false;
    if (c.auth.currentSession != null) return true;
    final rt = await _secure.read(_kRefresh);
    if (rt == null) return false;
    try {
      await c.auth.setSession(rt);
      return c.auth.currentSession != null;
    } on AuthException {
      await _secure.write(_kRefresh, null);
      _set(state.copyWith(signedIn: false));
      return false;
    }
  }

  // ----------------------------------------------------------- user actions

  /// Called when the user edits a field: a message about the previous attempt
  /// must not stay on screen while they are correcting it.
  void clearError() {
    if (state.errorCode != null || state.detail != null) {
      _set(state.copyWith(clearMessages: true));
    }
  }

  Future<bool> saveConfig(String url, String key) async {
    final u = url.trim();
    final k = key.trim();
    if (u.isEmpty || k.isEmpty) {
      _set(state.copyWith(clearMessages: true, errorCode: 'fields'));
      return false;
    }
    final uri = Uri.tryParse(u);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      _set(state.copyWith(clearMessages: true, errorCode: 'url'));
      return false;
    }
    final ok = await _secure.write(_kUrl, u.replaceAll(RegExp(r'/+$'), '')) &&
        await _secure.write(_kKey, k);
    if (!ok) {
      _set(state.copyWith(clearMessages: true, errorCode: 'secure'));
      return false;
    }
    _openClient(u.replaceAll(RegExp(r'/+$'), ''), k);
    _set(state.copyWith(clearMessages: true, configured: true));
    return true;
  }

  Future<void> clearConfig() async {
    await signOut();
    await _secure.write(_kUrl, null);
    await _secure.write(_kKey, null);
    _closeClient();
    _timer?.cancel();
    _set(state.copyWith(
      clearMessages: true,
      configured: false,
      signedIn: false,
      clearEmail: true,
    ));
  }

  Future<AuthOutcome> signIn(String email, String password) =>
      _authenticate(email, password, create: false);

  Future<AuthOutcome> signUp(String email, String password) =>
      _authenticate(email, password, create: true);

  Future<AuthOutcome> _authenticate(String email, String password,
      {required bool create}) async {
    final c = _client;
    final mail = email.trim();
    if (c == null || mail.isEmpty || password.isEmpty) {
      _set(state.copyWith(clearMessages: true, errorCode: 'fields'));
      return AuthOutcome.failed;
    }
    _set(state.copyWith(clearMessages: true, busy: true));
    try {
      final AuthResponse res;
      if (create) {
        res = await c.auth.signUp(email: mail, password: password);
      } else {
        res = await c.auth.signInWithPassword(email: mail, password: password);
      }
      final session = res.session;
      if (session == null) {
        _set(state.copyWith(busy: false, info: create ? 'confirm' : null));
        if (!create) {
          _set(state.copyWith(errorCode: 'auth'));
          return AuthOutcome.failed;
        }
        return AuthOutcome.confirmEmail;
      }
      await _secure.write(_kRefresh, session.refreshToken);
      await _secure.write(_kEmail, mail);
      _set(state.copyWith(busy: false, signedIn: true, email: mail));
      _scheduleTimer();
      if (state.autoSync) unawaited(syncNow());
      return AuthOutcome.ok;
    } catch (e) {
      _set(state.copyWith(busy: false, errorCode: 'auth', detail: _short(e)));
      return AuthOutcome.failed;
    }
  }

  Future<void> signOut() async {
    try {
      await _client?.auth.signOut();
    } catch (_) {
      // Offline sign-out still clears the local session below.
    }
    await _secure.write(_kRefresh, null);
    await _secure.write(_kEmail, null);
    _timer?.cancel();
    _set(state.copyWith(
      clearMessages: true,
      signedIn: false,
      clearEmail: true,
    ));
  }

  Future<void> setAuto(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(_kAuto, value);
    _set(state.copyWith(autoSync: value));
    _scheduleTimer();
    if (value && state.signedIn) unawaited(syncNow());
  }

  Future<void> syncNow() async {
    final c = _client;
    if (c == null || state.busy) return;
    _set(state.copyWith(clearMessages: true, busy: true));
    try {
      if (!await _ensureSession()) {
        _set(state.copyWith(busy: false));
        return;
      }
      final service = SyncService(
        client: c,
        store: SyncStore(ref.read(appDatabaseProvider)),
        prefs: ref.read(sharedPreferencesProvider),
      );
      final sum = await service.run();
      final now = DateTime.now().millisecondsSinceEpoch;
      await ref.read(sharedPreferencesProvider).setInt(_kLastOk, now);
      _set(state.copyWith(
        busy: false,
        lastSyncMs: now,
        info: 'ok',
        pulled: sum.pulled,
        pushed: sum.pushed,
      ));
    } catch (e) {
      _set(state.copyWith(busy: false, errorCode: 'sync', detail: _short(e)));
    }
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncState>(SyncController.new);
