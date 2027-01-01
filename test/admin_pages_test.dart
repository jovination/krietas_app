import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/admin.dart';
import 'package:krietas/domain/models/admin_page.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/domain/use_cases/fees.dart';

import 'flows/helpers.dart';

AdminUser _user(int n, {String? name, bool brand = false}) => AdminUser(
  id: 'u$n',
  name: name ?? 'Person $n',
  photo: '',
  brand: brand,
  followers: 1000 - n,
);

/// 10,000 people, 50 on a page.
class _Many extends SampleRepositories {
  _Many() : super(delay: Duration.zero);

  final asked = <AdminSearch>[];
  bool offline = false;

  @override
  Future<AdminPage<AdminUser>> users([AdminSearch search = everything]) async {
    asked.add(search);
    if (offline) throw const ApiException('No');
    if (search.ask['search'] == 'zawadi') {
      return AdminPage([_user(9000, name: 'Zawadi')], total: 1);
    }
    final brands = search.ask['role'] == 'brand';
    final from = (search.page - 1) * 50;
    return AdminPage(
      [
        for (var i = from; i < from + 50; i++)
          _user(i, name: brands ? 'Shop $i' : null, brand: brands),
      ],
      total: brands ? 2000 : 10000,
      more: true,
    );
  }

  @override
  Future<List<String>> topics() async => ['Food', 'Travel'];
}

ApiRepositories _api(
  Object? Function(String path, Map<String, String> query) answer,
) => ApiRepositories(
  ApiClient(
    Uri.parse('https://test.example/api/v1'),
    MemoryTokenStore((access: 'a', refresh: 'r')),
    client: MockClient((r) async {
      final body = answer(
        r.url.path.replaceFirst('/api/v1', ''),
        r.url.queryParameters,
      );
      return http.Response(
        jsonEncode(body ?? {'detail': 'Not found'}),
        body == null ? 404 : 200,
        headers: {'content-type': 'application/json'},
      );
    }),
  ),
);

