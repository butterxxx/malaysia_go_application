// import 'package:flutter/material.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
//
// import 'explore_page.dart';
//
// Future<void> main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//
//   await Supabase.initialize(
//     url: 'https://cwxwhuyirayqvryakpow.supabase.co',
//     anonKey: 'sb_publishable_gUtDXaF8CqkPc8MuWFisQQ_Wampo9So',
//   );
//
//   runApp(
//     const KyTestApp(),
//   );
// }
//
// class KyTestApp extends StatelessWidget {
//   const KyTestApp({
//     super.key,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     return const MaterialApp(
//       debugShowCheckedModeBanner: false,
//       home: KyExplorePage(),
//     );
//   }
// }