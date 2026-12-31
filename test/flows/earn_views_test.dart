import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/services/sample_earn.dart';
import 'package:krietas/domain/models/earn.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

/// Finds a video whose views the platform hasn’t shown yet.
class _NoViewsYet extends SampleRepositories {
  _NoViewsYet() : super(delay: Duration.zero);

  @override
  Future<FoundVideo> findVideo(EarnCampaign campaign, String link) async =>
      const FoundVideo(
        views: null,
        likes: 45,
        comments: 6,
        shares: null,
        length: '0:34',
      );
}

void main() {
  setUpAll(loadFonts);

  testWidgets('a short amount keeps its size and stays left', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/earn/talk-krietas/add');
    await r.type('https://www.instagram.com/reel/abc');
    await r.tap('Submit');
    final amount = find.text('TZS 620').first;
    // 52 as designed, not stretched to the width of the card.
    expect(t.getRect(amount).height, lessThan(70));
    expect(t.getRect(amount).left, t.getRect(find.text('Under review')).left);
    await r.close();
  });

  testWidgets('views that are not known yet are not called zero', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/earn/talk-krietas/add', data: _NoViewsYet());
    await r.type('https://www.instagram.com/reel/abc');
    expect(find.text('–'), findsNWidgets(2));
    r.sees('45');
    await r.close();
  });

  for (final link in [
    'https://www.instagram.com/p/C1a-B_c2345/?img_index=1',
    'https://www.instagram.com/reel/C1a-B_c2345/?igsh=x',
    'https://vm.tiktok.com/ZMabcdef1/',
    'https://youtube.com/shorts/dQw4w9WgXcQ',
  ]) {
    testWidgets('sends $link', (t) async {
      final r = Robot(t);
      await r.open(Role.creator, '/c/earn/talk-krietas/add');
      await r.type(link);
      r.sees('620');
      await r.tap('Submit');
      r.sees('Your analytics');
      r.sees('620 views × TZS 1');
      await r.close();
    });
  }

  testWidgets('a creator removes a video and can send another', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/earn/talk-krietas/add');
    await r.type('https://www.instagram.com/reel/abc');
    await r.tap('Submit');
    await r.tap('Remove video');
    r.sees('Remove this video?');
    r.sees('The post stays on Instagram');
    await r.tap('Cancel');
    r.sees('Under review');
    await r.tap('Remove video');
    await r.tap('Remove');
    r.sees('For you');
    GoRouter.of(t.element(find.text('For you').first))
        .go('/c/earn/talk-krietas');
    await r.settle();
    r.sees('Join');
    r.misses('See my video');
    await r.close();
  });

  testWidgets('an approved video can’t be removed, a sent back one can', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/insights');
    await r.tap('See all analytics');
    await r.tap('Show how you find work on Krietas');
    r.sees('Approved, paid to you');
    r.misses('Remove video');
    await r.close();
    final again = Robot(t);
    await again.open(Role.creator, '/c/work');
    await again.tap('Lunchbox ideas');
    again.sees('asked for a fix');
    await again.tap('Remove video');
    again.sees('Remove this video?');
    await again.close();
  });

  test('the API says when views are still being counted', () async {
    Map<String, Object?> video(String id, int? views) => {
      'id': id,
      'campaign_id': 'c',
      'platform': 'instagram',
      'views': views,
      'likes': 45,
      'status': 'review',
    };
    final asked = <String>[];
    final data = ApiRepositories(
      ApiClient(
        Uri.parse('https://test.example/api/v1'),
        MemoryTokenStore((access: 'a', refresh: 'r')),
        client: MockClient((q) async {
          asked.add('${q.method} ${q.url.path}');
          if (q.method == 'DELETE') return http.Response('', 204);
          return http.Response(
            jsonEncode(
              q.url.path.endsWith('/preview')
                  ? {'views': null, 'likes': 45, 'duration_seconds': 34}
                  : {
                      'items': [video('a', null), video('b', 0)],
                      'has_more': false,
                    },
            ),
            200,
          );
        }),
      ),
    );
    final [waiting, none] = await data.myEarnVideos();
    expect(waiting.viewsText, 'Counting views');
    expect(none.viewsText, '0 views');
    expect((waiting.reactedText, none.reactedText), ('–', '0.0%'));
    final found = await data.findVideo(
      SampleEarn.campaigns.first,
      'https://www.instagram.com/reel/abc',
    );
    expect((found.views, found.likes, found.length), (null, 45, '0:34'));
    await data.removeVideo('a');
    expect(asked.last, 'DELETE /api/v1/earn/videos/a');
  });
}
