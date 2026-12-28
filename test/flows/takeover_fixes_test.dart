// Regressions for the status bar, portrait lock, narrow phones and the guards
// around releasing project funds. Everything here runs on sample data.
import 'dart:io' hide Platform;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/admin.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/features/profile/views/profile_views.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

GoRouter _router(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold).last));

Future<ProjectFund> _fund(SampleRepositories d, String id) async =>
    (await d.funds()).firstWhere((f) => f.id == id);

void main() {
  setUpAll(loadFonts);
  statusBarFlows();
  sheetFlows();
  fundFlows();

  test('both phones declare portrait only', () {
    final android = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(android, contains('android:screenOrientation="portrait"'));
    final ios = File('ios/Runner/Info.plist').readAsStringSync();
    expect(ios, isNot(contains('Landscape')));
    expect(ios, isNot(contains('UpsideDown')));
    expect('UIInterfaceOrientationPortrait'.allMatches(ios).length, 2);
    expect(ios, contains('UIRequiresFullScreen'));
  });

  for (final (role, route) in [
    (null, '/guest'),
    (null, '/guest/campaigns'),
    (Role.creator, '/c'),
    (Role.admin, '/a/referrals'),
    (Role.admin, '/a/earnings'),
    (Role.admin, '/a/users/ben/public-profile'),
  ]) {
    testWidgets('$route fits a 320 point phone', (t) async {
      final r = Robot(t);
      await r.open(role, route);
      t.view.physicalSize = const Size(320, 640);
      await r.settle();
      expect(t.takeException(), isNull);
      for (var i = 0; i < 4; i++) {
        await t.drag(
          find.byType(Scrollable).hitTestable().first,
          const Offset(0, -500),
          warnIfMissed: false,
        );
        await t.pump(const Duration(milliseconds: 300));
        expect(t.takeException(), isNull);
      }
      await r.close();
    });
  }
}

void statusBarFlows() {
  for (final theme in ['light', 'dark']) {
    for (final (role, route) in [
      (Role.admin, '/a/menu'),
      (Role.brand, '/b/menu'),
      (Role.creator, '/c/menu'),
      (Role.admin, '/a/funds'),
      (Role.admin, '/a/transactions'),
      (Role.brand, '/b/billing'),
      (Role.creator, '/c/earnings'),
      (Role.creator, '/c/badge'),
    ]) {
      testWidgets('$route has white status icons in $theme', (t) async {
        final r = Robot(t);
        await r.open(role, route, theme: theme);
        expect(
          SystemChrome.latestStyle?.statusBarIconBrightness,
          Brightness.light,
        );
        // iOS reads the brightness of the background instead.
        expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.dark);
        await r.close();
      });
    }
  }

  testWidgets('closing the menu gives the page its own icons back', (t) async {
    final r = Robot(t);
    await r.open(Role.admin, '/a');
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
    _router(t).push('/a/menu');
    await r.settle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
    await r.tap('Close');
    await r.settle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
    await r.close();
  });

  testWidgets('a scrolled profile photo stays below the status bar', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/profile');
    final strip = find.byKey(const ValueKey('cover-status-bar'));
    final inset = MediaQuery.viewPaddingOf(t.element(strip)).top;
    final rest = t.getTopLeft(find.byType(ProfileCover));
    expect(rest.dy, greaterThanOrEqualTo(inset));
    await t.drag(find.byType(ProfileCover), const Offset(0, -200));
    await r.settle();
    expect(t.getTopLeft(find.byType(ProfileCover)).dy, lessThan(0));
    expect(t.getSize(strip).height, inset);
    expect(t.getTopLeft(strip), Offset.zero);
    await r.close();
  });
}

void sheetFlows() {
  for (final (phone, inset) in [
    ('iPhone', 34.0),
    ('Pixel', 24.0),
    ('old', 0.0),
  ]) {
    testWidgets('sheet buttons keep clear of the edge on $phone', (t) async {
      final r = Robot(t);
      await r.open(Role.admin, '/a/users/ben');
      t.view.viewPadding = FakeViewPadding(top: 62, bottom: inset);
      t.view.padding = FakeViewPadding(top: 62, bottom: inset);
      await r.settle();
      await r.tap('More actions');
      await r.tap('Suspend user');
      r.sees('Suspend Ben?');
      double gap() =>
          t.view.physicalSize.height -
          t.getBottomLeft(find.widgetWithText(Btn, 'Cancel')).dy;
      expect(gap(), 50);
      // The keyboard already lifts the sheet, so the room is not added twice.
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await r.settle();
      expect(gap(), 320);
      await r.close();
    });
  }
}

void fundFlows() {
  testWidgets('a disputed project is released only with a decision', (t) async {
    final d = SampleRepositories(delay: Duration.zero);
    final r = Robot(t);
    await r.open(Role.admin, '/a/funds/lime-case', data: d);
    r.sees('Case Bar');
    r.sees('TSH 285,000');
    r.sees('Needs a decision');
    await r.tap('Release payout', last: true);
    r.sees('This project is disputed');
    await r.tap('Release payout');
    expect((await _fund(d, 'lime-case')).stage, FundStage.disputed);
    await r.tap('Cancel');
    expect((await _fund(d, 'lime-case')).stage, FundStage.disputed);

    await r.tap('Release payout', last: true);
    await r.type('Second version matches the brief');
    await r.tap('Release payout');
    r.sees('Now in Jovination’s balance');
    r.sees('Second version matches the brief');
    r.sees('Lime case unboxing');
    final after = await _fund(d, 'lime-case');
    expect(after.stage, FundStage.released);
    expect(after.decision, 'Second version matches the brief');
    // Nothing else moved.
    expect((await _fund(d, 'ramadan')).stage, FundStage.waiting);
    await r.close();
  });

  test('funds refuse an early, undecided or second release', () async {
    final d = SampleRepositories(delay: Duration.zero);
    Future<void> release(String id, [String? why]) async =>
        d.saveFund((await _fund(d, id)).at(FundStage.released, decision: why));
    await expectLater(release('funky-phone'), throwsStateError);
    await expectLater(release('lime-case'), throwsStateError);
    await expectLater(release('lime-case', '  '), throwsStateError);
    await release('ramadan');
    await expectLater(release('ramadan'), throwsStateError);
    expect((await _fund(d, 'funky-phone')).stage, FundStage.progress);
    expect((await _fund(d, 'lime-case')).stage, FundStage.disputed);
  });

  for (final (role, route, title, back) in [
    (
      Role.admin,
      '/a/funds/lime-case/released',
      'Not released yet',
      '/a/funds/lime-case',
    ),
    (
      Role.admin,
      '/a/funds/funky-phone/released',
      'Not released yet',
      '/a/funds/funky-phone',
    ),
    (
      Role.admin,
      '/a/withdrawals/jovination/sent',
      'Not sent',
      '/a/withdrawals/jovination',
    ),
    (
      Role.brand,
      '/b/deliverables/ramadan-jovination/paid',
      'Not released yet',
      '/b/deliverables/ramadan-jovination',
    ),
  ]) {
    testWidgets('$route does not claim a payout that never happened', (
      t,
    ) async {
      final r = Robot(t);
      await r.open(role, route);
      r.sees(title);
      expect(find.textContaining('balance now'), findsNothing);
      expect(find.textContaining('On its way'), findsNothing);
      await r.tap('Back');
      expect(_router(t).state.uri.path, back);
      await r.close();
    });
  }
}