void main() {
  testWidgets('people come a page at a time and the API searches', (t) async {
    final data = _Many(), r = Robot(t);
    await r.open(Role.admin, '/a/users', data: data);
    expect(data.asked, hasLength(1));
    r.sees('10000 people');
    // Ten show at once; the page of 50 is enough for five taps.
    for (var i = 0; i < 4; i++) {
      await r.tap('Show more', last: true);
    }
    expect(data.asked, hasLength(1));
    await r.tap('Show more', last: true);
    expect(data.asked.last.page, 2);
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, -9000));
    await r.settle();
    r.sees('Person 59');
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, 99999));
    await r.settle();

    await r.tap('Brands');
    expect(data.asked.last.ask, {'role': 'brand'});
    expect(data.asked.last.page, 1);
    r.sees('2000 people');
    r.sees('Shop 0');

    final before = data.asked.length;
    await t.enterText(find.byType(EditableText).first, 'zaw');
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(find.byType(EditableText).first, 'zawadi');
    await r.settle();
    // One question for the whole word.
    expect(data.asked, hasLength(before + 1));
    expect(data.asked.last.ask, {'role': 'brand', 'search': 'zawadi'});
    r.sees('Zawadi');
    r.sees('1 person');
  });

  testWidgets('a search that fails says so and can be tried again', (t) async {
    final data = _Many(), r = Robot(t);
    await r.open(Role.admin, '/a/users', data: data);
    data.offline = true;
    await r.tap('Brands');
    r.sees('That didn’t load. Try again');
    data.offline = false;
    await r.tap('That didn’t load. Try again');
    r.sees('Shop 0');
    expect(find.text('That didn’t load. Try again'), findsNothing);
  });

  testWidgets('the team’s Discover asks for creators in order', (t) async {
    final data = _Many(), r = Robot(t);
    await r.open(Role.admin, '/a/discover', data: data);
    expect(data.asked.single.ask, {
      'role': 'creator',
      'suspended': false,
      'sort': 'trust',
    });
    await r.tap('Travel');
    expect(data.asked.last.ask['topic'], 'Travel');
  });

  test('lists ask for one page and read everything a row shows', () async {
    final asked = <(String, Map<String, String>)>[];
    final data = _api((path, query) {
      asked.add((path, query));
      final row = switch (path) {
        '/admin/lists/projects' => {
          'id': 'p1',
          'status': 'deliverable_submitted',
          'amount_total': 100,
          'creator_payout': 95,
          'campaign_thumbnail_url': 'https://x.test/c.png',
          'creator_avatar_url': 'https://x.test/p.png',
          'work_status': 'REVISION_REQUESTED',
        },
        '/admin/lists/withdrawals' => {
          'id': 'w1',
          'status': 'pending',
          'amount': 5,
          'photo_url': 'https://x.test/w.png',
          'kyc_approved': true,
        },
        '/admin/lists/people' => {
          'user_id': 'u1',
          'role': 'brand',
          'name': 'Azania',
          'kyc_status': 'pending',
          'account_status': 'suspended',
        },
        '/admin/lists/campaigns' => {
          'kind': query['kind'] ?? 'hire',
          'campaign': {'id': 'c1', 'title': 'Lunch', 'status': 'OPEN'},
        },
        _ => null,
      };
      return {
        'items': [?row],
        'total': 120,
        'has_more': true,
        'sums': {'waiting': 7},
      };
    });
    final funds = await data.funds((ask: {'stage': 'held'}, page: 3));
    expect(asked.firstWhere((a) => a.$1.endsWith('projects')).$2, {
      'stage': 'held',
      'page': '3',
      'limit': '50',
    });
    expect((funds.total, funds.more, funds.whole), (120, true, false));
    expect(funds.sum('waiting', (_) => 0), 7);
    expect(funds.single.photo, contains('c.png'));
    expect(funds.single.creatorPhoto, contains('p.png'));
    expect(funds.single.stage, FundStage.waiting);
    expect(funds.single.work, JobStatus.revision);

    final payout = await data.onePayout('w1');
    expect(asked.last.$2['withdrawal_id'], 'w1');
    expect(payout!.checked, 'Approved');
    expect(payout.photo, contains('w.png'));

    final person = (await data.users()).single;
    expect(
      (person.brand, person.kyc, person.suspended),
      (true, Kyc.review, true),
    );

    expect((await data.campaigns()).single.hire!.campaign.title, 'Lunch');
    final earn = await data.campaigns((ask: {'kind': 'earn'}, page: 1));
    expect(earn.single.earn!.title, 'Lunch');
    expect(await data.oneReport('gone'), isNull);
  });

  test('the overview needs no list at all', () async {
    final paths = <String>{};
    final data = _api((path, _) {
      paths.add(path);
      return switch (path) {
        '/admin/lists/figures' => {
          'verified_creators': 12,
          'no_badge': {'creators': 2, 'brands': 1},
          'moved': [
            {'month': '2026-11', 'in': 5, 'out': 1},
            {'month': '2026-12', 'in': 30, 'out': 10},
          ],
          'held_at': [
            {'month': '2026-12', 'amount': 9},
          ],
          'categories': [
            {'name': 'Food', 'part': .5},
          ],
          'not_funded': {'count': 3, 'fees': 400},
          'earn': {'open': 1, 'held': 50},
          'waiting': {
            'checks': 4,
            'check_faces': ['https://x.test/a.png', null],
            'funds': 2,
            'funds_amount': 900,
            'withdrawals': 1,
          },
        },
        '/admin/dashboard/metrics' => {'active_campaigns': 6},
        _ => <String, Object?>{},
      };
    });
    final n = await data.numbers(), w = await data.waiting();
    expect(paths, {
      '/admin/lists/figures',
      '/admin/dashboard/metrics',
      '/admin/dashboard/earnings',
      '/platform/commission-rates',
    });
    expect((n.verifiedCreators, n.openCampaigns, n.heldEarn), (12, 7, 50));
    expect(n.moved, [('Nov', 6), ('Dec', 40)]);
    expect((n.movedIn, n.movedOut), (30, 10));
    expect(n.heldAt, [('Dec', 9)]);
    expect(n.categories, [('Food', .5)]);
    expect(n.notFunded, (3, 400));
    expect(n.noBadge, (3, 2 * 10000 + 50000));
    expect((w.checks, w.funds, w.fundsAmount, w.payouts), (4, 2, 900, 1));
    expect(w.checkFaces.last, isEmpty);
    Fees.now = const Fees();
  });
}
