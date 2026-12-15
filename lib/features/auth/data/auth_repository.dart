import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';

enum AuthFailure {
  invalidCredentials,
  notConfirmed,
  rateLimited,
  offline,
  other,
}

class AuthFailureException implements Exception {
  const AuthFailureException(this.reason);
  final AuthFailure reason;
}

class AccountInfo {
  const AccountInfo({required this.id, required this.email});
  final String id;
  final String email;
}

enum SocialProvider { apple, google }

/// Konto-Schnittstelle. Ist kein Backend eingerichtet, gibt es keine Instanz
/// und die App läuft vollständig im Gastmodus.
abstract interface class AuthRepository {
  AccountInfo? get current;
  Stream<AccountInfo?> get changes;

  /// Feuert, wenn der Nutzer über den Link „Passwort zurücksetzen“ kommt.
  Stream<void> get passwordRecovery;

  Future<void> signIn(String email, String password);

  /// `true`, wenn die Adresse noch per E-Mail bestätigt werden muss.
  Future<bool> signUp(String email, String password);
  Future<void> signInWith(SocialProvider provider);
  Future<void> sendPasswordReset(String email);
  Future<void> updatePassword(String password);
  Future<void> signOut();

  /// Löscht Konto und Cloud-Daten über die Edge Function `delete-account`.
  Future<void> deleteAccount();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);
  final SupabaseClient _client;

  static AccountInfo? _info(User? u) =>
      u == null ? null : AccountInfo(id: u.id, email: u.email ?? '');

  @override
  AccountInfo? get current => _info(_client.auth.currentUser);

  @override
  Stream<AccountInfo?> get changes => _client.auth.onAuthStateChange
      .map((s) => _info(s.session?.user))
      // Netzwerkfehler beim Token-Refresh melden niemanden ab.
      .handleError((_) {});

  @override
  Stream<void> get passwordRecovery => _client.auth.onAuthStateChange
      .where((s) => s.event == AuthChangeEvent.passwordRecovery)
      .map((_) {})
      .handleError((_) {});

  @override
  Future<void> signIn(String email, String password) => _guard(
    () => _client.auth.signInWithPassword(email: email, password: password),
  );

  @override
  Future<bool> signUp(String email, String password) => _guard(() async {
    final res = await _client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: AppConfig.authRedirectUrl,
    );
    return res.session == null;
  });

  @override
  Future<void> signInWith(SocialProvider provider) => _guard(
    () => _client.auth.signInWithOAuth(
      provider == SocialProvider.apple
          ? OAuthProvider.apple
          : OAuthProvider.google,
      redirectTo: AppConfig.authRedirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    ),
  );

  @override
  Future<void> sendPasswordReset(String email) => _guard(
    () => _client.auth.resetPasswordForEmail(
      email,
      redirectTo: AppConfig.authRedirectUrl,
    ),
  );

  @override
  Future<void> updatePassword(String password) =>
      _guard(() => _client.auth.updateUser(UserAttributes(password: password)));

  @override
  Future<void> signOut() =>
      _guard(() => _client.auth.signOut(scope: SignOutScope.local));

  @override
  Future<void> deleteAccount() => _guard(() async {
    await _client.functions.invoke('delete-account');
    await _client.auth.signOut(scope: SignOutScope.local);
  });

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthRetryableFetchException {
      throw const AuthFailureException(AuthFailure.offline);
    } on AuthException catch (e) {
      throw AuthFailureException(switch (e.code) {
        'invalid_credentials' => AuthFailure.invalidCredentials,
        'email_not_confirmed' => AuthFailure.notConfirmed,
        'over_request_rate_limit' ||
        'over_email_send_rate_limit' => AuthFailure.rateLimited,
        _ when e.statusCode == '429' => AuthFailure.rateLimited,
        _ => AuthFailure.other,
      });
    } on AuthFailureException {
      rethrow;
    } catch (_) {
      throw const AuthFailureException(AuthFailure.other);
    }
  }
}

/// Legt die Sitzung im Keychain beziehungsweise Android Keystore ab statt in
/// unverschlüsselten SharedPreferences.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();
  static const _storage = FlutterSecureStorage();
  static const _key = 'supabase.session';

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() async {
    try {
      return await _storage.read(key: _key);
    } on PlatformException {
      // Schlüssel nach Gerätewechsel unlesbar: neu anmelden statt abstürzen.
      return null;
    }
  }

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

class SecurePkceStorage extends GotrueAsyncStorage {
  const SecurePkceStorage();
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> getItem({required String key}) => _storage.read(key: key);
  @override
  Future<void> setItem({required String key, required String value}) =>
      _storage.write(key: key, value: value);
  @override
  Future<void> removeItem({required String key}) => _storage.delete(key: key);
}

/// Initialisiert das Backend, falls konfiguriert.
Future<SupabaseClient?> initBackend() async {
  if (!AppConfig.hasBackend) return null;
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
      pkceAsyncStorage: SecurePkceStorage(),
    ),
    debug: false,
  );
  return Supabase.instance.client;
}

final supabaseClientProvider = Provider<SupabaseClient?>((ref) => null);

/// `null`, wenn diese App-Version kein Cloud-Konto kennt.
final authRepositoryProvider = Provider<AuthRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : SupabaseAuthRepository(client);
});

final accountProvider = StreamProvider<AccountInfo?>((ref) async* {
  final auth = ref.watch(authRepositoryProvider);
  yield auth?.current;
  if (auth != null) yield* auth.changes;
});
