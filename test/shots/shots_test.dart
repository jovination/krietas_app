// Draws screens at the Figma size (402 x 874) so they can be compared with the
// design. Run: flutter test --update-goldens test/shots
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/app/app.dart';
import 'package:krietas/data/repositories/demo_mobile_money.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/services/sample_brand.dart';
import 'package:krietas/data/services/sample_data.dart';
import 'package:krietas/domain/models/admin.dart';
import 'package:krietas/domain/models/models.dart' hide Platform;
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:material_ui/material_ui.dart';

class FakeSettings implements SettingsRepository {
  FakeSettings(this.role, this.theme);
  @override
  Role? role;
  @override
  bool seenIntro = true;
  @override
  String theme;
  @override
  bool pushOff = false;
  @override
  Future<void> setPushOff(bool off) async => pushOff = off;
  @override
  Future<void> setRole(Role? r) async => role = r;
  @override
  Future<void> setSeenIntro() async {}
  @override
  Future<void> setTheme(String t) async => theme = t;
}

/// name: (role, route)
const screens = <String, (Role?, String)>{
  // Create and earn, stories and the For you feed.
  'n_c_tip': (Role.creator, '/c/tips/1'),
  'n_c_hub': (Role.creator, '/c/earn'),
  'n_c_det': (Role.creator, '/c/earn/talk-krietas'),
  'n_c_cant': (Role.creator, '/c/earn/golden-trip'),
  'n_c_add': (Role.creator, '/c/earn/talk-krietas/add'),
  'n_c_rec': (Role.creator, '/c/earn/talk-krietas/record'),
  'n_c_good': (Role.creator, '/c/earn/find-work/video'),
  'n_c_wait': (Role.creator, '/c/earn/breakfast-friends/video'),
  'n_c_fix': (Role.creator, '/c/earn/lunchbox-ideas/video'),
  'n_c_no': (Role.creator, '/c/earn/phone-minute/video'),
  'n_c_story': (Role.creator, '/c/campaigns/slow-sunday/story'),
  'n_c_new': (Role.creator, '/people/zuri-skin'),
  'n_b_list': (Role.brand, '/b/campaigns?show=earn'),
  'n_b_new': (Role.brand, '/b/earn/new'),
  'n_b_camp': (Role.brand, '/b/earn/breakfast-friends'),
  'n_b_vids': (Role.brand, '/b/earn/breakfast-friends?tab=1'),
  'n_b_money': (Role.brand, '/b/earn/breakfast-friends?tab=2'),
  'n_b_video': (Role.brand, '/b/earn/video/breakfast-friends-jack'),
  'n_b_ana': (Role.brand, '/b/earn/video/breakfast-friends-jack/analytics'),
  'n_b_wallet': (Role.brand, '/b/billing/wallet'),
  'n_b_deposit': (Role.brand, '/b/billing/wallet/deposit'),
  'n_b_wpay': (Role.brand, '/b/badge/pay'),
  'n_b_views': (Role.brand, '/b/earn/first-job/pay'),
  'n_a_wallet': (Role.admin, '/a/withdrawals/wallet'),
  'n_a_deposit': (Role.admin, '/a/withdrawals/wallet/deposit'),
  'n_a_earn': (Role.admin, '/a/earn'),
  'n_a_camp': (Role.admin, '/a/earn/find-work'),
  'n_a_check': (Role.admin, '/a/earn/before-work'),
  'n_a_new': (Role.admin, '/a/earn/new'),
  'x_update': (null, '/update'),
  'o_auth': (null, '/login/authenticator'),
  'a_home': (Role.admin, '/a'),
  'a_menu': (Role.admin, '/a/menu'),
  'a_chats': (Role.admin, '/a/chats'),
  'a_rev': (Role.admin, '/a/reviews'),
  'a_check': (Role.admin, '/a/reviews/jack'),
  'a_checkd': (Role.admin, '/a/reviews/jovination'),
  'a_users': (Role.admin, '/a/users'),
  'a_user': (Role.admin, '/a/users/jovination'),
  'a_uedit': (Role.admin, '/a/users/jovination/edit'),
  'a_camps': (Role.admin, '/a/campaigns'),
  'a_camp': (Role.admin, '/a/campaigns/funky-phone'),
  'a_apps': (Role.admin, '/a/applications'),
  'a_work': (Role.admin, '/a/deliverables'),
  'a_funds': (Role.admin, '/a/funds'),
  'a_fund': (Role.admin, '/a/funds/ramadan'),
  'a_frel': (Role.admin, '/a/funds/ramadan/released'),
  'a_outs': (Role.admin, '/a/withdrawals'),
  'a_out': (Role.admin, '/a/withdrawals/jovination'),
  'a_osent': (Role.admin, '/a/withdrawals/jovination/sent'),
  'a_moves': (Role.admin, '/a/transactions'),
  'a_earn': (Role.admin, '/a/earnings'),
  'a_reps': (Role.admin, '/a/reports'),
  'a_rep': (Role.admin, '/a/reports/case-bar'),
  'a_msgs': (Role.admin, '/a/messages'),
  'a_ref': (Role.admin, '/a/referrals'),
  'a_src': (Role.admin, '/a/sources'),
  'a_ana': (Role.admin, '/a/analytics'),
  'a_ins': (Role.admin, '/a/insights'),
  'a_log': (Role.admin, '/a/activity'),
  'a_bud': (Role.admin, '/a/budgets'),
  'a_fri': (Role.admin, '/a/friday'),
  'a_agents': (Role.admin, '/a/agents'),
  'a_air': (Role.admin, '/a/ai-reports'),
  'a_know': (Role.admin, '/a/knowledge'),
  'a_ais': (Role.admin, '/a/ai-setup'),
  'a_leads': (Role.admin, '/a/leads'),
  'a_lead': (Role.admin, '/a/leads/mbezi'),
  'a_mail': (Role.admin, '/a/email'),
  'a_thread': (Role.admin, '/a/email/azania'),
  'a_new': (Role.admin, '/a/email/new'),
  'a_plat': (Role.admin, '/a/platform'),
  'a_fees': (Role.admin, '/a/platform/fees'),
  'a_badge': (Role.admin, '/a/platform/badge'),
  'a_rew': (Role.admin, '/a/platform/rewards'),
  'a_lim': (Role.admin, '/a/platform/limits'),
  'a_join': (Role.admin, '/a/platform/join'),
  'a_sync': (Role.admin, '/a/platform/sync'),
  'a_edet': (Role.admin, '/a/platform/email'),
  'a_prov': (Role.admin, '/a/provider'),
  'a_inv': (Role.admin, '/a/admins'),
  'a_set': (Role.admin, '/a/settings'),
  'a_disc': (Role.admin, '/a/discover'),
  'a_not': (Role.admin, '/a/notifications'),
  'b_home': (Role.brand, '/b'),
  'b_menu': (Role.brand, '/b/menu'),
  'b_disc': (Role.brand, '/b/discover'),
  'b_camps': (Role.brand, '/b/campaigns'),
  'b_man': (Role.brand, '/b/campaigns/ramadan'),
  'b_apps': (Role.brand, '/b/campaigns/ramadan/applications'),
  'b_fund': (Role.brand, '/b/campaigns/ramadan/fund/alice'),
  'b_fconf': (Role.brand, '/b/campaigns/ramadan/fund/alice/confirm'),
  'b_ffail': (Role.brand, '/b/campaigns/ramadan/fund/alice/failed'),
  'b_fdone': (Role.brand, '/b/campaigns/ramadan/fund/alice/done'),
  'b_edit': (Role.brand, '/b/campaigns/ramadan/edit'),
  'b_post': (Role.brand, '/b/post'),
  'b_post6': (Role.brand, '/b/post?from=snack'),
  'b_sent': (Role.brand, '/b/post/sent?title=Ramadan breakfast stories'),
  'b_del': (Role.brand, '/b/deliverables'),
  'b_rev': (Role.brand, '/b/deliverables/ramadan-jovination'),
  'b_wait': (Role.brand, '/b/deliverables/lunchbox-alice'),
  'b_paid': (Role.brand, '/b/deliverables/ramadan-jovination/paid'),
  'b_rate': (Role.brand, '/b/deliverables/ramadan-jovination/rate'),
  'b_hired': (Role.brand, '/b/hired'),
  'b_ver': (Role.brand, '/b/verification'),
  'b_vedit': (Role.brand, '/b/verification/edit'),
  'b_ana': (Role.brand, '/b/analytics'),
  'b_bill': (Role.brand, '/b/billing'),
  'b_pay': (Role.brand, '/b/payments'),
  'b_prof': (Role.brand, '/b/profile'),
  'b_pedit': (Role.brand, '/b/profile/edit'),
  'b_create': (Role.brand, '/b/create'),
  'b_set': (Role.brand, '/b/settings'),
  'b_badge': (Role.brand, '/b/badge'),
  'b_badge_confirm': (Role.brand, '/b/badge/confirm'),
  'b_inv': (Role.brand, '/b/invite'),
  'b_chats': (Role.brand, '/b/chats'),
  'b_chat': (Role.brand, '/b/chats/jovination'),
  'b_not': (Role.brand, '/b/notifications'),
  'b_pub': (Role.brand, '/b/public/case-swap'),
  'b_person': (Role.brand, '/people/alice'),
  'b_setup': (null, '/setup/brand'),
  'b_ready': (null, '/setup/brand/ready'),

  'welcome': (null, '/welcome'),
  'welcome_2': (null, '/welcome'),
  'welcome_3': (null, '/welcome'),
  'intro': (null, '/intro'),
  'intro5': (null, '/intro?page=4'),
  'intro2': (null, '/intro?page=1'),
  'setup_portfolio': (null, '/setup/portfolio'),
  'sign_up': (null, '/sign-up'),
  'login': (null, '/login'),
  'role': (null, '/setup/role'),
  'setup_profile': (null, '/setup/profile'),
  'setup_socials': (null, '/setup/socials'),
  'setup_identity': (null, '/setup/identity'),
  'ready': (null, '/setup/ready'),
  'c_home': (Role.creator, '/c'),
  'c_menu': (Role.creator, '/c/menu'),
  'v_status': (Role.creator, '/c/verification'),
  'v_edit': (Role.creator, '/c/verification/edit'),
  'v_badge': (Role.creator, '/c/badge'),
  'v_pay': (Role.creator, '/c/badge/pay'),
  'v_conf': (Role.creator, '/c/badge/confirm'),
  'v_fail': (Role.creator, '/c/badge/failed'),
  'v_active': (Role.creator, '/c/badge/active'),
  'i_invite': (Role.creator, '/c/invite'),
  'i_links': (Role.creator, '/c/links'),
  'x_chats': (Role.creator, '/c/chats'),
  'x_loved': (Role.creator, '/c/work/golden-hour'),
  'x_chat': (Role.creator, '/c/chats/azania'),
  'x_new': (Role.creator, '/c/new-message'),
  'x_not': (Role.creator, '/c/notifications'),
  'x_disc': (Role.creator, '/c/discover'),
  'x_search': (Role.creator, '/c/search'),
  'x_full': (Role.creator, '/c/work-full'),
  'x_create': (Role.creator, '/c/create'),
  's_main': (Role.creator, '/c/settings'),
  's_name': (Role.creator, '/c/settings/name'),
  's_email': (Role.creator, '/c/settings/email'),
  's_two': (Role.creator, '/c/settings/two-step'),
  's_codes': (Role.creator, '/c/settings/backup-codes'),
  's_pass': (Role.creator, '/c/settings/passkeys'),
  's_apps': (Role.creator, '/c/settings/apps'),
  's_alerts': (Role.creator, '/c/settings/alerts'),
  's_look': (Role.creator, '/c/settings/appearance'),
  's_del': (Role.creator, '/c/settings/delete'),
  's_help': (Role.creator, '/help'),
  's_art': (Role.creator, '/help/payments'),
  's_sup': (Role.creator, '/support'),
  's_terms': (Role.creator, '/terms'),
  's_hear': (Role.creator, '/setup/notifications'),
  'g_feed': (null, '/guest'),
  'g_browse': (null, '/guest/campaigns'),
  'k_browse': (Role.creator, '/c/campaigns'),
  'k_detail': (Role.creator, '/c/campaigns/ocean'),
  'k_apply': (Role.creator, '/c/campaigns/ocean/apply'),
  'k_sent': (Role.creator, '/c/campaigns/ocean/sent?price=450000'),
  'k_story': (Role.creator, '/c/campaigns/ocean/story'),
  'w_apps': (Role.creator, '/c/applications'),
  'w_list': (Role.creator, '/c/work'),
  'w_job': (Role.creator, '/c/work/ramadan'),
  'w_submit': (Role.creator, '/c/work/ramadan/submit'),
  'm_earn': (Role.creator, '/c/earnings'),
  'm_trans': (Role.creator, '/c/transactions'),
  'm_outs': (Role.creator, '/c/withdrawals'),
  'm_pay': (Role.creator, '/c/payments'),
  'm_with': (Role.creator, '/c/withdraw'),
  'm_sent': (Role.creator, '/c/withdraw/sent?id=demo-w-1'),
  'p_me': (Role.creator, '/c/profile'),
  'p_edit': (Role.creator, '/c/profile/edit'),
  'p_price': (Role.creator, '/c/price'),
  'p_add': (Role.creator, '/c/portfolio/add'),
  'p_rev': (Role.creator, '/c/reviews'),
  'p_ins': (Role.creator, '/c/insights'),
  'p_soc': (Role.creator, '/c/socials'),
  'p_alice': (Role.creator, '/people/alice'),
  'p_azania': (Role.creator, '/people/azania'),
};

