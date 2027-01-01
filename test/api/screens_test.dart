// Opens the pages of every role with real answers from a running test API.
// Runs only with:
// flutter test test/api --dart-define=KRIETAS_TEST_API=http://127.0.0.1:8765/api/v1
//     --dart-define=ROLE=creator
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:krietas/app/app.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import '../flows/helpers.dart';

const _api = String.fromEnvironment('KRIETAS_TEST_API');
const _only = String.fromEnvironment('ROLE');

/// Where the words of every page are written, to read them afterwards.
const _out = String.fromEnvironment('OUT');

/// Words that only belong to the made-up people of the design.
final _made = RegExp(
  'Jovination|Case Bar|Lime case|Zuhura|27 Dec|18 Dec|Opening link',
);

/// The widget of an overflow, which the message alone does not name.
String _where(FlutterErrorDetails e) =>
    RegExp(r'lib/ui/\S+')
        .allMatches(e.toString())
        .map((m) => ' ${m[0]}')
        .take(2)
        .join();

Future<ApiRepositories> _signIn(String who) async {
  if (who.isEmpty) {
    return ApiRepositories(ApiClient(Uri.parse(_api), MemoryTokenStore()));
  }
  final answer = await http.get(Uri.parse('$_api/qa/token/$who'));
  final t = jsonDecode(answer.body) as Map;
  return ApiRepositories(
    ApiClient(
      Uri.parse(_api),
      MemoryTokenStore((
        access: t['access_token'] as String,
        refresh: t['refresh_token'] as String,
      )),
    ),
  );
}

