// lib/providers/supabase_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Single source of truth for the Supabase client across the app.
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

/// Hardcoded anonymous user ID used for all like operations during testing.
const String kTestUserId = 'user_123';

/// Page size for paginated feed queries.
const int kPageSize = 10;
