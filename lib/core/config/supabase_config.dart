/// Compile-time configuration for the optional Supabase cloud backend.
///
/// Values are supplied at build/run time via `--dart-define`:
/// ```bash
/// flutter run \
///   --dart-define=SUPABASE_URL=https://your-project.supabase.co \
///   --dart-define=SUPABASE_ANON_KEY=your-anon-key
/// ```
///
/// Never hardcode real project URLs or keys in source code. When either value
/// is empty, [isConfigured] is `false` and the app falls back gracefully to
/// local `SharedPreferences` / on-device storage.
abstract final class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Returns `true` only when both `SUPABASE_URL` and `SUPABASE_ANON_KEY`
  /// were provided via `--dart-define`.
  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
