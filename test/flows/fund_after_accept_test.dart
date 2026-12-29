// Money is only asked for after the brand accepted a proposal.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/features/profile/views/profile_views.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<SampleRepositories> _nobodyAccepted() async {
  final d = SampleRepositories(delay: Duration.zero);
  for (final c in await d.brandCampaigns()) {
    for (final p in await d.proposals(c.id)) {
      if (p.hired) await d.setProposal(p, ProposalStage.pending);
    }
  }
  return d;
}

/// One accepted creator whose funds were never added.
ApiRepositories _server({required String campaign, required String funds}) =>
    ApiRepositories(
      ApiClient(
        Uri.parse('https://test.invalid/api/v1'),
        MemoryTokenStore((access: 'a', refresh: 'r')),
        client: MockClient((q) async {
          final application = {
            'id': 'a1',
            'campaign_id': 'c1',
            'creator_id': 'p1',
            'status': 'ACCEPTED',
            'price_bid': 300000,
          };
          final body = switch (q.url.path.replaceFirst('/api/v1', '')) {
            '/campaigns/mine' => [
              {'id': 'c1', 'title': 'Old one', 'status': campaign},
            ],
            '/applications/brand' ||
            '/campaigns/c1/applications' => [application],
            '/escrow/mine' => [
              {
                'id': 'e1',
                'application_id': 'a1',
                'status': funds,
                'amount_total': 300000,
              },
            ],
            '/creators/p1' => {'user_id': 'p1', 'name': 'Ada'},
            '/deliverables/brand' => <Object>[],
            _ => {'items': <Object>[]},
          };
          return http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );

Future<List<String>> _asks(ApiRepositories d) async => [
  for (final n in (await d.brandHome()).next) n.title,
];

void main() {
  setUpAll(loadFonts);

  test('home asks for funds only while the campaign runs', () async {
    expect(await _asks(_server(campaign: 'OPEN', funds: 'initiated')), [
      'Fund Ada',
    ]);
    expect(
      await _asks(_server(campaign: 'CLOSED', funds: 'initiated')),
      isEmpty,
    );
    expect(await _asks(_server(campaign: 'OPEN', funds: 'funded')), isEmpty);
  });

  test('a cancelled project is no longer hired and asks for nothing', () async {
    final d = _server(campaign: 'OPEN', funds: 'cancelled');
    expect(await _asks(d), isEmpty);
    expect(await d.proposals('c1'), isEmpty);
  });

  testWidgets('nothing asks for funds before a proposal is accepted', (
    t,
  ) async {
    final d = await _nobodyAccepted();
    final r = Robot(t);
    await r.open(Role.brand, '/b/campaigns/ramadan', data: d);
    r.sees('0 of 3');
    await r.tap('Funding');
    r.sees('No funds needed yet');
    r.misses('Add funds');
    r.misses('Project funds held');
    await r.tap('See proposals');
    r.sees('Applications');
    await r.close();
    expect(
      (await d.brandHome()).next.where((n) => n.title.startsWith('Fund ')),
      isEmpty,
    );
  });

  testWidgets('the payment page of an open proposal has nothing to pay', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(
      Role.brand,
      '/b/campaigns/ramadan/fund/ben',
      data: SampleRepositories(delay: Duration.zero),
    );
    r.sees('No funds needed yet');
    expect(find.textContaining('Pay TSH'), findsNothing);
    await r.close();
  });

  testWidgets('billing says to accept a proposal first', (t) async {
    final r = Robot(t);
    await r.open(Role.brand, '/b/billing', data: await _nobodyAccepted());
    await r.tap('Add funds');
    r.sees('Accept a proposal first, then add the funds');
    await r.close();
  });

  testWidgets('an accepted creator is hired and can be funded later', (
    t,
  ) async {
    final d = SampleRepositories(delay: Duration.zero);
    final r = Robot(t);
    await r.open(Role.brand, '/b/campaigns/ramadan', data: d);
    r.sees('2 of 3');
    await r.tap('People');
    await r.tap('Ben');
    await r.tap('Accept');
    r.sees('Ben is hired');
    await r.tap('Later');
    r.sees('3 of 3');
    expect((await d.proposal('ramadan', 'ben'))!.stage, ProposalStage.accepted);
    await r.close();
  });

  testWidgets('followers are drawn as a line, also when nothing changed', (
    t,
  ) async {
    final now = DateTime.now();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: Scaffold(
          body: FollowersCard('2.9K', [
            for (var i = 20; i >= 0; i--)
              (now.subtract(Duration(days: i * 2)), 2900),
          ]),
        ),
      ),
    );
    await t.pumpAndSettle();
    final line = t.widget<CurveChart>(find.byType(CurveChart));
    expect(line.points.length, greaterThan(1));
    expect(line.points.map((p) => p.$2).toSet(), {.5});
    expect(find.textContaining('No change since'), findsOneWidget);
    expect(find.byType(BarsChart), findsNothing);
    expect(t.takeException(), isNull);
  });
}
