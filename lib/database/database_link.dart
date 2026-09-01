import 'package:supabase_flutter/supabase_flutter.dart';

class DatabaseLink {
  static const String supabaseUrl =
      'https://cwxwhuyirayqvryakpow.supabase.co';

  static const String supabasePublishableKey =
      'sb_publishable_gUtDXaF8CqkPc8MuWFisQQ_Wampo9So';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }

  static SupabaseClient get client =>
      Supabase.instance.client;
}