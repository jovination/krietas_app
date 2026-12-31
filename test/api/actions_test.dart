// Does what people do in the app against a running test API and reads the
// result back. It changes that API, so it needs a fresh one:
// flutter test test/api/actions_test.dart
//     --dart-define=KRIETAS_TEST_API=http://127.0.0.1:8765/api/v1
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/admin.dart';
import 'package:krietas/domain/models/admin_numbers.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/earn.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/mobile_money.dart';
import 'package:krietas/domain/repositories/repositories.dart';

const _api = String.fromEnvironment('KRIETAS_TEST_API');

/// The smallest picture there is.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

ApiRepositories _guest() => ApiRepositories(
  ApiClient(Uri.parse(_api), MemoryTokenStore()),
  readFile: (_) async => Uint8List.fromList(_png),
);

Future<ApiRepositories> _as(String who, Role role) async {
  final answer = await http.get(Uri.parse('$_api/qa/token/$who'));
  final t = jsonDecode(answer.body) as Map;
  final data = ApiRepositories(
    ApiClient(
      Uri.parse(_api),
      MemoryTokenStore((
        access: t['access_token'] as String,
        refresh: t['refresh_token'] as String,
      )),
    ),
    readFile: (_) async => Uint8List.fromList(_png),
  );
  await data.me(role);
  return data;
}

