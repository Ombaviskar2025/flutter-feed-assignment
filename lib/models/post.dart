// lib/models/post.dart

class Post {
  final String id;
  final DateTime createdAt;
  final String? mediaThumbUrl;
  final String? mediaMobileUrl;
  final String? mediaRawUrl;
  final int likeCount;

  const Post({
    required this.id,
    required this.createdAt,
    this.mediaThumbUrl,
    this.mediaMobileUrl,
    this.mediaRawUrl,
    required this.likeCount,
  });

  factory Post.fromJson(Map<String, dynamic> json) => Post(
        id: json['id'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        mediaThumbUrl: json['media_thumb_url'] as String?,
        mediaMobileUrl: json['media_mobile_url'] as String?,
        mediaRawUrl: json['media_raw_url'] as String?,
        likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      );

  Post copyWith({
    int? likeCount,
    String? mediaThumbUrl,
    String? mediaMobileUrl,
    String? mediaRawUrl,
  }) =>
      Post(
        id: id,
        createdAt: createdAt,
        mediaThumbUrl: mediaThumbUrl ?? this.mediaThumbUrl,
        mediaMobileUrl: mediaMobileUrl ?? this.mediaMobileUrl,
        mediaRawUrl: mediaRawUrl ?? this.mediaRawUrl,
        likeCount: likeCount ?? this.likeCount,
      );
}
