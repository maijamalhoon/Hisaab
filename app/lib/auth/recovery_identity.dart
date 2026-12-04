import 'package:supabase_flutter/supabase_flutter.dart';

import '../security/vault_registry.dart';
import '../sync/canonical_sync.dart';
import 'account_access.dart';

/// Recovery OTP state is isolated and never written to preferences or disk.
class RecoveryPkceStorage extends GotrueAsyncStorage {
  final _values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _values[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _values.remove(key);
  }
}

/// A short-lived, one-use capability minted only after a new OTP exchange and
/// a server getUser check. Refreshing an existing session cannot mint one.
class RecoveryPermit {
  RecoveryPermit._({
    required this.owner,
    required this.originalVault,
    required SupabaseClient verificationClient,
    required SupabaseClient mainClient,
    required this.lifetime,
  }) : _verification = verificationClient,
       _main = mainClient,
       _age = Stopwatch()..start();
  final String owner, originalVault;
  final Duration lifetime;
  final SupabaseClient _verification, _main;
  final Stopwatch _age;
  bool _invalid = false, _used = false;
  bool adopted = false;

  void invalidate() => _invalid = true;

  void check(String expectedOwner, String expectedVault) {
    if (_invalid ||
        _used ||
        _age.elapsed >= lifetime ||
        owner != expectedOwner ||
        originalVault != expectedVault ||
        _main.auth.currentUser?.id != owner ||
        _verification.auth.currentUser?.id != owner) {
      throw StateError('Verify this account again before recovery.');
    }
  }

  Future<Map<String, dynamic>> pull({String? after, int? epoch}) async {
    check(owner, originalVault);
    final result = await SupabaseCanonicalTransport(
      _verification,
      ownerId: owner,
    ).call({'action': 'pull', 'after': after, 'epoch': epoch});
    check(owner, originalVault);
    return result;
  }

  Future<void> adopt() async {
    check(owner, originalVault);
    final session = _verification.auth.currentSession;
    if (session == null) throw StateError('Verify this account again.');
    final result = await _main.auth.setSession(session.refreshToken!);
    if (result.session?.user.id != owner) {
      throw StateError('Account verification changed. Records are kept.');
    }
    check(owner, originalVault);
    adopted = true;
  }

  void consume(String expectedOwner, String expectedVault) {
    check(expectedOwner, expectedVault);
    _used = true;
  }
}

/// An isolated in-memory auth client prevents a mistyped recovery email from
/// switching the live account or opening another financial vault.
class RecoveryIdentity implements AccountAccess {
  RecoveryIdentity({
    required this.owner,
    required this.originalVault,
    required this.mainClient,
    required this.verificationClient,
    this.permitLifetime = const Duration(minutes: 5),
  }) {
    if (!VaultSlot.validOwner(owner) || owner == 'local-device-profile') {
      throw ArgumentError('Recovery requires the authenticated owner.');
    }
    VaultSlot.parse(owner, originalVault);
  }

  factory RecoveryIdentity.forAccount({
    required String owner,
    required String originalVault,
    required SupabaseClient mainClient,
  }) {
    const url = String.fromEnvironment('HISAAB_SUPABASE_URL');
    const key = String.fromEnvironment('HISAAB_SUPABASE_PUBLISHABLE_KEY');
    if (url.isEmpty || key.isEmpty) {
      throw StateError('Online recovery is unavailable. Use a backup and key.');
    }
    return RecoveryIdentity(
      owner: owner,
      originalVault: originalVault,
      mainClient: mainClient,
      verificationClient: SupabaseClient(
        url,
        key,
        authOptions: AuthClientOptions(
          autoRefreshToken: false,
          pkceAsyncStorage: RecoveryPkceStorage(),
        ),
      ),
    );
  }

  final String owner, originalVault;
  final SupabaseClient mainClient, verificationClient;
  final Duration permitLifetime;
  String? _email;
  bool _closed = false;
  RecoveryPermit? permit;
  @override
  String? get userId => null;
  @override
  Stream<String?> get identities => const Stream.empty();

  @override
  Future<void> sendCode(String email) async {
    if (_closed) throw StateError('Recovery is closed.');
    if (permit?.adopted == true) {
      throw StateError('Recovery verification already completed.');
    }
    permit?.invalidate();
    permit = null;
    _email = null;
    if (verificationClient.auth.currentSession != null) {
      await verificationClient.auth.signOut(scope: SignOutScope.local);
    }
    await verificationClient.auth.signInWithOtp(
      email: email,
      shouldCreateUser: false,
    );
    if (_closed) throw StateError('Recovery is closed.');
    _email = email;
  }

  @override
  Future<void> verifyCode(String email, String code) async {
    if (_closed ||
        _email != email ||
        mainClient.auth.currentUser?.id != owner) {
      throw StateError('Start account verification again.');
    }
    permit?.invalidate();
    permit = null;
    final result = await verificationClient.auth.verifyOTP(
      email: email,
      token: code,
      type: OtpType.email,
    );
    final session = result.session;
    if (_closed || session == null || session.user.id != owner) {
      await verificationClient.auth.signOut(scope: SignOutScope.local);
      throw AccountIdentityMismatch();
    }
    final checked = await verificationClient.auth.getUser(session.accessToken);
    if (_closed ||
        checked.user?.id != owner ||
        mainClient.auth.currentUser?.id != owner) {
      throw AccountIdentityMismatch();
    }
    permit = RecoveryPermit._(
      owner: owner,
      originalVault: originalVault,
      verificationClient: verificationClient,
      mainClient: mainClient,
      lifetime: permitLifetime,
    );
    _email = null;
  }

  @override
  Future<void> signOut() => close();

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final adopted = permit?.adopted == true;
    permit?.invalidate();
    try {
      if (!adopted && verificationClient.auth.currentSession != null) {
        await verificationClient.auth.signOut(scope: SignOutScope.local);
      }
    } finally {
      await verificationClient.dispose();
    }
  }
}