void main() {
  if (_api.isEmpty) return;
  const picture = 'file:///tmp/picture.png';

  group('guest', () {
    test('reads campaigns, people and help without an account', () async {
      final d = _guest();
      expect(await d.open(), isNotEmpty);
      final c = (await d.open()).first;
      expect((await d.byId(c.id)).title, c.title);
      await d.contactSupport(
        'Payments and payouts',
        'someone@example.com',
        'My payment still shows pending.',
      );
    });
    test('opens a new account', () async {
      final d = _guest();
      const email = 'fresh.person@example.com';
      await d.sendCode(email, name: 'Fresh Person');
      expect(
        await d.checkCode(email, '9999', name: 'Fresh Person'),
        isA<WrongCode>(),
      );
      final step = await d.checkCode(email, '1234', name: 'Fresh Person');
      expect(step, isA<NeedsSetup>());
      await d.chooseRole(Role.creator);
      await d.finishSetup();
      expect((await d.me(Role.creator)).name, 'Fresh Person');
      await d.signOut();
    });
    test('a new creator is set up step by step', () async {
      final d = _guest();
      const email = 'new.creator@example.com';
      expect(await d.resume(), isNull);
      await d.sendCode(email, name: 'New Creator');
      await d.checkCode(email, '1234', name: 'New Creator');
      expect(await d.resume(), isA<NeedsSetup>());
      await d.chooseRole(Role.creator);
      await expectLater(
        d.editOwner(Role.creator, (p) => p.edited(handle: '@asha')),
        throwsA(isA<ApiException>()),
      );
      await d.editOwner(
        Role.creator,
        (p) => p.edited(handle: '@new.creator', city: 'Arusha, Tanzania'),
      );
      // The same picture again, as after a try that stopped halfway.
      for (var i = 0; i < 2; i++) {
        await d.editOwner(
          Role.creator,
          (p) => p.edited(
            portfolio: [
              const Work(picture, '', files: [picture]),
              ...p.portfolio,
            ],
          ),
        );
      }
      final me = await d.me(Role.creator);
      expect(me.handle, '@new.creator');
      expect(me.portfolio, hasLength(1));
      await d.finishSetup();
      expect(await d.resume(), isA<SignedIn>());
    });
  });

  group('creator', () {
    late ApiRepositories d;
    setUpAll(() async => d = await _as('neema', Role.creator));

    test('edits the profile', () async {
      await d.editOwner(
        Role.creator,
        (p) => p.edited(bio: 'I cook on camera.', priceRange: (50000, 90000)),
      );
      final me = await (await _as('neema', Role.creator)).me(Role.creator);
      expect(me.bio, 'I cook on camera.');
      expect(me.priceRange, (50000, 90000));
    });
    test('changes alerts', () async {
      final a = await d.account();
      await d.saveAccount(a.copyWith(alerts: {...a.alerts}..remove('email')));
      expect((await d.account()).alerts, isNot(contains('email')));
    });
    test('applies to a campaign', () async {
      final c = (await d.open()).firstWhere((c) => c.title == 'Rooftop dinner');
      await d.apply(c, 80000, 'I will show the view first, then the food.');
      expect((await d.job(c.id))?.status, JobStatus.pending);
    });
    test('writes to a brand and reports', () async {
      final brand = (await d.open()).first.brand;
      await d.messages.send(
        Role.creator,
        brand.id,
        const ChatMessage('Hello, I like your food.', mine: true),
      );
      await d.report(brand.id, 'Fraud', 'They asked me to pay first.');
    });
    test('reads money, tips, notices and insights', () async {
      expect(await d.tips(), isNotEmpty);
      await d.wallet();
      await d.insights();
      await d.reviews();
      await d.readNotices(Role.creator);
      await d.creatorHome();
      await expectLater(d.withdraw(20000), throwsA(isA<ApiException>()));
    });
    test('turns 2-step verification on needs a real code', () async {
      expect((await d.setupKey()).length, greaterThan(10));
      await expectLater(
        d.turnOnTwoStep('000000'),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('a creator’s work', () {
    test('sends a new version with a file', () async {
      final d = await _as('asha', Role.creator);
      final job = (await d.jobs()).firstWhere(
        (j) => j.status == JobStatus.revision,
      );
      await d.submit(
        job.campaign.id,
        [picture],
        note: 'Brighter now.',
        postedOn: 'TikTok',
        link: 'https://www.tiktok.com/@asha/video/7300000000000000009',
      );
      final now = await d.job(job.campaign.id);
      expect(now?.status, JobStatus.review);
      expect(now?.version, job.version + 1);
      expect(now?.earlier, isNotEmpty);
    });
  });

  group('brand', () {
    late ApiRepositories d;
    setUpAll(() async => d = await _as('brand', Role.brand));

    test('approves work and rates the creator', () async {
      final x = (await d.deliveries()).firstWhere(
        (x) => x.status == JobStatus.review,
      );
      await d.release(x);
      expect((await d.delivery(x.id))?.status, JobStatus.approved);
      await d.rate(x, 5, 'Quick and kind.');
    });
    test('posts a campaign as a draft, publishes and closes it', () async {
      final me = await d.me(Role.brand);
      BrandCampaign make(String id, CampaignStage stage) => BrandCampaign(
        id: id,
        stage: stage,
        places: 2,
        campaign: Campaign(
          id: id,
          title: 'Street food week',
          brand: me,
          photo: picture,
          min: 60000,
          max: 120000,
          closes: '20 Jan',
          deadline: '20 Jan 2027',
          category: 'Food',
          platforms: const [Platform.tiktok],
          creators: 2,
          brief: 'Show three street foods and say which one you like the most.',
          needs: const ['One video'],
          contentTypes: const ['Video'],
        ),
      );
      final id = await d.saveCampaign(make('new-1', CampaignStage.draft));
      expect((await d.brandCampaign(id))?.stage, CampaignStage.draft);
      await d.saveCampaign(make(id, CampaignStage.review));
      final open = (await d.brandCampaign(id))!;
      expect(open.stage, CampaignStage.open);
      expect(open.campaign.photo, startsWith('http'));
      await d.saveInvitePlan(open, (
        limit: 5,
        location: 'Dar es Salaam',
        language: '',
      ));
      expect((await d.invitePlan(open)).limit, 5);
      final who = (await d.creators()).people.firstWhere(
        (c) => c.name == 'Baraka Ally',
      );
      await d.invite(who, open);
      await d.saveCampaign(open.copyWith(stage: CampaignStage.closed));
      expect((await d.brandCampaign(id))?.stage, CampaignStage.closed);
    });
    test('accepts and rejects proposals', () async {
      final c = (await d.brandCampaigns()).firstWhere(
        (c) => c.campaign.title == 'Rooftop dinner',
      );
      final p = (await d.proposals(c.id)).first;
      await d.setProposal(p, ProposalStage.accepted);
      expect(
        (await d.proposal(c.id, p.creator.id))?.stage,
        ProposalStage.accepted,
      );
    });
    test('makes a Create and earn draft', () async {
      final id = await d.saveEarn(
        EarnCampaign(
          id: '',
          title: 'My lunch in one minute',
          photo: picture,
          brand: await d.me(Role.brand),
          closes: DateTime.now().add(const Duration(days: 20)),
          brief: 'Show your lunch and say one thing you like about it.',
          views: 100000,
          creators: 10,
          stage: EarnStage.draft,
        ),
      );
      final c = (await d.earnCampaign(id))!;
      expect((c.views, c.creators, c.stage), (100000, 10, EarnStage.draft));
      expect(
        await d.earnMatches(EarnWho.everyone, 0, const []),
        greaterThan(0),
      );
    });
    test('reviews a video', () async {
      final waiting = [
        for (final v in await d.earnVideos())
          if (v.status == EarnStatus.review && v.daysLeft > 0) v,
      ];
      await d.askVideoFix(waiting.first.id, 'Please show the app sooner.');
      expect((await d.earnVideo(waiting.first.id))?.status, EarnStatus.fix);
    });
    test('changes the business and reads the money', () async {
      final b = await d.business();
      await d.saveBusiness(b.copyWith(instagram: '@azania.foods'));
      expect((await d.business()).instagram, contains('azania.foods'));
      await d.brandWallet();
      expect(await d.proposalAges(), isNotEmpty);
    });
  });

  group('admin', () {
    late ApiRepositories d;
    setUpAll(() async => d = await _as('admin', Role.admin));

    Future<AdminUser> user(String name) async =>
        (await d.user((await d.users()).firstWhere((u) => u.name == name).id))!;

    test('approves a Create and earn campaign', () async {
      final c = (await d.earnCampaigns()).firstWhere(
        (c) => c.stage == EarnStage.review,
      );
      await d.setEarnStage(c.id, EarnStage.open);
      expect((await d.earnCampaign(c.id))?.stage, EarnStage.open);
    });
    test('features, suspends and edits an account', () async {
      var u = await user('Juma Said');
      await d.saveUser(u.copyWith(featured: true, suspended: true));
      u = await user('Juma Said');
      expect((u.featured, u.suspended), (true, true));
      final accounts = u.socials.length;
      await d.saveUser(u.copyWith(suspended: false, bio: 'Tech in Swahili.'));
      u = await user('Juma Said');
      expect(
        (u.suspended, u.bio, u.socials.length),
        (false, 'Tech in Swahili.', accounts),
      );
      expect(await d.userLog(u), isA<List<LogEntry>>());
    });
    test('works through reports and messages', () async {
      final x = (await d.reports()).firstWhere(
        (x) => x.stage == ReportStage.open,
      );
      await d.saveReport(x.at(ReportStage.resolved, outcome: 'We spoke.'));
      expect(
        (await d.reports()).firstWhere((r) => r.id == x.id).outcome,
        'We spoke.',
      );
      final n = (await d.contactNotes()).first;
      await d.saveContactNote(n.at(ContactStage.resolved));
      expect((await d.contactNotes()).first.stage, ContactStage.resolved);
    });
    test('reads every figure', () async {
      final n = await d.numbers();
      expect(n.users, greaterThan(0));
      expect(n.earned.length, 6);
      await d.referralNumbers();
      await d.sources(30);
      await d.socialNumbers();
      expect(await d.activityLog(), isNotEmpty);
      await d.budgets();
      await d.assistant();
      await d.knowledge();
      await d.mailBox();
      expect(await d.mailTargets(''), isNotEmpty);
    });
    test('changes money settings', () async {
      await d.savePlatform({'minWithdrawal': '12,000'}, code: '123456');
      expect((await d.platform())['minWithdrawal'], '12,000');
      await d.savePlatform({'minWithdrawal': '10,000'}, code: '123456');
    });
  });

  group('videos', () {
    test('a creator sends a link and the brand accepts it', () async {
      final d = await _as('asha', Role.creator);
      final mine = {for (final v in await d.myEarnVideos()) v.campaignId};
      final c = (await d.earnCampaigns()).firstWhere(
        (c) =>
            c.stage == EarnStage.open &&
            !c.full &&
            !mine.contains(c.id) &&
            c.minFollowers <= 34200 &&
            c.platforms.contains(Platform.tiktok),
      );
      const link = 'https://www.tiktok.com/@asha/video/7300000000000000123';
      final found = await d.findVideo(c, link);
      final id = await d.sendVideo(c, Platform.tiktok, link, found);
      expect((await d.earnVideo(id))?.status, EarnStatus.review);
      final owner = c.byKrietas
          ? await _as('admin', Role.admin)
          : await _as('brand', Role.brand);
      await owner.approveVideo(id);
      expect((await owner.earnVideo(id))?.status, EarnStatus.approved);
    });
  });

  // After the brand approved the work above, its money goes the whole way.
  group('money', () {
    late ApiRepositories creator, admin;
    setUpAll(() async {
      creator = await _as('asha', Role.creator);
      admin = await _as('admin', Role.admin);
    });

    test('an identity is refused, sent again and approved', () async {
      Future<void> send() async => creator.submitVerification(
        (await creator.account()).copyWith(
          legalName: 'Asha Mrema',
          phone: '+255 754 000 111',
          nida: '19900101141010000123',
          document: picture,
        ),
      );
      Future<IdentityCheck> check() async => (await admin.checks()).firstWhere(
        (x) => x.name == 'Asha Mrema' && x.kyc == Kyc.review,
      );
      await send();
      expect((await creator.account()).kyc, Kyc.review);
      await admin.decideCheck(
        await check(),
        approve: false,
        reason: 'The photo is too dark.',
      );
      // Someone else changed it, so what was just read is old.
      creator.api.forget();
      final refused = await creator.account();
      expect(refused.kyc, isNot(Kyc.approved));
      expect(refused.reviewReason, contains('too dark'));
      await send();
      admin.api.forget();
      await admin.decideCheck(await check(), approve: true);
      creator.api.forget();
      expect((await creator.account()).kyc, Kyc.approved);
    });
    test(
      'a withdrawal is asked for, cancelled, asked again and paid',
      () async {
        final before = await creator.wallet();
        expect(before.available, greaterThanOrEqualTo(40000));
        await creator.setNumber('M-Pesa', '+255 754 000 111');
        expect((await creator.wallet()).phone, contains('754'));

        final first = await creator.withdraw(20000);
        expect((await creator.wallet()).available, before.available - 20000);
        await creator.cancelWithdrawal(first.id);
        expect((await creator.wallet()).available, before.available);

        await creator.withdraw(20000);
        final ask = (await admin.payouts()).firstWhere(
          (p) => p.name == 'Asha Mrema' && p.status == MoveStatus.pending,
        );
        expect(ask.amount, 20000);
        // Two people check every payout.
        await admin.savePayout(ask.at(MoveStatus.done));
        await expectLater(
          admin.markPaid(ask, 'MP123456', ''),
          throwsA(isA<ApiException>()),
        );
        await (await _as('admin2', Role.admin)).markPaid(ask, 'MP123456', '');
        admin.api.forget();
        expect(
          (await admin.payouts()).firstWhere((p) => p.id == ask.id).status,
          MoveStatus.done,
        );
        creator.api.forget();
        expect((await creator.wallet()).paid, before.paid + 20000);
      },
    );
    test('a brand pays for views, and a refused payment says so', () async {
      final brand = await _as('brand', Role.brand);
      Future<PhonePayment> pay(String phone) async {
        final campaign = (await brand.earnCampaigns()).firstWhere(
          (c) =>
              c.stage == EarnStage.draft && c.title == 'My lunch in one minute',
        );
        final p = brand.mobileMoney.views(campaign, 'M-Pesa', phone);
        for (var i = 0; i < 40 && p.status == PaymentStatus.pending; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          p.refresh();
        }
        return p;
      }

      expect((await pay('+255 754 000 999')).status, PaymentStatus.failed);
      expect((await pay('+255 754 000 222')).status, PaymentStatus.confirmed);
      expect(
        (await brand.earnCampaigns())
            .firstWhere((c) => c.title == 'My lunch in one minute')
            .stage,
        EarnStage.review,
      );
    });
  });

  group('the team', () {
    late ApiRepositories d;
    setUpAll(() async => d = await _as('admin', Role.admin));

    test('invites an admin and takes it back', () async {
      await d.inviteAdmin('helper@example.com', 'support');
      expect('${await d.platform()}', contains('helper@example.com'));
      await d.cancelAdminInvite('helper@example.com');
      expect('${await d.platform()}', isNot(contains('helper@example.com')));
    });
    test('writes an email draft and turns a routine off', () async {
      final to = (await d.mailTargets('')).first;
      await d.writeMail(to, subject: 'Hello', message: 'Welcome to Krietas.');
      await d.mailBox();
      await d.setAutoMail(false);
      await d.turnAgent('agents', false);
      await d.assistant();
    });
  });
}
