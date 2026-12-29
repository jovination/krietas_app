import '../models/models.dart';

/// A post on a social platform and the page it plays on.
class PostLink {
  const PostLink(this.platform, this.player, {this.cover = ''});

  final Platform platform;
  final Uri player;

  /// The picture of the post, for platforms that keep it at a known place.
  final String cover;

  /// True when both links lead to the same post.
  static bool same(String a, String b) =>
      a == b ||
      switch (of(a)) {
        final p? => p.player == of(b)?.player,
        null => false,
      };

  /// The post a [link] points to, or null when it is something else.
  static PostLink? of(String link) {
    final text = link.trim();
    final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
    if (uri == null ||
        !const {'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    bool on(String site) => uri.host == site || uri.host.endsWith('.$site');
    final path = [
      for (final p in uri.pathSegments)
        if (p.isNotEmpty) p,
    ];
    if (path.isEmpty) return null;
    if (on('instagram.com')) {
      final at = path.indexWhere(const {'p', 'reel', 'reels', 'tv'}.contains);
      if (at < 0 || at > 1 || at + 1 >= path.length) return null;
      final id = path[at + 1];
      if (!RegExp(r'^[\w-]{5,40}$').hasMatch(id)) return null;
      return PostLink(
        Platform.instagram,
        Uri(
          scheme: 'https',
          host: 'www.instagram.com',
          pathSegments: ['p', id, ''],
          // Straight to the post, without the step that asks for their app.
          queryParameters: {'l': '1'},
        ),
      );
    }
    if (on('tiktok.com')) {
      final id = path.last;
      if (path.length < 3 ||
          !const {'video', 'photo'}.contains(path[path.length - 2]) ||
          !RegExp(r'^\d{5,25}$').hasMatch(id)) {
        return null;
      }
      return PostLink(
        Platform.tiktok,
        Uri(scheme: 'https', host: 'www.tiktok.com', pathSegments: path),
      );
    }
    final id = on('youtu.be')
        ? path.first
        : !on('youtube.com')
        ? ''
        : const {'shorts', 'live', 'embed'}.contains(path.first) &&
              path.length > 1
        ? path[1]
        : path.first == 'watch'
        ? uri.queryParameters['v'] ?? ''
        : '';
    if (!RegExp(r'^[\w-]{11}$').hasMatch(id)) return null;
    return PostLink(
      Platform.youtube,
      Uri(
        scheme: 'https',
        host: 'www.youtube-nocookie.com',
        pathSegments: ['embed', id],
        queryParameters: {
          'autoplay': '1',
          'playsinline': '1',
          'rel': '0',
          'fs': '0',
          'controls': '0',
          'disablekb': '1',
          'iv_load_policy': '3',
          'enablejsapi': '1',
          'origin': 'https://krietas.com',
        },
      ),
      cover: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
    );
  }
}
