import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/app/app.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/admin_numbers.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  final made = _made();
  const pages = {
    Role.creator: [
      '',
      '/menu',
      '/campaigns',
      '/campaigns/x',
      '/campaigns/x/apply',
      '/campaigns/x/story',
      '/applications',
      '/work',
      '/work/x',
      '/work/x/submit',
      '/earnings',
      '/transactions',
      '/withdrawals',
      '/payments',
      '/withdraw',
      '/profile',
      '/profile/edit',
      '/price',
      '/portfolio/add',
      '/reviews',
      '/insights',
      '/earn',
      '/earn/x',
      '/earn/x/add',
      '/earn/x/video',
      '/create',
      '/settings',
      '/settings/name',
      '/verification',
      '/verification/edit',
      '/socials',
      '/badge',
      '/badge/pay',
      '/invite',
      '/links',
      '/chats',
      '/chats/x',
      '/new-message',
      '/notifications',
      '/discover',
      '/search',
      '/settings/email',
      '/settings/two-step',
      '/settings/blocked',
      '/settings/passkeys',
      '/settings/apps',
      '/settings/alerts',
      '/settings/appearance',
      '/settings/delete',
    ],
    Role.brand: [
      '',
      '/menu',
      '/campaigns',
      '/campaigns/x',
      '/campaigns/x/edit',
      '/campaigns/x/applications',
      '/deliverables',
      '/deliverables/x',
      '/hired',
      '/verification',
      '/verification/edit',
      '/analytics',
      '/billing',
      '/billing/wallet',
      '/billing/wallet/deposit',
      '/billing/wallet/withdraw',
      '/payments',
      '/profile',
      '/profile/edit',
      '/create',
      '/post',
      '/settings',
      '/settings/name',
      '/badge',
      '/badge/pay',
      '/invite',
      '/links',
      '/chats',
      '/notifications',
      '/discover',
      '/search',
      '/earn/new',
      '/earn/x',
      '/earn/x/pay',
      '/earn/video/x',
    ],
    Role.admin: [
      '',
      '/menu',
      '/reviews',
      '/reviews/x',
      '/users',
      '/users/x',
      '/users/x/edit',
      '/users/x/public-profile',
      '/campaigns',
      '/campaigns/x',
      '/earn',
      '/earn/x',
      '/earn/video/x',
      '/applications',
      '/deliverables',
      '/funds',
      '/funds/x',
      '/withdrawals',
      '/withdrawals/x',
      '/withdrawals/wallet',
      '/transactions',
      '/earnings',
      '/reports',
      '/reports/x',
      '/messages',
      '/referrals',
      '/sources',
      '/analytics',
      '/insights',
      '/activity',
      '/budgets',
      '/friday',
      '/agents',
      '/ai-reports',
      '/knowledge',
      '/ai-setup',
      '/leads',
      '/leads/x',
      '/email',
      '/email/new',
      '/email/x',
      '/platform',
      '/platform/fees',
      '/platform/badge',
      '/platform/rewards',
      '/platform/limits',
      '/platform/join',
      '/platform/sync',
      '/provider',
      '/admins',
      '/settings',
      '/discover',
      '/search',
      '/chats',
      '/notifications',
      '/earn/new',
    ],
  };
  for (final MapEntry(key: role, value: all) in pages.entries) {
    testWidgets('nothing made up shows for a ${role.name}', (t) async {
      t.view
        ..physicalSize = const Size(402, 4000)
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(top: 62, bottom: 34);
      addTearDown(t.view.reset);
      final wrong = <String>[];
      for (final p in [
        for (final x in all) '/${role.name[0]}$x',
        '/people/x',
      ]) {
        await quietly(
          () => t.pumpWidget(
            KrietasApp(
              key: UniqueKey(),
              settings: MemorySettings(role),
              repositories: ApiRepositories(
                ApiClient(
                  Uri.parse('https://test.example/api/v1'),
                  MemoryTokenStore((access: 'a', refresh: 'r')),
                  client: MockClient((_) => Completer<http.Response>().future),
                ),
              ),
              start: p,
              uploads: FixtureUploads(),
              exports: FixtureExports(),
              previews: FixturePreviews(),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await quietly(() => t.pump(const Duration(milliseconds: 200)));
        }
        final seen = <String>[];
        void walk(Element e) {
          final w = e.widget;
          if (w is Opacity && w.opacity == 0) return;
          if (w is Offstage && w.offstage) return;
          if (w is RichText) seen.add(w.text.toPlainText());
          if (w is EditableText) seen.add('TYPED ${w.controller.text}');
          if (w is Semantics) seen.add(w.properties.label ?? '');
          if (w is DecoratedBox && w.decoration is BoxDecoration) {
            final i = (w.decoration as BoxDecoration).image?.image;
            if (i != null) seen.add('IMAGE $i');
          }
          if (w is Image) seen.add('IMAGE ${w.image}');
          e.visitChildren(walk);
        }

        walk(t.element(find.byType(KrietasApp)));
        for (final s in seen) {
          if (s.startsWith('IMAGE') ||
              s.startsWith('TYPED ') && s.length > 6 ||
              RegExp(r'TZS [\d•]').hasMatch(s) && !s.contains('checkout fee') ||
              made.any(s.contains)) {
            wrong.add('$p: $s');
          }
        }
        await quietly(() => t.pumpWidget(const SizedBox()));
        await quietly(() => t.pump(const Duration(seconds: 90)));
        t.takeException();
      }
      expect(wrong, isEmpty);
    });
  }

  testWidgets('real bars grow from the ground, not from made-up ones', (
    t,
  ) async {
    Widget page({required bool loading}) => MaterialApp(
      theme: AppTheme.of(Brightness.light),
      home: Skeleton(
        active: loading,
        child: Column(
          children: [
            BarsChart([('Jul', loading ? 1.0 : .1), ('Aug', .1)], '500'),
            Track(loading ? 1 : .1),
          ],
        ),
      ),
    );
    double bar() => t
        .getSize(
          find
              .descendant(
                of: find.byType(BarsChart),
                matching: find.byType(DecoratedBox),
              )
              .first,
        )
        .height;
    double track() => t
        .widget<FractionallySizedBox>(
          find.descendant(
            of: find.byType(Track),
            matching: find.byType(FractionallySizedBox),
          ),
        )
        .widthFactor!;
    await t.pumpWidget(page(loading: true));
    expect(find.text('500'), findsNothing);
    await t.pump(const Duration(seconds: 2));
    await t.pumpWidget(page(loading: false));
    final bars = <double>[], tracks = <double>[];
    for (var i = 0; i < 20; i++) {
      bars.add(bar());
      tracks.add(track());
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(bars.every((h) => h <= bars.last + 3), isTrue, reason: '$bars');
    expect(tracks.every((w) => w <= .13), isTrue, reason: '$tracks');
  });

  testWidgets('totals that did not load are not made up', (t) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a/transactions', data: _NoTotals());
    r.sees('The totals didn’t load. Pull down to try again.');
    r.misses('Moved this month');
    await r.close();
  });
}

class _NoTotals extends SampleRepositories {
  _NoTotals() : super(delay: Duration.zero);

  @override
  Future<PlatformNumbers> numbers() =>
      throw const ApiException('It did not load.');
}

/// Requests that nobody answers give up in the end. The app shrugs that off in
/// main.dart, and it is not what is tested here.
Future<void> quietly(Future<void> Function() run) =>
    runZonedGuarded(run, (_, _) {})!;

/// Words of the made-up people, campaigns and messages, without those that the
/// pages themselves say.
Set<String> _made() {
  Iterable<File> files(String dir) =>
      Directory(dir)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
  final literal = RegExp(r"'([^'\\$\n]{6,})'");
  final pages = files('lib/ui').map((f) => f.readAsStringSync()).join();
  return {
    for (final f in files('lib/data/services'))
      if (f.path.contains('sample_'))
        for (final m in literal.allMatches(f.readAsStringSync()))
          if (!m[1]!.contains('/') && !pages.contains(m[1]!)) m[1]!,
  };
}
