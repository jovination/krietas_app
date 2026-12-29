import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/services/sample_admin.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/features/profile/views/profile_views.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _entry = 'View public profile';
const _heading = 'Public profile preview';

/// Sample data with one public profile replaced, or taken away when null.
class _Profiles extends SampleRepositories {
  _Profiles(this.replaced) : super(delay: Duration.zero);

  final PublicProfile? replaced;

  @override
  Future<PublicProfile> publicProfile(String id) async =>
      replaced ?? (throw Exception('Public profile unavailable'));
}

GoRouter _router(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold).last));

void main() {
  setUpAll(loadFonts);

  for (final u in SampleAdmin.users.where((u) => !u.brand)) {
    testWidgets('admin opens the public profile of ${u.id} and goes back', (
      t,
    ) async {
      final data = SampleRepositories(delay: Duration.zero);
      final expected = await data.person(u.id);
      final r = Robot(t);
      await r.open(Role.admin, '/a/users/${u.id}', data: data);
      r.sees('Compliance and trust');
      await r.tap(_entry);
      final router = _router(t);
      expect(router.state.uri.path, '/a/users/${u.id}/public-profile');
      r.sees(_heading);
      final cover = t.widget<ProfileCover>(find.byType(ProfileCover));
      expect(cover.person.id, u.id);
      expect(cover.photo, expected.cover ?? expected.photo);
      expect(find.text(expected.name), findsOneWidget);
      r.sees(expected.handle);
      for (final hidden in [
        'Invite',
        'Edit profile',
        'More actions',
        'Lifetime earnings',
        'Balance',
        'Risk flags',
      ]) {
        r.misses(hidden);
      }
      await r.tap('Back');
      expect(router.state.uri.path, '/a/users/${u.id}');
      r.sees('More actions');
      await r.close();
    });
  }

  testWidgets('tabs, share and Message belong to the selected creator', (
    t,
  ) async {
    final data = SampleRepositories(delay: Duration.zero);
    final before = data.chat(Role.admin, 'ben')?.messages.length;
    final r = Robot(t);
    await r.open(Role.admin, '/a/users/ben', data: data, theme: 'dark');
    await r.tap(_entry);
    final router = _router(t);
    expect(
      t.widget<StatRow>(find.byType(StatRow)).stats,
      (await data.publicProfile('ben')).metrics,
    );
    expect(find.byType(WorkGrid), findsOneWidget);
    await r.tap('Stats');
    r.sees('Audience');
    expect(find.byType(FollowersCard), findsOneWidget);
    expect(find.byType(WorkGrid), findsNothing);
    await r.tap('Reviews');
    r.sees('No public reviews available');
    await r.tap('Portfolio');
    expect(find.byType(WorkGrid), findsOneWidget);

    // One round share icon, level with Message.
    final share = find.byWidgetPredicate(
      (w) => w is RoundBtn && w.label == 'Share',
    );
    final message = find.widgetWithText(Btn, 'Message');
    expect(share, findsOneWidget);
    expect(t.getCenter(share).dy, t.getCenter(message).dy);
    expect(t.getSize(message).width, greaterThan(t.getSize(share).width * 3));
    await r.tap('Share');
    r.sees('krietas.com/c/ben');
    router.pop();
    await r.settle();

    await r.tap('Message');
    expect(router.state.uri.path, '/a/chats/ben');
    expect(data.chat(Role.admin, 'ben')?.messages.length, before);
    router.pop();
    await r.settle();
    r.sees(_heading);
    await r.close();
  });

  testWidgets('published reviews show for a creator that has them', (t) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/users/jovination/public-profile');
    await r.tap('Reviews');
    expect(find.byType(ReviewCard), findsWidgets);
    r.misses('No public reviews available');
    await r.close();
  });

  testWidgets('missing details are stated and never borrowed', (t) async {
    final r = Robot(t);
    await r.open(
      Role.admin,
      '/a/users/ben',
      data: _Profiles(
        const PublicProfile(
          Person(id: 'ben', name: 'Ben', handle: '@ben', photo: Photos.ben),
        ),
      ),
    );
    await r.tap(_entry);
    expect(t.widget<StatRow>(find.byType(StatRow)).stats.map((s) => s.$1), [
      '—',
      '—',
      '—',
      '—',
    ]);
    r.sees('No public portfolio available');
    await r.tap('Stats');
    expect(find.text('Unavailable'), findsNWidgets(2));
    await r.tap('Reviews');
    r.sees('No public reviews available');
    await r.close();
  });

  testWidgets('no public profile gives a way back, not another person', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/users/ben', data: _Profiles(null));
    await r.tap(_entry);
    final router = _router(t);
    r.sees('That didn’t load');
    expect(find.byType(ProfileCover), findsNothing);
    r.misses('Message');
    await r.tap('Back');
    expect(router.state.uri.path, '/a/users/ben');
    r.sees('More actions');
    await r.close();
  });

  testWidgets('brand entries and brand preview stay as they were', (t) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/users/azania');
    expect(find.widgetWithText(LinkRow, _entry), findsOneWidget);
    await r.tap(_entry);
    r.sees(_heading);
    expect(find.widgetWithText(Btn, 'Message'), findsOneWidget);
    expect(find.widgetWithText(Btn, 'Share'), findsOneWidget);
    await r.close();
    for (final id in ['caseBar', 'zanzibar', 'kariakoo']) {
      await r.open(Role.admin, '/a/users/$id');
      r.sees('Compliance and trust');
      r.misses(_entry);
      await r.close();
    }
  });

  testWidgets('other roles cannot reach it and keep their own page', (t) async {
    const route = '/a/users/ben/public-profile';
    final r = Robot(t);
    for (final role in [Role.creator, Role.brand, null]) {
      await r.open(role, route);
      expect(_router(t).state.uri.path, isNot(startsWith('/a')));
      r.misses(_heading);
      await r.close();
    }
    await r.open(Role.brand, '/people/ben');
    r.misses(_heading);
    expect(find.widgetWithText(Btn, 'Invite'), findsOneWidget);
    expect(find.widgetWithText(Btn, 'Message'), findsOneWidget);
    await r.close();
    await r.open(Role.creator, '/people/ben');
    r.misses(_heading);
    r.misses('Message');
    // Creators don't see each other until collabs.
    r.misses('Ben');
    r.sees('Only brands can open this');
    await r.close();
  });
}
