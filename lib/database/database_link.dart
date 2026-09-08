import 'package:supabase_flutter/supabase_flutter.dart';

class DatabaseLink {
  static const String supabaseUrl =
      'https://dqzjtmlnpzlamctqwdew.supabase.co';

  static const String supabasePublishableKey =
      'sb_publishable_Q8Hy6KWpGhh0FnwWLUQKxQ_NKuVDj3d';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }

  static SupabaseClient get client =>
      Supabase.instance.client;
}