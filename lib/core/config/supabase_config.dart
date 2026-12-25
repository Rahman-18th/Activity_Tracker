import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String _publishableKeyEnv =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const String _anonKeyEnv = String.fromEnvironment('SUPABASE_ANON_KEY');

  static String get publishableKey =>
      _publishableKeyEnv.trim().isNotEmpty ? _publishableKeyEnv : _anonKeyEnv;

  static bool get isConfigured {
    final trimmedUrl = url.trim();
    final trimmedKey = publishableKey.trim();
    if (trimmedUrl.isEmpty || trimmedKey.isEmpty) {
      return false;
    }
    final uri = Uri.tryParse(trimmedUrl);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  static Future<void> initializeIfConfigured() async {
    if (!isConfigured) {
      return;
    }
    await Supabase.initialize(
      url: url.trim(),
      publishableKey: publishableKey.trim(),
    );
  }
}
