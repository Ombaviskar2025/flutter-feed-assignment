// lib/main.dart
//
// Entry point: initializes Supabase before runApp so that
// supabaseClientProvider has a valid client from the very first frame.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/feed_screen.dart';

// ─── REPLACE WITH YOUR PROJECT CREDENTIALS ───────────────────────────────────
// Found in: Supabase Dashboard → Project Settings → API
const String _supabaseUrl     = 'YOUR_SUPABASE_URL';       // e.g. https://xyzabc.supabase.co
const String _supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';  // public anon/service key
// ─────────────────────────────────────────────────────────────────────────────

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase SDK — must happen before any Provider reads the client.
  await Supabase.initialize(
    url: _supabaseUrl,
    anonKey: _supabaseAnonKey,
  );

  runApp(
    // ProviderScope is the root of the Riverpod dependency graph.
    // All providers are scoped and disposed within this widget tree.
    const ProviderScope(
      child: FlutterFeedApp(),
    ),
  );
}

class FlutterFeedApp extends StatelessWidget {
  const FlutterFeedApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Feed',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0A0A0A),
          brightness: Brightness.light,
        ),
      ),
      home: const FeedScreen(),
    );
  }
}
