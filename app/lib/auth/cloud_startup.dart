import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../hisaab_app.dart';
import '../ui/design.dart';
import 'account_access.dart';
import 'account_gate.dart';
import 'recovery_identity.dart';

class CloudStartup extends StatefulWidget {
  const CloudStartup({super.key});
  @override
  State<CloudStartup> createState() => _CloudStartupState();
}

class _CloudStartupState extends State<CloudStartup> {
  static const url = String.fromEnvironment('HISAAB_SUPABASE_URL');
  static const key = String.fromEnvironment('HISAAB_SUPABASE_PUBLISHABLE_KEY');
  late Future<Supabase> _startup = _initialize();
  Future<Supabase> _initialize() => Supabase.initialize(
    url: url,
    publishableKey: key,
    debug: false,
    authOptions: FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      localStorage: const ProtectedSessionStorage(),
      pkceAsyncStorage: const ProtectedPkceStorage(),
      detectSessionInUriPredicate: (uri) =>
          uri.scheme == 'app.hisaab.mobile' &&
          uri.host == 'auth' &&
          uri.path == '/callback',
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (url.isEmpty || key.isEmpty) return const HisaabApp();
    return FutureBuilder<Supabase>(
      future: _startup,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return AccountGate(
            access: SupabaseAccountAccess(snapshot.data!.client),
            emailReady: const bool.fromEnvironment('HISAAB_EMAIL_OTP_READY'),
            googleReady: const bool.fromEnvironment('HISAAB_GOOGLE_READY'),
            recoveryIdentityFactory:
                const bool.fromEnvironment('HISAAB_EMAIL_OTP_READY') &&
                    const bool.fromEnvironment('HISAAB_SYNC_READY')
                ? (owner, vault) => RecoveryIdentity.forAccount(
                    owner: owner,
                    originalVault: vault,
                    mainClient: snapshot.data!.client,
                  )
                : null,
          );
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hisaabTheme(Brightness.light),
          home: Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BrandMark(size: 64),
                      const SizedBox(height: 24),
                      if (snapshot.hasError) ...[
                        const Text('Sign-in unavailable'),
                        FilledButton(
                          onPressed: () =>
                              setState(() => _startup = _initialize()),
                          child: const Text('Try again'),
                        ),
                      ] else
                        const CircularProgressIndicator(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