Future<List<Chat>> _chats(ApiRepositories d, Role role) async {
  for (var i = 0; i < 40 && !d.messages.loaded; i++) {
    d.messages.chats(role);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return d.messages.chats(role);
}

Future<List<String>> _guest(ApiRepositories d) async => [
  '/welcome',
  '/guest',
  '/guest/campaigns',
  for (final c in (await d.open()).take(2)) '/guest/campaigns/${c.id}',
  '/login',
  '/sign-up',
];

/// Pages of a brand without any campaign yet.
Future<List<String>> _new(ApiRepositories d) async => [
  for (final p in const [
    '', '/menu', '/campaigns', '/deliverables', '/hired', '/verification', //
    '/analytics', '/billing', '/payments', '/profile', '/chats',
    '/notifications', '/earn/new', '/post',
  ])
    '/b$p',
];

Future<List<String>> _creator(ApiRepositories d) async {
  final campaigns = await d.open(), jobs = await d.jobs();
  final earn = await d.earnCampaigns();
  return [
    for (final p in const [
      '', '/menu', '/campaigns', '/applications', '/work', '/earnings', //
      '/transactions', '/withdrawals', '/payments', '/withdraw', '/profile',
      '/profile/edit', '/profile/price', '/portfolio/add', '/reviews',
      '/insights', '/earn', '/create', '/settings', '/settings/name',
      '/verification', '/verification/edit', '/socials', '/badge',
      '/badge/pay', '/invite', '/invite/links', '/chats', '/new-message',
      '/notifications', '/discover', '/search', '/settings/email',
      '/settings/two-step', '/settings/passkeys', '/settings/apps',
      '/settings/alerts', '/settings/appearance', '/settings/delete',
    ])
      '/c$p',
    for (final c in campaigns.take(2)) ...[
      '/c/campaigns/${c.id}',
      '/c/campaigns/${c.id}/apply',
      '/c/campaigns/${c.id}/story',
      '/people/${c.brand.id}',
    ],
    for (final j in jobs.take(4)) ...[
      '/c/work/${j.campaign.id}',
      if (j.isWork) '/c/work/${j.campaign.id}/submit',
    ],
    for (final c in earn.take(5)) ...[
      '/c/earn/${c.id}',
      '/c/earn/${c.id}/add',
      '/c/earn/${c.id}/video',
    ],
    for (final c in (await _chats(d, Role.creator)).take(2)) '/c/chats/${c.id}',
  ];
}

Future<List<String>> _brand(ApiRepositories d) async {
  final campaigns = await d.brandCampaigns();
  final earn = await d.earnCampaigns();
  return [
    for (final p in const [
      '', '/menu', '/campaigns', '/deliverables', '/hired', '/verification', //
      '/verification/edit',
      '/analytics',
      '/billing',
      '/billing/wallet',
      '/payments',
      '/profile',
      '/profile/edit', '/create', '/post', '/settings', '/settings/name',
      '/badge', '/invite', '/invite/links', '/chats', '/new-message',
      '/notifications', '/discover', '/search', '/earn/new',
    ])
      '/b$p',
    for (final c in campaigns.take(6)) ...[
      '/b/campaigns/${c.id}',
      '/b/campaigns/${c.id}/edit',
      '/b/campaigns/${c.id}/applications',
    ],
    for (final x in (await d.deliveries()).take(3)) '/b/deliverables/${x.id}',
    for (final c in earn.take(8)) ...[
      '/b/earn/${c.id}',
      '/b/earn/${c.id}/analytics',
    ],
    for (final v in (await d.earnVideos()).take(4)) '/b/earn/video/${v.id}',
    for (final c in (await _chats(d, Role.brand)).take(2)) '/b/chats/${c.id}',
  ];
}

Future<List<String>> _admin(ApiRepositories d) async {
  List<String> each<T>(String path, List<T> all, String Function(T) id) => [
    for (final x in all.take(3)) '/a/$path/${id(x)}',
  ];
  final users = await d.users();
  return [
    for (final p in const [
      '', '/menu', '/reviews', '/users', '/campaigns', '/earn', //
      '/applications', '/deliverables', '/funds', '/withdrawals',
      '/withdrawals/wallet',
      '/transactions',
      '/earnings',
      '/reports',
      '/messages',
      '/referrals',
      '/referrals/sources', '/analytics', '/insights', '/activity', '/budgets',
      '/friday', '/agents', '/ai-reports', '/knowledge', '/ai-setup', '/leads',
      '/email', '/email/new', '/platform', '/platform/fees', '/platform/badge',
      '/platform/rewards', '/platform/limits', '/platform/join',
      '/platform/sync', '/provider', '/admins', '/settings', '/discover',
      '/search', '/chats', '/new-message', '/notifications', '/earn/new',
    ])
      '/a$p',
    for (final u in [
      ...users.where((u) => !u.brand).take(2),
      ...users.where((u) => u.brand).take(1),
    ]) ...[
      '/a/users/${u.id}',
      '/a/users/${u.id}/edit',
      '/a/users/${u.id}/public-profile',
    ],
    ...each('reviews', await d.checks(), (x) => x.userId),
    ...each(
      'campaigns',
      (await d.campaigns()).map((x) => x.hire).nonNulls.toList(),
      (x) => x.id,
    ),
    ...each('funds', await d.funds(), (x) => x.id),
    ...each('withdrawals', await d.payouts(), (x) => x.id),
    ...each('reports', await d.reports(), (x) => x.id),
    ...each('leads', await d.leads(), (x) => x.id),
    ...each('email', await d.mail(), (x) => x.id),
    ...each('earn', await d.earnCampaigns(), (x) => x.id),
    ...each('earn/video', await d.earnVideos(), (x) => x.id),
  ];
}

void main() {
  if (_api.isEmpty) return;
  setUpAll(loadFonts);
  for (final (name, role, who, pages) in [
    ('guest', null, '', _guest),
    ('new', Role.brand, 'newbrand', _new),
    ('creator', Role.creator, 'asha', _creator),
    ('brand', Role.brand, 'brand', _brand),
    ('admin', Role.admin, 'admin', _admin),
  ]) {
    if (_only.isNotEmpty && !_only.split(',').contains(name)) continue;
    testWidgets('$name pages show what the API sends', (t) async {
      HttpOverrides.global = null;
      t.view
        ..physicalSize = const Size(402, 874)
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(top: 62, bottom: 34);
      addTearDown(t.view.reset);
      final (data, routes) = (await t.runAsync(() async {
        final data = await _signIn(who);
        if (role != null) await data.me(role);
        return (data, await pages(data));
      }))!;
      final wrong = <String>[], said = <String>[], words = StringBuffer();
      var at = '';
      data.problems.listen((p) => said.add('$at: $p'));
      final report = FlutterError.onError;
      FlutterError.onError = (e) => wrong.add(
        '$at: ${e.exceptionAsString().split('\n').take(3).join(' ')}'
        '${_where(e)}',
      );
      await t.pumpWidget(
        KrietasApp(
          settings: MemorySettings(role),
          repositories: data,
          start: routes.first,
          uploads: FixtureUploads(),
          exports: FixtureExports(),
          previews: FixturePreviews(),
        ),
      );
      Iterable<String> texts() => t
          .widgetList<Text>(find.byType(Text))
          .map((x) => x.data ?? x.textSpan!.toPlainText());
      for (at in routes) {
        final page = find.byType(Overlay).evaluate().last;
        // Leaves the page first: two of one kind would share their state.
        GoRouter.of(page)
            .go(role == null ? '/welcome' : '/${at[1]}/settings/appearance');
        await t.pump(const Duration(milliseconds: 600));
        GoRouter.of(find.byType(Overlay).evaluate().last).go(at);
        await t.pump();
        // Until nothing is loading any more.
        for (var i = 0; i < 60; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await t.pump(const Duration(milliseconds: 120));
          final busy = t
              .widgetList<Skeleton>(find.byType(Skeleton))
              .any((s) => s.active);
          if (i > 1 && !busy) break;
          if (i == 59) wrong.add('$at: still loading');
        }
        await t.pump(const Duration(milliseconds: 600));
        final all = texts().toList();
        words.writeln('## $at\n${all.join(' | ')}\n');
        for (final bad in const [
          'That didn’t load',
          'Already gone',
          'You’re offline',
          'null',
          'NaN',
        ]) {
          if (all.any((x) => x == bad || x.contains(' $bad'))) {
            wrong.add('$at: "$bad"');
          }
        }
        for (final x in all.where(_made.hasMatch)) {
          wrong.add('$at: made up "$x"');
        }
      }
      if (_out.isNotEmpty) {
        File('$_out/$name.txt').writeAsStringSync('$words');
      }
      FlutterError.onError = report;
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 40));
      expect([...wrong, ...said], isEmpty, reason: wrong.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
