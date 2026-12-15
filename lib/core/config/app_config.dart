/// Build-Konfiguration aus `--dart-define-from-file=.env`.
///
/// Hier stehen nur Werte, die in einer App öffentlich sein dürfen. Geheime
/// Schlüssel (service_role, OpenAI) gehören ausschließlich in Edge Functions.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static const authRedirectUrl = 'de.autobuddy.autobuddy://login-callback';

  /// Version der Rechtstexte, auf die sich Einwilligungen beziehen.
  static const policyVersion = 'entwurf-2026-12';

  static bool get hasBackend =>
      supabaseUrl.startsWith('https://') && supabasePublishableKey.isNotEmpty;
}
