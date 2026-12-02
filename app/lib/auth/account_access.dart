import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class GoogleAccess {
  Future<void> signInGoogle();
}

abstract interface class AccountAccess {
  String? get userId;
  Stream<String?> get identities;
  Future<void> sendCode(String email);
  Future<void> verifyCode(String email, String code);
  Future<void> signOut();
}

/// Tokens and PKCE verifier use protected platform storage, never preferences.
class ProtectedSessionStorage extends LocalStorage {
  const ProtectedSessionStorage();
  static const store = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );
  static const key = 'hisaab.supabase.session.v1';
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;
  @override
  Future<String?> accessToken() => store.read(key: key);
  @override
  Future<void> persistSession(String persistSessionString) =>
      store.write(key: key, value: persistSessionString);
  @override
  Future<void> removePersistedSession() => store.delete(key: key);
}

class ProtectedPkceStorage extends GotrueAsyncStorage {
  const ProtectedPkceStorage();
  @override
  Future<String?> getItem({required String key}) =>
      ProtectedSessionStorage.store.read(key: 'hisaab.pkce.$key');
  @override
  Future<void> setItem({required String key, required String value}) =>
      ProtectedSessionStorage.store.write(
        key: 'hisaab.pkce.$key',
        value: value,
      );
  @override
  Future<void> removeItem({required String key}) =>
      ProtectedSessionStorage.store.delete(key: 'hisaab.pkce.$key');
}

class SupabaseAccountAccess implements AccountAccess, GoogleAccess {
  SupabaseAccountAccess(this.client);
  final SupabaseClient client;
  @override
  String? get userId => client.auth.currentUser?.id;
  @override
  Stream<String?> get identities => client.auth.onAuthStateChange
      .map((event) => event.session?.user.id)
      .distinct();
  @override
  Future<void> sendCode(String email) =>
      client.auth.signInWithOtp(email: email, shouldCreateUser: true);
  @override
  Future<void> verifyCode(String email, String code) async {
    final response = await client.auth.verifyOTP(
      email: email,
      token: code,
      type: OtpType.email,
    );
    if (response.session == null) throw StateError('No verified session');
  }

  @override
  Future<void> signInGoogle() async {
    final launched = await client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'app.hisaab.mobile://auth/callback',
    );
    if (!launched) throw StateError('Google sign-in could not open.');
  }

  @override
  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);
}

String accessError(Object error) {
  if (error is AuthException) {
    return switch (error.code) {
      'otp_expired' =>
        'That code expired or is incorrect. Try again or request a new one.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Too many attempts. Wait before trying again.',
      'email_address_not_authorized' ||
      'email_address_not_authorized_for_email_provider' =>
        'Email delivery is not ready for this address yet.',
      _ => 'Sign-in could not finish. Check your connection and try again.',
    };
  }
  return 'Could not connect. Your records have not been changed.';
}

/// A complete OTP is submitted once per attempt. Changing it permits a retry;
/// returning an error never silently resubmits the same complete code.
class EmailCodeDraft extends ChangeNotifier {
  EmailCodeDraft(
    this.access, {
    this.codeLength = 8,
    this.resendDelay = const Duration(seconds: 60),
  });
  final AccountAccess access;
  final int codeLength;
  final Duration resendDelay;
  String email = '';
  bool sent = false;
  bool busy = false;
  String? error;
  String? _attemptedCode;
  DateTime? _resendAt;
  Timer? _ticker;
  bool _disposed = false;
  int get resendSeconds {
    final milliseconds =
        _resendAt?.difference(DateTime.now()).inMilliseconds ?? 0;
    return milliseconds <= 0 ? 0 : (milliseconds / 1000).ceil();
  }

  void _update() {
    if (!_disposed) notifyListeners();
  }

  Future<void> send(String address) async {
    if (busy || resendSeconds > 0) return;
    final normalized = address.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalized)) {
      error = 'Enter a valid email address.';
      _update();
      return;
    }
    busy = true;
    error = null;
    _update();
    try {
      await access.sendCode(normalized);
      if (_disposed) return;
      email = normalized;
      sent = true;
      _attemptedCode = null;
      _resendAt = DateTime.now().add(resendDelay);
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (resendSeconds == 0) timer.cancel();
        _update();
      });
    } catch (e) {
      error = accessError(e);
    } finally {
      busy = false;
      _update();
    }
  }

  Future<void> codeChanged(String code) async {
    if (!sent || busy) return;
    if (!RegExp('^[0-9]{$codeLength}\$').hasMatch(code)) {
      _attemptedCode = null;
      return;
    }
    if (_attemptedCode == code) return;
    _attemptedCode = code;
    busy = true;
    error = null;
    _update();
    try {
      await access.verifyCode(email, code);
    } catch (e) {
      error = accessError(e);
    } finally {
      busy = false;
      _update();
    }
  }

  void changeEmail() {
    if (busy) return;
    sent = false;
    error = null;
    _attemptedCode = null;
    _update();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
