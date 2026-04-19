// lib/screens/detail_screen.dart
//
// Tiered Image Loading Strategy:
//  Layer 1 — Thumbnail (media_thumb_url)
//    Displayed instantly via the Hero animation. Already in CachedNetworkImage
//    memory cache from the feed. Zero network cost.
//
//  Layer 2 — Mobile full (media_mobile_url, 1080×1080)
//    Fetched asynchronously in the background. Fades in over the thumbnail
//    using AnimatedOpacity when fully loaded.
//
//  Layer 3 — Raw high-res (media_raw_url)
//    Downloaded ONLY when the user explicitly taps "Download High-Res".
//    Uses DefaultCacheManager so it's cached to disk and not loaded into UI.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import '../models/post.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.post});

  final Post post;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  // Tiered image state
  bool _mobileImageLoaded = false;

  // Download state
  bool _isDownloading = false;
  bool _downloadComplete = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Post',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          // ── Image area ─────────────────────────────────────────────────
          Expanded(child: _buildTieredImage()),

          // ── Download button ─────────────────────────────────────────────
          _buildDownloadButton(),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Tiered Image
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildTieredImage() {
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        // ── Layer 1: Thumbnail via Hero (from feed cache, zero load time) ──
        Hero(
          tag: 'post_thumb_${widget.post.id}',
          child: widget.post.mediaThumbUrl != null
              ? CachedNetworkImage(
                  imageUrl: widget.post.mediaThumbUrl!,
                  fit: BoxFit.contain,
                )
              : const SizedBox.shrink(),
        ),

        // ── Layer 2: Mobile-res image (async fetch, fades in) ─────────────
        if (widget.post.mediaMobileUrl != null)
          AnimatedOpacity(
            opacity: _mobileImageLoaded ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeIn,
            child: CachedNetworkImage(
              imageUrl: widget.post.mediaMobileUrl!,
              fit: BoxFit.contain,
              imageBuilder: (context, imageProvider) {
                // Notify parent to fade in once the image is decoded.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !_mobileImageLoaded) {
                    setState(() => _mobileImageLoaded = true);
                  }
                });
                return Image(image: imageProvider, fit: BoxFit.contain);
              },
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),

        // Loading indicator while mobile image fetches
        if (!_mobileImageLoaded)
          const Positioned(
            bottom: 16,
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white54),
            ),
          ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Download High-Res Button
  // Only fetches media_raw_url on explicit user tap.
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildDownloadButton() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor:
                  _downloadComplete ? Colors.green.shade700 : Colors.white,
              foregroundColor:
                  _downloadComplete ? Colors.white : Colors.black87,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed:
                (_isDownloading || _downloadComplete) ? null : _downloadRaw,
            icon: _isDownloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.grey),
                  )
                : Icon(_downloadComplete
                    ? Icons.check_circle_outline
                    : Icons.download_rounded),
            label: Text(
              _isDownloading
                  ? 'Downloading…'
                  : _downloadComplete
                      ? 'High-Res Downloaded'
                      : 'Download High-Res',
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }

  // ── Fetch raw image to disk cache on explicit request only ───────────────
  Future<void> _downloadRaw() async {
    if (widget.post.mediaRawUrl == null) return;

    setState(() => _isDownloading = true);
    try {
      // Downloads and caches to disk. Does NOT decode into RAM/UI.
      await DefaultCacheManager().getSingleFile(widget.post.mediaRawUrl!);

      if (mounted) {
        setState(() {
          _isDownloading = false;
          _downloadComplete = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('High-res image downloaded successfully.'),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDownloading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Download failed: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }
}
