import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  publicProfileFlows();
  test('published metrics belong to the requested creator', () async {
    final repo = SampleRepositories(delay: Duration.zero);
    for (final (id, rating, gigs) in [
      ('jovination', '4.9', '11'),
      ('alice', '4.9', '18'),
      ('ben', '4.6', '5'),
      ('jack', '4.7', '7'),
      ('neema', '—', '11'),
    ]) {
      final profile = await repo.publicProfile(id);
      expect(profile.metrics.map((s) => s.$2), [
        'Followers',
        'ER',
        'Rating',
        'Gigs done',
      ]);
      expect(profile.metrics[2].$1, rating);
      expect(profile.metrics.last.$1, gigs);
      expect(profile.reviews.isNotEmpty, id == 'jovination');
    }
    await expectLater(repo.publicProfile('unknown-id'), throwsException);
  });
  test('brand public campaigns follow current publication status', () async {
    final repo = SampleRepositories(delay: Duration.zero);
    final public = await repo.publicProfile('azania');
    expect(public.openCampaigns.map((c) => c.id), [
      'ramadan',
      'slow-sunday',
      'family-table',
    ]);
    final campaign = (await repo.brandCampaign('ramadan'))!;
    await repo.saveCampaign(campaign.copyWith(stage: CampaignStage.closed));
    expect(
      (await repo.publicProfile('azania')).openCampaigns.map((c) => c.id),
      ['slow-sunday', 'family-table'],
    );
  });

  testWidgets('large-text metrics wrap and announce a missing rating', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: const StatRow([
                  ('41K', 'Followers'),
                  ('6.1%', 'ER'),
                  ('—', 'Rating'),
                  ('11', 'Gigs done'),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      t.getTopLeft(find.text('Rating')).dy,
      greaterThan(t.getTopLeft(find.text('Followers')).dy),
    );
    expect(find.bySemanticsLabel(RegExp('Unavailable')), findsOneWidget);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });
}

void publicProfileFlows() {
  testWidgets(
    'brand sees creator metrics, tabs, and its own messaging actions',
    (t) async {
      final r = Robot(t);
      await r.open(Role.brand, '/people/neema', theme: 'dark');
      expect(t.widget<StatRow>(find.byType(StatRow)).stats, [
        ('41K', 'Followers'),
        ('6.1%', 'ER'),
        ('—', 'Rating'),
        ('11', 'Gigs done'),
      ]);
      r.sees('Invite');
      final router = GoRouter.of(t.element(find.byType(StatRow)));
      await r.tap('Reviews');
      r.sees('No public reviews available');
      await r.tap('Stats');
      r.sees('Audience');
      await r.tap('Portfolio');
      await r.tap('Message');
      expect(router.state.uri.path, '/b/chats/neema');
      await r.close();
    },
  );

  testWidgets(
    'creator reads brand About, Reviews, campaigns and messages the brand',
    (t) async {
      final r = Robot(t);
      await r.open(Role.creator, '/people/azania');
      r.misses('Edit profile');
      r.misses('Public profile preview');
      final router = GoRouter.of(t.element(find.byType(StatRow)));
      expect(t.widget<StatRow>(find.byType(StatRow)).stats, [
        ('TZS 24.6M', 'Budget spent'),
        ('12', 'Campaigns'),
        ('31', 'Hired creators'),
      ]);
      await t.scrollUntilVisible(
        find.text('Reviews'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await r.settle();
      final row = t.widget<LinkRow>(
        find.byWidgetPredicate((w) => w is LinkRow && w.title == 'Reviews'),
      );
      expect(row.onTap, isNull);
      expect(row.sub, '4.8 out of 5');
      r.sees('azaniafoods.co.tz');
      r.sees('Open campaigns');
      await t.scrollUntilVisible(
        find.text('Message'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await r.settle();
      await r.tap('Share');
      r.sees('Copy link');
      router.pop();
      await r.settle();
      await r.tap('Message');
      expect(router.state.uri.path, '/c/chats/azania');
      await r.close();
    },
  );

  testWidgets('admin opens public preview and returns to operational detail', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/users/azania', theme: 'dark');
    r.sees('Compliance and trust');
    r.sees('Lifetime spend');
    final router = GoRouter.of(t.element(find.text('Compliance and trust')));
    await r.tap('View public profile');
    r.sees('Public profile preview');
    expect(router.state.uri.path, '/a/users/azania/public-profile');
    for (final private in [
      'Lifetime spend',
      'Held for projects',
      'Risk flags',
      'More actions',
      'Edit profile',
    ]) {
      r.misses(private);
    }
    await r.tap('Message');
    expect(router.state.uri.path, '/a/chats/azania');
    router.pop();
    await r.settle();
    await r.tap('Ramadan breakfast stories');
    expect(router.state.uri.path, '/a/public/ramadan');
    r.misses('Apply to campaign');
    router.pop();
    await r.settle();
    await t.scrollUntilVisible(
      find.text('Public profile preview'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await r.settle();
    await r.tap('Back');
    expect(router.state.uri.path, '/a/users/azania');
    r.sees('More actions');
    await r.close();
  });

  testWidgets(
    'admin can message a creator and brands retain their owner profile',
    (t) async {
      final r = Robot(t);
      await r.open(Role.admin, '/people/ben');
      r.misses('Invite');
      r.sees('4.6');
      final router = GoRouter.of(t.element(find.byType(StatRow)));
      await r.tap('Message');
      expect(router.state.uri.path, '/a/chats/ben');
      await r.close();
      await r.open(Role.brand, '/b/profile');
      r.sees('Edit profile');
      r.misses('Public profile preview');
      await r.close();
    },
  );
}
