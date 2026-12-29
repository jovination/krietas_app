import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/features/profile/views/profile_views.dart';

import 'helpers.dart';

const _cdn = 'https://scontent-lga3-1.cdninstagram.com/v/a.jpg?oe=1';
const _reel = 'https://www.instagram.com/reel/abc/';

Map<String, Object?> _account(String platform, int followers, double er) => {
  'platform': platform,
  'username': 'ada',
  'status': 'connected',
  'followers': followers,
  'engagement_rate': er,
  'avg_views': 1000,
  'profile_url': 'https://example.com/$platform/ada',
};

Map<String, Object?> _post(String platform, int likes, [String? url]) => {
  'platform': platform,
  'thumbnail_url': _cdn,
  'url': url ?? 'https://example.com/$platform/$likes',
  'likes': likes,
  'caption': likes == 105 ? 'My desk #setup #fyp today' : '#only #tags',
  'comments': 3,
};

ApiRepositories _api({bool insights = true}) {
  final numbers = {
    'accounts': [
      _account('instagram', 9000, 4),
      _account('tiktok', 1000, 6),
      {..._account('youtube', 50, 9), 'status': 'error'},
    ],
    'top_content': [
      _post('instagram', 10, _reel),
      for (var i = 0; i < 6; i++) _post('tiktok', 100 + i),
    ],
    if (insights)
      'daily_analytics': [
        {'date': '2026-11-01', 'followers': 8000},
        {'date': '2026-12-01', 'followers': 10000},
      ],
  };
  final answers = <String, Object>{
    '/creators/ada': {
      'user_id': 'ada',
      'name': 'Ada',
      'username': 'ada',
      'followers': 10000,
      'price_min': 200000,
      'price_max': 700000,
      'bio': 'I film food.',
      'categories': ['Food', 'Tech'],
      'completed_gigs': 2,
      'rating_avg': 5,
    },
    '/creators/ada/portfolio': [
      {'id': '1', 'image_url': 'https://krietas.com/a.jpg'},
      {'id': '2', 'url': _reel, 'description': 'My reel'},
      {'id': '3', 'url': 'https://www.tiktok.com/@ada/video/1'},
      {'id': '4', 'url': '', 'image_url': ''},
    ],
    if (insights) '/creators/ada/insights': numbers,
    '/creators/ada/content': numbers,
    '/creators/ada/reviews': [
      {'reviewer_id': 'b1', 'rating': 5, 'feedback': 'Quick and kind.'},
    ],
    '/brands/b1': {'user_id': 'b1', 'name': 'Duka'},
  };
  return ApiRepositories(
    ApiClient(
      Uri.parse('https://test.invalid/api/v1'),
      MemoryTokenStore((access: 'a', refresh: 'r')),
      client: MockClient((q) async {
        final body = answers[q.url.path.replaceFirst('/api/v1', '')];
        return http.Response(
          jsonEncode(body ?? {'detail': 'No'}),
          body == null ? 403 : 200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
  );
}

void main() {
  test('a brand gets the posts, numbers and reviews of a creator', () async {
    final p = await _api().publicProfile('ada');
    expect(p.accounts.map((a) => a.platform), [
      Platform.instagram,
      Platform.tiktok,
    ]);
    expect(p.accounts.first.link, 'https://example.com/instagram/ada');
    expect(p.person.er, isNotNull);
    expect(p.posts.map((a) => a.posts.length), [1, 4]);
    expect(p.top.first.likes, '105');
    // Captions come without their hashtags.
    expect(p.top.map((w) => w.title), ['My desk today', 'TikTok post']);
    expect(p.averageViews, '1K');
    expect(p.history.map((d) => d.$2), [8000, 10000]);
    expect(p.person.makes, ['Food', 'Tech']);
    expect(p.reviews.single.title, 'Duka');
  });

  test('work that is only a link never counts as a picture', () async {
    final work = (await _api().publicProfile('ada')).person.portfolio;
    expect(work, hasLength(3));
    expect(work[0].photo, 'https://krietas.com/a.jpg');
    // The post is known, so its picture is used.
    expect(work[1].photo, contains('/media/social-thumbnail?'));
    expect(work[1].link, _reel);
    expect(work[2].photo, isEmpty);
    expect(work[2].link, contains('tiktok.com'));
  });

  test('pictures of platforms come through the server', () async {
    final photo = (await _api().publicProfile('ada'))
        .posts
        .first
        .posts[0]
        .photo;
    final uri = Uri.parse(photo);
    expect(uri.host, 'test.invalid');
    expect(uri.queryParameters['url'], _cdn);
    expect(uri.queryParameters['post_url'], _reel);
  });

  test('the profile still opens when the history is not allowed', () async {
    final p = await _api(insights: false).publicProfile('ada');
    expect(p.history, isEmpty);
    expect(p.accounts, hasLength(2));
  });

  testWidgets('a brand reads the work and the stats of a creator', (t) async {
    final r = Robot(t);
    await r.open(Role.brand, '/people/alice');
    r.sees('Best work');
    await r.tap('TikTok');
    expect(
      t.widget<WorkGrid>(find.byType(WorkGrid)).work.first.title,
      'Breakfast shoot',
    );
    await r.tap('Stats');
    for (final s in ['TSH 200K – 700K', 'Average views', '41K', '15K']) {
      r.sees(s);
    }
    expect(find.byType(FollowersCard), findsOneWidget);
    expect(find.byType(TopPosts), findsOneWidget);
    r.sees('Travel');
    await r.close();
  });
}
