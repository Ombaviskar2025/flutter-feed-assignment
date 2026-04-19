// lib/providers/feed_provider.dart
//
// KEY FIXES IN THIS VERSION
// ─────────────────────────
// 1. Liked-state sync: on initial fetch we query user_likes to populate
//    _likedPostIds so the heart icons are correct from the first frame.
// 2. Proper try/catch on every Supabase call — app never crashes silently.
// 3. hasMore guard: fetchMore() returns early when hasMore == false.
// 4. Offline revert with onError callback → caller shows SnackBar.
// 5. Debounce: 500 ms timer, ONE RPC per burst.

import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/post.dart';
import 'supabase_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────────────────────

class FeedState {
  final List<Post> posts;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;

  const FeedState({
    this.posts = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  FeedState copyWith({
    List<Post>? posts,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) =>
      FeedState(
        posts: posts ?? this.posts,
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        hasMore: hasMore ?? this.hasMore,
        error: error,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Notifier
// ─────────────────────────────────────────────────────────────────────────────

class FeedNotifier extends StateNotifier<FeedState> {
  FeedNotifier(this._client) : super(const FeedState()) {
    fetchInitial();
  }

  final SupabaseClient _client;

  final Set<String> _likedPostIds = {};
  final Map<String, int> _countSnapshot = {};
  final Map<String, bool> _likedSnapshot = {};
  final Map<String, Timer> _debounceTimers = {};

  // ── FIX 1: Sync liked state from DB ──────────────────────────────────────

  Future<void> _syncLikedState(List<String> postIds) async {
    if (postIds.isEmpty) return;
    try {
      final rows = await _client
          .from('user_likes')
          .select('post_id')
          .eq('user_id', kTestUserId)
          .inFilter('post_id', postIds);

      for (final row in rows as List) {
        _likedPostIds.add(row['post_id'] as String);
      }
    } catch (_) {
      // Non-fatal — hearts default to un-liked if this fails.
    }
  }

  // ── FIX 2 + 5: Initial fetch with try/catch ───────────────────────────────

  Future<void> fetchInitial() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final rows = await _client
          .from('posts')
          .select('id, created_at, media_thumb_url, media_mobile_url, media_raw_url, like_count')
          .order('created_at', ascending: false)
          .limit(kPageSize);

      final posts = (rows as List)
          .map((r) => Post.fromJson(r as Map<String, dynamic>))
          .toList();

      await _syncLikedState(posts.map((p) => p.id).toList());

      state = state.copyWith(
        posts: posts,
        isLoading: false,
        hasMore: posts.length == kPageSize,
        error: null,
      );
    } on PostgrestException catch (e) {
      state = state.copyWith(isLoading: false, error: 'Database error: ${e.message}');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Failed to load feed. Check your connection.');
    }
  }

  Future<void> refresh() async {
    _likedPostIds.clear();
    _countSnapshot.clear();
    _likedSnapshot.clear();
    for (final t in _debounceTimers.values) t.cancel();
    _debounceTimers.clear();
    await fetchInitial();
  }

  // ── FIX 3 + 4: Pagination with hasMore guard and loading indicator ────────

  Future<void> fetchMore() async {
    if (state.isLoadingMore || !state.hasMore || state.posts.isEmpty) return;

    state = state.copyWith(isLoadingMore: true);
    try {
      final cursor = state.posts.last.createdAt.toIso8601String();

      final rows = await _client
          .from('posts')
          .select('id, created_at, media_thumb_url, media_mobile_url, media_raw_url, like_count')
          .order('created_at', ascending: false)
          .lt('created_at', cursor)
          .limit(kPageSize);

      final newPosts = (rows as List)
          .map((r) => Post.fromJson(r as Map<String, dynamic>))
          .toList();

      await _syncLikedState(newPosts.map((p) => p.id).toList());

      state = state.copyWith(
        posts: [...state.posts, ...newPosts],
        isLoadingMore: false,
        hasMore: newPosts.length == kPageSize,
      );
    } on PostgrestException catch (e) {
      state = state.copyWith(isLoadingMore: false, error: 'Database error: ${e.message}');
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: 'Failed to load more posts.');
    }
  }

  // ── Optimistic like with debounce + offline revert ────────────────────────

  void toggleLike(String postId, {void Function(String message)? onError}) {
    final idx = state.posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;

    final post = state.posts[idx];
    final currentlyLiked = _likedPostIds.contains(postId);

    if (!_debounceTimers.containsKey(postId)) {
      _countSnapshot[postId] = post.likeCount;
      _likedSnapshot[postId] = currentlyLiked;
    }

    final willBeLiked = !currentlyLiked;
    willBeLiked ? _likedPostIds.add(postId) : _likedPostIds.remove(postId);

    final updatedPosts = List<Post>.from(state.posts);
    updatedPosts[idx] = post.copyWith(
      likeCount: willBeLiked ? post.likeCount + 1 : post.likeCount - 1,
    );
    state = state.copyWith(posts: updatedPosts);

    _debounceTimers[postId]?.cancel();
    _debounceTimers[postId] = Timer(
      const Duration(milliseconds: 500),
      () => _flushLike(postId, onError: onError),
    );
  }

  Future<void> _flushLike(String postId, {void Function(String)? onError}) async {
    _debounceTimers.remove(postId);
    try {
      await _client.rpc('toggle_like', params: {
        'p_post_id': postId,
        'p_user_id': kTestUserId,
      });
      _countSnapshot.remove(postId);
      _likedSnapshot.remove(postId);
    } catch (e) {
      // Revert UI to pre-window snapshot.
      final snapshotCount = _countSnapshot[postId];
      final snapshotLiked = _likedSnapshot[postId];
      if (snapshotCount != null && snapshotLiked != null) {
        final idx = state.posts.indexWhere((p) => p.id == postId);
        if (idx != -1) {
          final reverted = List<Post>.from(state.posts);
          reverted[idx] = reverted[idx].copyWith(likeCount: snapshotCount);
          state = state.copyWith(posts: reverted);
          snapshotLiked ? _likedPostIds.add(postId) : _likedPostIds.remove(postId);
        }
      }
      _countSnapshot.remove(postId);
      _likedSnapshot.remove(postId);
      // FIX 1: clear SnackBar message passed back to UI
      onError?.call('No internet connection. Action reverted.');
    }
  }

  bool isLiked(String postId) => _likedPostIds.contains(postId);

  @override
  void dispose() {
    for (final t in _debounceTimers.values) t.cancel();
    super.dispose();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Providers
// ─────────────────────────────────────────────────────────────────────────────

final feedProvider = StateNotifierProvider<FeedNotifier, FeedState>((ref) {
  return FeedNotifier(ref.watch(supabaseClientProvider));
});

final isPostLikedProvider = Provider.family<bool, String>((ref, postId) {
  ref.watch(feedProvider);
  return ref.read(feedProvider.notifier).isLiked(postId);
});