void main() {
  setUpAll(() async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await inter.load();
    final hero = FontLoader('Luckiest Guy')
      ..addFont(rootBundle.load('assets/fonts/LuckiestGuy-Regular.ttf'));
    await hero.load();
  });

  final only = Platform.environment['ONLY']?.split(',');
  final tall = double.parse(Platform.environment['TALL'] ?? '874');
  final wide = double.parse(Platform.environment['WIDE'] ?? '402');
  final theme = Platform.environment['THEME'] ?? 'light';
  // SCROLL=150 moves each page up first, and skips pages that fit.
  final scroll = double.parse(Platform.environment['SCROLL'] ?? '0');
  // TAP='More|Clear all' taps these words or labels before the picture.
  final taps = Platform.environment['TAP']?.split('|') ?? const [];
  // LOADING=1 draws every page as it looks before its data arrives.
  final loading = Platform.environment['LOADING'] == '1';
  for (final MapEntry(key: name, value: (role, route)) in screens.entries) {
    if (only != null && !only.any(name.startsWith)) continue;
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = Size(wide, tall)
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(top: 62, bottom: 34)
        ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
      addTearDown(tester.view.reset);
      final status = switch (name) {
        'b_fdone' || 'v_active' => PaymentStatus.confirmed,
        'b_ffail' || 'v_fail' => PaymentStatus.failed,
        _ => PaymentStatus.pending,
      };
      final repo = SampleRepositories(
        delay: Duration(seconds: loading ? 30 : 0),
        jobs: name == 'k_apply' ? [] : Sample.jobs,
        paymentClock: () => DateTime.utc(2026, 12, 28),
        paymentStatus: (_) => status,
      );
      if (name == 'm_sent' && !loading) await repo.withdraw(200000);
      if (!loading) {
        if (name == 'a_frel') {
          final fund = (await repo.funds()).first;
          await repo.saveFund(fund.at(FundStage.released));
        } else if (name == 'a_osent') {
          final payout = (await repo.payouts()).firstWhere(
            (p) => p.id == 'jovination',
          );
          await repo.savePayout(payout.at(MoveStatus.done));
        } else if (name == 'b_paid') {
          await repo.release((await repo.delivery('ramadan-jovination'))!);
        }
      }
      PhonePayment? payment;
      if (const {'b_fconf', 'b_ffail', 'b_fdone'}.contains(name)) {
        payment = repo.mobileMoney.funding(
          SampleBrand.proposals[1],
          'M-Pesa',
          '+255 612 345 678',
        );
      } else if (const {
        'v_conf',
        'v_fail',
        'v_active',
        'b_badge_confirm',
      }.contains(name)) {
        payment = repo.mobileMoney.badge(role!, 'M-Pesa', '+255 612 345 678');
      }
      payment?.refresh();
      await tester.runAsync(() async {
        await tester.pumpWidget(
          KrietasApp(
            settings: FakeSettings(role, theme),
            repositories: repo,
            start: payment == null
                ? route
                : Uri.parse(route)
                      .replace(queryParameters: {'attempt': payment.id})
                      .toString(),
          ),
        );
      });
      if (name == 'welcome_2' || name == 'welcome_3') {
        await tester.tap(find.byType(InkWell).at(name == 'welcome_2' ? 1 : 2));
        await tester.pump();
      }
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() async {
          for (final e in find.byType(DecoratedBox).evaluate()) {
            final d = (e.widget as DecoratedBox).decoration;
            if (d is BoxDecoration && d.image != null) {
              await precacheImage(d.image!.image, e);
            }
          }
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
      }
      await tester.pump(const Duration(milliseconds: 300));
      for (final tap in taps) {
        final words = find.text(tap);
        await tester.tap(
          (words.evaluate().isEmpty ? find.bySemanticsLabel(tap) : words).last,
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
      if (scroll > 0) {
        final pages = tester
            .stateList<ScrollableState>(find.byType(Scrollable))
            .where(
              (x) =>
                  x.position.axis == Axis.vertical &&
                  x.position.maxScrollExtent > 1,
            )
            .toList();
        for (final x in pages) {
          x.position.jumpTo(scroll.clamp(0, x.position.maxScrollExtent));
        }
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        if (pages.isEmpty) {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 40));
          return;
        }
      }
      await expectLater(
        find.byType(KrietasApp),
        matchesGoldenFile(
          '${loading ? 'loading' : 'out'}/$name${theme == 'dark' ? '_dark' : ''}${scroll > 0 ? '_scrolled' : ''}.png',
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 40));
    });
  }
}
