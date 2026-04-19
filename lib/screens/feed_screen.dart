// lib/screens/feed_screen.dart
//
// FIX 3: Initial loading spinner + pagination loading indicator at list bottom.
// FIX 4: hasMore == false → "You're all caught up" footer, no more API calls.
// FIX 5: Error state with retry button.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/feed_provider.dart';
import '../widgets/post_card.dart';

class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedState = ref.watch(feedProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'Feed',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w800,
            fontSize: 24,
            letterSpacing: -0.5,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Colors.grey.shade200),
        ),
      ),
      body: _buildBody(context, ref, feedState),
    );
  }

  Widget _buildBody(BuildContext context, WidgetRef ref, FeedState feedState) {

    // ── FIX 3: Initial loading spinner ───────────────────────────────────────
    if (feedState.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading feed…', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    // ── FIX 5: Error with empty list ─────────────────────────────────────────
    if (feedState.error != null && feedState.posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 56, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                feedState.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => ref.read(feedProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    // ── Empty feed ────────────────────────────────────────────────────────────
    if (feedState.posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_library_outlined, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('No posts yet.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => ref.read(feedProvider.notifier).refresh(),
              child: const Text('Refresh'),
            ),
          ],
        ),
      );
    }

    // ── Main list ─────────────────────────────────────────────────────────────
    return RefreshIndicator(
      onRefresh: () => ref.read(feedProvider.notifier).refresh(),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollUpdateNotification) {
            final m = notification.metrics;
            // Trigger next page when 300px from the bottom.
            if (m.pixels >= m.maxScrollExtent - 300) {
              ref.read(feedProvider.notifier).fetchMore();
            }
          }
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [

            // ── Post cards ───────────────────────────────────────────────────
            SliverList(
              delegate: SliverChildBuilderDelegate(
                childCount: feedState.posts.length,
                (context, index) => PostCard(post: feedState.posts[index]),
              ),
            ),

            // ── FIX 3: Pagination loading indicator ──────────────────────────
            if (feedState.isLoadingMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 10),
                        Text('Loading more…',
                            style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),

            // ── FIX 4: End-of-list — no more API calls after this ────────────
            if (!feedState.hasMore && feedState.posts.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      '— You\'re all caught up —',
                      style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                    ),
                  ),
                ),
              ),

            const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
          ],
        ),
      ),
    );
  }
}
