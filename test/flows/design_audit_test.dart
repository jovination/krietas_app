import 'package:krietas/ui/core/widgets/pages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/services/sample_brand.dart';
import 'package:krietas/data/services/sample_data.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/widgets/pill_slider.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  auditFlows();
}

void auditFlows() {
  flow('Creator finishes optional setup at home', null, '/welcome', (r) async {
    await r.tap('Sign up');
    await r.type('Sample Creator');
    await r.type('creator@example.test', field: 1);
    await r.tap('Continue');
    await r.type('1234');
    await r.tap('Continue as a creator');
    await r.tap('Continue');
    await r.tap('Skip for now');
    await r.tap('Skip for now');
    await r.tap('Finish later');
    await r.tap('Go to home');
    await r.tap('Not now');
    await r.tap('Not now');
    final context = r.t.element(find.byType(Scaffold).last);
    expect(GoRouter.of(context).state.uri.path, '/c');
  });

  testWidgets('Creator filters then submits the reviewed Ramadan proposal', (
    t,
  ) async {
    final r = Robot(t);
    final data = SampleRepositories(delay: Duration.zero, jobs: []);
    await r.open(Role.creator, '/c/campaigns', data: data);
    await r.tap('Filters');
    await r.tap('Food & Beverage');
    await r.tap('Story');
    await r.tap('Instagram');
    await r.tap('Show 1 result');
    r.misses('Funky phone launch');
    await r.tap('Ramadan breakfast stories');
    await r.tap('Apply to campaign');
    final slider = find.byType(PillSlider);
    await t.ensureVisible(slider);
    await r.settle();
    final rect = t.getRect(slider);
    await t.tapAt(rect.center);
    await r.settle();
    r.sees('TSH 400,000');
    r.sees('TSH 380,000');
    await r.tap('Continue');
    await r.type('An isolated mock family recipe.');
    await r.tap('Golden hour');
    await r.tap('Continue');
    r.sees('1 piece');
    r.sees('An isolated mock family recipe.');
    await r.tap('Send proposal');
    r.sees('Proposal sent');
    final saved = (await data.jobs()).single;
    expect(saved.campaign.id, 'ramadan');
    expect(saved.status, JobStatus.pending);
    expect(saved.price, 400000);
    expect(saved.idea, 'An isolated mock family recipe.');
    expect(saved.pastWork, ['One take']);
    await r.close();
  });

  testWidgets('Case Bar revision keeps its context and every mock attachment', (
    t,
  ) async {
    final r = Robot(t);
    final data = SampleRepositories(delay: Duration.zero);
    await r.open(
      Role.creator,
      '/c/work',
      data: data,
      theme: 'dark',
      uploads: FixtureUploads(['lime-case-revision.mp4', 'photo-01.jpg']),
    );
    await r.tap('Lime case unboxing');
    await r.tap('Upload a new version');
    r.sees('Case Bar');
    await r.tap('Add a file');
    await r.tap('Done');
    await r.tap('Add another file');
    await r.tap('Done');
    await r.tap('Continue');
    await r.tap('Not yet');
    await r.type('Extended the grip shot.');
    await r.tap('Continue');
    for (final text in [
      'lime-case-revision.mp4',
      'photo-01.jpg',
      'Lime case unboxing',
      ...Sample.limeCase.needs,
      'Extended the grip shot.',
    ]) {
      await t.scrollUntilVisible(
        find.textContaining(text),
        120,
        scrollable: find.byType(Scrollable).hitTestable().last,
      );
      r.sees(text);
    }
    await t.scrollUntilVisible(
      find.textContaining('ask for another change'),
      220,
      scrollable: find.byType(Scrollable).hitTestable().last,
    );
    r.sees('Case Bar will approve it or ask for another change.');
    expect(r.words(), isNot(contains('Azania')));
    await r.tap('Submit new version');
    r.sees('Under review');
    final job = (await data.job('lime-case'))!;
    expect(job.campaign.brand.id, 'case-bar');
    expect(job.files, [
      'file:///fixture/lime-case-revision.mp4',
      'file:///fixture/photo-01.jpg',
    ]);
    expect(job.note, 'Extended the grip shot.');
    expect(job.postedOn, 'Not yet');
    expect((await data.job('ramadan'))!.status, JobStatus.accepted);
    await r.tap('Update submission');
    r.sees('lime-case-revision.mp4');
    r.sees('photo-01.jpg');
    await r.close();
  });

  testWidgets(
    'Brand home opens the creator and campaign of each pending task',
    (t) async {
      final r = Robot(t);
      final data = SampleRepositories(delay: Duration.zero);
      await r.open(Role.brand, '/b', data: data);
      await r.tap('Review the work');
      r.sees('Jovination');
      r.sees('Version 2');
      r.misses('Waiting for version 2');
      final context = t.element(find.byType(Scaffold).last);
      expect(
        GoRouter.of(context).state.uri.path,
        '/b/deliverables/ramadan-jovination',
      );
      GoRouter.of(context).pop();
      await r.settle();
      await r.tap('Fund Alice');
      r.sees('Alice');
      expect(
        GoRouter.of(t.element(find.byType(Scaffold).last)).state.uri.path,
        '/b/campaigns/ramadan/fund/alice',
      );
      await r.close();
    },
  );

  for (final accept in [false, true]) {
    testWidgets(
      'People ${accept ? "accepts" : "rejects"} only selected Alice on Ramadan',
      (t) async {
        final r = Robot(t);
        final data = SampleRepositories(delay: Duration.zero);
        final alice = (await data.proposal('ramadan', 'alice'))!;
        await data.setProposal(alice, ProposalStage.pending);
        await r.open(
          Role.brand,
          '/b/campaigns/ramadan',
          data: data,
          theme: accept ? 'light' : 'dark',
        );
        await r.tap('People');
        await r.tap('Alice');
        r.sees(alice.idea);
        if (accept) {
          await r.tap('Accept');
          r.sees('Add project funds');
          r.sees('Alice');
          GoRouter.of(t.element(find.byType(Scaffold).last)).pop();
          await r.settle();
          r.sees('Add funds');
        } else {
          await r.tap('Reject');
          r.sees('Decline Alice’s proposal');
          await r.tap('Reject');
          r.misses('Alice');
        }
        expect(
          (await data.proposal('ramadan', 'alice'))!.stage,
          accept ? ProposalStage.accepted : ProposalStage.rejected,
        );
        for (final p in SampleBrand.proposals.where(
          (p) => p.creator.id != 'alice' || p.campaignId != 'ramadan',
        )) {
          expect(
            (await data.proposal(p.campaignId, p.creator.id))!.stage,
            p.stage,
          );
        }
        await r.close();
      },
    );
  }
  testWidgets(
    'Brand post retains the six-step brief and calculated highest total',
    (t) async {
      final r = Robot(t);
      final data = SampleRepositories(delay: Duration.zero);
      await r.open(Role.brand, '/b/post', data: data);
      await r.type('Local product test');
      await r.tap('Continue');
      await r.tap('Tech');
      await r.type('Test footage of the new device.');
      await r.tap('Continue');
      await r.tap('One more');
      r.sees('TSH 2,400,000');
      await r.tap('Continue');
      await r.tap('Continue');
      await r.tap('Photo');
      await r.tap('Video');
      await r.tap('YouTube');
      await r.tap('Continue');
      r.sees('Local product test');
      r.sees('Photo');
      r.sees('Test footage of the new device.');
      await r.tap('Submit for review');
      r.sees('In review');
      final c = (await data.brandCampaigns()).first;
      expect(c.stage, CampaignStage.review);
      expect(c.campaign.category, 'Tech');
      expect(c.places, 4);
      expect(c.campaign.max * c.places, 2400000);
      expect(c.campaign.contentTypes, ['Photo']);
      expect(c.campaign.platforms, contains(Platform.youtube));
      expect(c.campaign.needs, isNotEmpty);
      await r.close();
    },
  );

  testWidgets(
    'Recorded rejection reaches only the selected Creator and resubmits into the same queue',
    (t) async {
      final r = Robot(t);
      final data = SampleRepositories(delay: Duration.zero);
      await data.submitVerification(await data.account());
      await r.open(Role.admin, '/a/reviews/jovination', data: data);
      await r.tap('Reject');
      await r.type('Mock document needs the reverse side.');
      await r.tap('Reject');
      expect(
        (await data.account()).reviewReason,
        'Mock document needs the reverse side.',
      );
      expect(
        (await data.checks()).firstWhere((c) => c.userId == 'ben').kyc,
        Kyc.review,
      );
      await r.close();
      await r.open(Role.creator, '/c/verification', data: data, theme: 'dark');
      r.sees('Verification declined');
      r.sees('Mock document needs the reverse side.');
      r.sees('Rejected');
      await r.tap('Update details');
      await r.tap('Continue');
      await r.tap('Continue');
      await r.tap(
        'I agree to Krietas using my ID details to verify my account.',
      );
      await r.tap('Submit');
      r.sees('Under review');
      final check = (await data.checks()).singleWhere(
        (c) => c.userId == 'jovination',
      );
      expect(check.kyc, Kyc.review);
      expect(check.reason, isEmpty);
      expect(check.files.single.$2, (await data.account()).document);
      expect(check.socials, isNotEmpty);
      await r.close();
    },
  );

  testWidgets(
    'Bank destination persists across mock withdrawal confirmation without moving money',
    (t) async {
      final r = Robot(t);
      final data = SampleRepositories(delay: Duration.zero);
      await r.open(Role.creator, '/c/withdraw', data: data, theme: 'dark');
      await r.tap('50,000');
      await r.tap('Change');
      await r.tap('Use a bank account');
      await r.type('Example Bank');
      await r.type('Sample Account', field: 1);
      await r.type('00001234', field: 2);
      await r.tap('Save account');
      r.sees('To Example Bank');
      await r.tap('Withdraw TSH 50,000');
      r.sees('00001234');
      r.sees('Payout fee');
      r.sees('You receive');
      expect((await data.wallet()).available, Sample.wallet.available);
      await r.close();
    },
  );

  testWidgets(
    'Public brand website requests HTTPS and offers copy if no browser is available',
    (t) async {
      final r = Robot(t);
      final urls = <String>[];
      var available = true;
      await r.open(
        Role.creator,
        '/people/azania',
        openWebsite: (uri) async {
          urls.add(uri.toString());
          return available;
        },
      );
      Future<void> openSite() async {
        final row = find.byWidgetPredicate(
          (w) => w is LinkRow && w.sub == 'Website',
        );
        await Scrollable.ensureVisible(t.element(row), alignment: .45);
        await r.settle();
        await t.tapAt(t.getCenter(row));
        await r.settle();
      }

      await openSite();
      expect(urls, ['https://azaniafoods.co.tz']);
      available = false;
      await openSite();
      r.sees('Browser unavailable');
      r.sees('Copy website address');
      await r.close();
    },
  );

  testWidgets(
    'Funding overview, breakdown and checkout reference the same mock proposals',
    (t) async {
      final data = SampleRepositories(delay: Duration.zero);
      final r = Robot(t);
      await r.open(Role.brand, '/b/campaigns/ramadan', data: data);
      r.sees('TSH 450,000');
      await r.tap('Funding');
      r.sees('1 of 2 creators funded');
      r.sees('450,000');
      r.sees('Not funded yet');
      await r.tap('Add funds');
      r.sees('Alice');
      r.sees('TSH 520,000');
      r.sees('TSH 52,000');
      r.sees('TSH 8,580');
      r.sees('TSH 580,580');
      await r.tap('Change');
      await r.tap('Airtel Money');
      await r.type('0000000000');
      await r.tap('Save number');
      r.sees('Airtel Money');
      expect(
        (await data.proposal('ramadan', 'alice'))!.stage,
        ProposalStage.accepted,
      );
      await r.close();
    },
  );
}
