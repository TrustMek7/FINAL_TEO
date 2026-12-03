/// Client-side Supabase settings.
///
/// The publishable key is designed for browser/mobile apps and is protected by
/// the Row Level Security policies installed in the Supabase migration.
/// Override these values at build time with --dart-define when deploying.
class SupabaseConfig {
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://rhrozfhhcqmrclzplqef.supabase.co',
  );

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_Z84RXoEiHFzsRDIfC6Hxqw_LeaC40dk',
  );
}
