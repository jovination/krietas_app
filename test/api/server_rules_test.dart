import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/earn.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/use_cases/fees.dart';
import 'package:krietas/domain/use_cases/find_creators.dart';

/// The app shows what the API decides, and works nothing out by itself.
void main() {
  final asked = <Uri>[];
  ApiRepositories data(Map<String, Object?> answers) => ApiRepositories(
    ApiClient(
      Uri.parse('https://test.example/api/v1'),
      MemoryTokenStore((access: 'a', refresh: 'r')),
      client: MockClient((r) async {
        asked.add(r.url);
        final path = r.url.path.replaceFirst('/api/v1', '');
        return http.Response(
          jsonEncode(
            path == '/me' ? {'id': 'b1', 'role': 'brand'} : answers[path] ?? [],
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
  );
  setUp(asked.clear);
  tearDown(() => Fees.now = const Fees());

  test('the brand home is one answer, in the order of the API', () async {
    final home = await data({
      '/brands/me/home': {
        'creators': [
          {'user_id': 'c1', 'name': 'Asha', 'verified': false},
          {
            'user_id': 'c2',
            'name': 'Juma',
            'verified': true,
            'insights': {'avg_engagement_rate': 4.2},
          },
        ],
        'next': [
          {'kind': 'review_work', 'name': 'Asha', 'deliverable_id': 'd1'},
          {
            'kind': 'fund',
            'name': 'Asha',
            'campaign_id': 'k1',
            'creator_id': 'c1',
            'amount': 63217,
          },
          {
            'kind': 'review_videos',
            'title': 'Talk',
            'earn_campaign_id': 'e1',
            'count': 2,
          },
          {'kind': 'something_new'},
        ],
        'campaigns': [
          {'id': 'k1', 'title': 'Lunch', 'status': 'OPEN'},
        ],
      },
    }).brandHome();
    expect(home.creators.map((c) => c.name), ['Asha', 'Juma']);
    expect(home.creators.last.stats.map((s) => s.$2), contains('ER'));
    expect(home.next.map((n) => (n.title, n.sub, n.route)), [
      ('Review the work', 'From Asha', '/b/deliverables/d1'),
      ('Fund Asha', 'TZS 63,217 to start', '/b/campaigns/k1/fund/c1'),
      ('Review 2 videos', 'Talk', '/b/earn/e1?tab=1'),
    ]);
    expect(home.campaigns.single.campaign.title, 'Lunch');
    expect(asked, hasLength(1));
  });

  test('creators keep the order of the API', () async {
    final people = await data({
      '/creators': {
        'items': [
          {'user_id': 'c1', 'name': 'Hired', 'verified': false},
          {'user_id': 'c2', 'name': 'Checked', 'verified': true},
        ],
        'has_more': false,
      },
    }).creators();
    expect(people.people.map((p) => p.name), ['Hired', 'Checked']);
    expect(asked.single.queryParameters['trusted_first'], 'true');
  });

  test('the API searches creators, and sends one page', () async {
    final page =
        await data({
          '/creators': {
            'items': [
              {'user_id': 'c1', 'name': 'Asha'},
            ],
            'has_more': true,
            'next_cursor': 'more',
            'total': 8000,
          },
        }).creators((
          followers: 10,
          maxFollowers: 50,
          er: 2.5,
          maxEr: null,
          platforms: {Platform.tiktok, Platform.instagram},
          sort: CreatorSort.followers,
          verified: true,
          topic: 'Food',
        ));
    expect((page.people.length, page.total, page.next), (1, 8000, 'more'));
    expect(asked.single.queryParametersAll, {
      'limit': ['40'],
      'sort': ['followers'],
      'with_total': ['true'],
      'min_followers': ['10000'],
      'max_followers': ['50000'],
      'min_engagement': ['2.5'],
      'verified': ['true'],
      'topic': ['Food'],
      'platforms': ['tiktok', 'instagram'],
    });
  });

  test(
    'a project costs what was fixed when the creator was accepted',
    () async {
      final p = await data({
        // The fee went up to 20% afterwards.
        '/platform/commission-rates': {'brand_escrow_fee_percent': 20},
        '/campaigns/k1/applications': [
          {
            'id': 'a1',
            'campaign_id': 'k1',
            'creator_id': 'c1',
            'status': 'ACCEPTED',
            'price_bid': 50000,
          },
        ],
        '/escrow/mine': [
          {
            'id': 'f1',
            'application_id': 'a1',
            'status': 'initiated',
            'amount_total': 50000,
            'brand_service_fee': 5000,
            'checkout_fee': 0,
            'provider_fee': 825,
            'brand_fee_percent': 10,
          },
        ],
        '/creators/c1': {'user_id': 'c1', 'name': 'Asha'},
      }).proposal('k1', 'c1');
      final cost = p!.cost;
      expect(
        (cost.total, cost.fromWallet, cost.checkoutFee, cost.rate),
        (55825, 55000, 825, 10),
      );
    },
  );

  test('money from a brand shows its logo', () async {
    final wallet = await data({
      '/creators/me/earnings': <String, Object?>{},
      '/kyc/me': <String, Object?>{},
      '/me/payment-destination': <String, Object?>{},
      '/platform/commission-rates': <String, Object?>{},
      '/escrow/mine': [
        {
          'id': 'f1aaaaaa',
          'status': 'released',
          'brand_name': 'krietas.com',
          'brand_logo_url': 'https://test.example/logo.png',
          'creator_payout': 970,
          'amount_total': 1000,
          'released_at': '2026-08-12T01:43:00Z',
        },
      ],
    }).wallet();
    expect(wallet.moves.single.party, 'krietas.com');
    expect(wallet.moves.single.photo, contains('logo.png'));
  });

  test('views cost what the API answers', () async {
    final cost =
        await data({
          '/earn/quote': {
            'budget': 100000,
            'service_fee': 12000,
            'service_fee_percent': 12,
            'checkout_fee': 1700,
          },
        }).earnCost(
          EarnCampaign(
            id: 'e1',
            title: 'Talk',
            photo: '',
            brand: const Person(id: 'b1', name: 'B', handle: '', photo: ''),
            closes: DateTime(2027),
            brief: '',
            views: 100000,
            creators: 2,
            platforms: const [Platform.tiktok],
          ),
        );
    expect((cost.total, cost.fromWallet, cost.rate), (113700, 112000, 12));
    expect(asked.last.queryParameters['views'], '100000');
  });

  test('limits come from the API, and an older one changes nothing', () async {
    await data({'/platform/commission-rates': <String, Object?>{}}).rates();
    expect((Deposits.minimum, Fees.now.reviewDays), (1000, 3));
    await data({
      '/platform/commission-rates': {
        'min_deposit': 5000,
        'max_deposit': 9000,
        'min_withdrawal': 20000,
        'min_views': 2000,
        'review_days': 5,
        'price_per_view': 2,
      },
    }).rates();
    expect((Deposits.minimum, Deposits.maximum), (5000, 9000));
    expect(Withdrawals.minimum, 20000);
    expect(
      (Fees.now.minViews, Fees.now.reviewDays, Fees.now.perView),
      (2000, 5, 2),
    );
  });
}
