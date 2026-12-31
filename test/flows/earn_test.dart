import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/demo_mobile_money.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/earn.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/use_cases/earn_rules.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  rules();
  brandEarn();
  adminEarn();
  creatorEarn();
  everyPage();
}

void rules() {
  test('links belong to the right platform', () {
    expect(platformOfLink('tiktok.com/@a/video/1'), Platform.tiktok);
    expect(platformOfLink('https://vm.tiktok.com/x1'), Platform.tiktok);
    expect(platformOfLink('https://youtu.be/abc'), Platform.youtube);
    expect(platformOfLink('www.instagram.com/reel/1'), Platform.instagram);
    expect(platformOfLink('nottiktok.com/@a'), isNull);
    expect(platformOfLink('tiktok.com.evil.io/@a'), isNull);
    expect(platformOfLink('tiktok.com'), isNull);
    expect(platformOfLink('hello'), isNull);
    expect(followerCount('34.2K'), 34200);
    expect(followerCount('1.1M'), 1100000);
  });

  test('a video is decided once and drafts survive', () async {
    final data = SampleRepositories(delay: Duration.zero);
    await data.approveVideo('breakfast-friends-jack');
    await data.rejectVideo('breakfast-friends-jack', 'Too late');
    final v = (await data.earnVideos()).firstWhere(
      (v) => v.id == 'breakfast-friends-jack',
    );
    expect(v.status, EarnStatus.approved);
    final c = (await data.earnCampaign('breakfast-friends'))!;
    await data.saveEarn(c.copyWith(stage: EarnStage.draft));
    final next = SampleRepositories(delay: Duration.zero)
      ..restoreAttachments(data.attachmentRecords());
    final again = (await next.earnCampaign('breakfast-friends'))!;
    expect(again.stage, EarnStage.draft);
    expect(again.each, 25000);
  });

  test('earnings stop at the share of one creator', () async {
    final data = SampleRepositories(delay: Duration.zero);
    final c = (await data.earnCampaign('breakfast-friends'))!;
    const v = EarnVideo(
      id: 'x',
      campaignId: 'breakfast-friends',
      creator: Person(id: 'a', name: 'A', handle: '@a', photo: ''),
      platform: Platform.tiktok,
      views: 90000,
      likes: 0,
      comments: 0,
      shares: 0,
    );
    expect(v.earned(c), 25000);
  });
}

void brandEarn() {
  flow('a brand reviews and approves a video', Role.brand, '/b', (r) async {
    await r.tap('Review 3 videos');
    r.sees('To review');
    await r.tap('Jack');
    r.sees('8,900');
    await r.tap('Play video');
    r.sees('Video by Jack');
    await r.tap('Close');
    await r.tap('See all analytics');
    r.sees('views in 7 days');
    await r.tap('Decide');
    await r.tap('Approve video');
    r.sees('Jack has earned');
    await r.tap('Approve');
    r.sees('Video approved');
    await r.tap('See all videos');
    r.sees('Pays on');
    await r.tap('Money');
    r.sees('475,000');
  });

  flow(
    'a brand asks for a fix and turns a video down',
    Role.brand,
    '/b/earn/breakfast-friends?tab=1',
    (r) async {
      await r.tap('Zuhura');
      await r.tap('Decide');
      await r.tap('Ask for a fix');
      await r.type('Please add the paid video label.');
      await r.tap('Send request');
      r.sees('Sent to Zuhura');
      await r.tap('See all videos');
      r.sees('Waiting for a fix');
      await r.tap('Jack');
      await r.tap('Decide');
      await r.tap('Don’t accept');
      await r.type('This is not your own video.');
      await r.tap('Don’t accept');
      r.sees('Video not accepted');
      await r.tap('See all videos');
      r.sees('Not accepted');
    },
  );

  testWidgets('a brand creates a campaign and pays for the views', (t) async {
    final semantics = t.ensureSemantics();
    final r = Robot(t);
    var status = PaymentStatus.pending;
    final data = SampleRepositories(
      delay: Duration.zero,
      paymentStatus: (_) => status,
    );
    await r.open(Role.brand, '/b', data: data);
    await r.tap('Create');
    await r.tap('Create and earn');
    r.sees('Step 1 of 6');
    await r.type('Sunday pancakes');
    await r.tap('Continue');
    await r.type('Show pancakes made with our flour.');
    await r.tap('Continue');
    await r.tap('YouTube');
    await r.tap('Everyone');
    await r.tap('50K');
    r.sees('50,000');
    await r.tap('Continue');
    await r.tap('30 days');
    await r.tap('Continue');
    await r.tap('1M');
    await r.tap('Fewer creators');
    r.sees('66,666 views each');
    await r.tap('500K');
    await r.tap('More creators');
    r.sees('25,000 views each');
    await r.tap('Continue');
    r.sees('Sunday pancakes');
    r.sees('Everyone, 50,000+');
    await r.tap('Continue to payment');
    r.sees('558,250');
    await r.tap('Pay TZS 558,250');
    r.sees('Waiting for confirmation');
    // Nothing is posted while the payment is open.
    expect(
      (await data.earnCampaigns())
          .firstWhere((c) => c.title == 'Sunday pancakes')
          .stage,
      EarnStage.draft,
    );
    status = PaymentStatus.confirmed;
    await t.pump(const Duration(seconds: 1));
    await r.settle();
    r.sees('Payment received');
    await r.tap('Continue');
    r.sees('In review');
    await r.tap('See my campaigns');
    r.sees('Sunday pancakes');
    await r.close();
    semantics.dispose();
  });

  flow('a brand keeps a draft', Role.brand, '/b/earn/new', (r) async {
    await r.type('Half an idea');
    await r.tap('Leave');
    await r.tap('Save and leave');
    r.sees('Half an idea');
    await r.tap('Delete draft');
    await r.tap('Delete');
    r.misses('Half an idea');
  });

  flow(
    'a brand finds Create and earn in its campaigns and closes one',
    Role.brand,
    '/b/campaigns',
    (r) async {
      // The cards carry the same words on their badge.
      await r.t.tap(find.text('Create and earn').first);
      await r.settle();
      r.misses('Ramadan breakfast stories');
      r.sees('3 videos to review');
      await r.tap('Breakfast with friends');
      r.sees('12 of 20');
      await r.tap('More');
      await r.tap('Close campaign');
      r.sees('goes to your wallet');
      await r.tap('Close campaign');
      r.misses('Breakfast with friends');
    },
  );

  flow('a brand edits a paid campaign', Role.brand, '/b/earn/before-work', (
    r,
  ) async {
    await r.tap('Edit campaign');
    await r.type('Breakfast at 6');
    for (var i = 0; i < 4; i++) {
      await r.tap('Continue');
    }
    r.sees('already paid for');
    await r.tap('Continue');
    await r.tap('Save changes');
    r.sees('Breakfast at 6');
  });

  flow(
    'a brand can’t open another brand’s campaign',
    Role.brand,
    '/b/earn/lunchbox-ideas',
    (r) async {
      r.sees('Not here any more');
    },
  );
}

void adminEarn() {
  flow('the team approves a brand campaign', Role.admin, '/a', (r) async {
    await r.tap('Create and earn');
    r.sees('Waiting for approval');
    r.sees('Late reviews');
    await r.tap('Breakfast before work');
    await r.tap('Approve');
    r.sees('is live');
    await r.tap('See all campaigns');
    r.misses('Waiting for approval');
  });

  flow(
    'the team sends a brand campaign back',
    Role.admin,
    '/a/earn/before-work',
    (r) async {
      await r.tap('Send back');
      await r.type('Please say what the video must show.');
      await r.tap('Send back');
      r.misses('Waiting for approval');
    },
  );

  flow('the team decides a late review', Role.admin, '/a/earn', (r) async {
    await r.tap('Zuhura’s video');
    await r.tap('Decide');
    await r.tap('Approve video');
    await r.tap('Approve');
    r.sees('Video approved');
    await r.tap('See all campaigns');
    r.misses('Late reviews');
  });

  testWidgets('the team pays before creators see its own campaign', (t) async {
    final semantics = t.ensureSemantics();
    final r = Robot(t);
    var status = PaymentStatus.pending;
    final data = SampleRepositories(
      delay: Duration.zero,
      paymentStatus: (_) => status,
    );
    Future<EarnStage> stage() async => (await data.earnCampaigns())
        .firstWhere((c) => c.title == 'Krietas in one word')
        .stage;
    await r.open(Role.admin, '/a/campaigns', data: data);
    await r.tap('Create and earn');
    r.misses('Funky phone launch');
    await r.tap('New Create and earn');
    await r.type('Krietas in one word');
    await r.tap('Continue');
    await r.type('Say one word about Krietas.');
    await r.tap('Continue');
    await r.tap('Continue');
    await r.tap('Continue');
    r.sees('1,000,000');
    await r.tap('Continue');
    r.sees('Creators see it once it’s paid.');
    await r.tap('Continue to payment');
    // The 10% fee is on top, as for a brand.
    r.sees('Krietas fee (10%)');
    r.sees('TZS 100,000');
    r.sees('Add your number');
    await r.tap('Add');
    await r.type('0754 000 222');
    await r.tap('Pay with this number');
    r.sees('0754 000 222');
    await r.tap('Pay TZS 1,116,500');
    r.sees('Waiting for confirmation');
    expect(await stage(), EarnStage.draft);
    status = PaymentStatus.confirmed;
    await t.pump(const Duration(seconds: 1));
    await r.settle();
    r.sees('Payment received');
    r.sees('Creators can join now.');
    expect(await stage(), EarnStage.open);
    await r.tap('See campaign');
    r.sees('Krietas in one word');
    await r.tap('Videos');
    r.sees('No videos yet');
    await r.close();
    semantics.dispose();
  });

  flow('the team finds a campaign it has not paid for', Role.admin, '/a/earn', (
    r,
  ) async {
    r.misses('Not paid yet');
    await r.tap('New Create and earn');
    await r.type('Half an idea');
    await r.tap('Leave');
    await r.tap('Save and leave');
    await r.tap('Half an idea');
    r.sees('Check and pay');
    await r.tap('Continue to payment');
    r.sees('Add your number');
  });

  testWidgets('the team opens its draft from the list and the campaign', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    final r = Robot(t);
    final data = SampleRepositories(delay: Duration.zero);
    final open = (await data.earnCampaigns()).firstWhere((c) => c.byKrietas);
    await data.saveEarn(open.copyWith(stage: EarnStage.draft));
    await r.open(Role.admin, '/a/earn', data: data);
    r.sees('Not paid yet');
    r.sees('Creators see it once it’s paid');
    await r.close();
    await r.open(Role.admin, '/a/earn/${open.id}', data: data);
    r.sees('Not paid yet');
    await r.tap('Continue to payment');
    r.sees('Add your number');
    await r.close();
    semantics.dispose();
  });

  flow(
    'the team never pays for a brand',
    Role.admin,
    '/a/earn/before-work/pay',
    (r) async {
      r.sees('Not here any more');
    },
  );

  flow(
    'a brand still decides its own videos',
    Role.admin,
    '/a/earn/video/breakfast-friends-jack',
    (r) async {
      r.misses('Decide');
    },
  );
}

void creatorEarn() {
  flow(
    'a creator joins, adds a link and sees the numbers',
    Role.creator,
    '/c/earn/talk-krietas',
    (r) async {
      r.sees('You can join');
      await r.tap('Join');
      await r.type('https://example.com/video/12345');
      r.sees('That isn’t a');
      await r.type('https://www.instagram.com/reel/abc');
      r.sees('620');
      r.sees('Shares');
      await r.tap('Submit');
      r.sees('Your analytics');
      r.sees('TZS 620');
      r.sees('Under review');
      await r.tap('Close');
      r.sees('For you');
    },
  );

  flow(
    'a creator who doesn’t match can’t join',
    Role.creator,
    '/c/earn/golden-trip',
    (r) async {
      r.sees('You can’t join yet');
      r.misses('Join');
    },
  );

  flow('a wrong platform is refused', Role.creator, '/c/earn/golden-trip/add', (
    r,
  ) async {
    await r.type('https://youtu.be/abcdef');
    r.sees('isn’t on YouTube');
  });

  flow('a creator sends a fixed video again', Role.creator, '/c/work', (
    r,
  ) async {
    await r.tap('Lunchbox ideas');
    r.sees('Case Bar asked for a fix');
    await r.tap('Send it again');
    await r.type('tiktok.com/@jovination/video/2');
    await r.tap('Submit');
    r.sees('Under review');
  });

  flow('all videos open from insights', Role.creator, '/c/insights', (r) async {
    await r.tap('See all analytics');
    r.sees('26,150');
    r.sees('TZS 13,750');
    await r.tap('Show how you find work on Krietas');
    r.sees('Approved, paid to you on 3 Jan');
    await r.tap('Close');
    // The list is still where it was left, with its heading above it.
    expect(find.text('Every video', skipOffstage: false), findsOneWidget);
  });

  flow(
    'a creator practises with prompts',
    Role.creator,
    '/c/earn/talk-krietas/add',
    (r) async {
      await r.tap('No video yet? Record with prompts');
      await r.tap('How I get paid');
      r.sees('Tell the story of one paid job');
      await r.tap('Record with prompts');
      await r.tap('Start');
      await r.t.pump(const Duration(seconds: 7));
      r.sees('Prompt 2 of 4');
      await r.tap('Finish');
      r.sees('You’re ready to film');
      r.sees('Nothing was filmed');
      await r.tap('I posted it, add my link');
      r.sees('Where did you post it?');
    },
  );

  for (final (role, path) in const [
    (Role.brand, '/b/post'),
    (Role.brand, '/b/earn/new'),
    (Role.admin, '/a/earn/new'),
  ]) {
    flow('a new campaign has no picture of ours: $path', role, path, (r) async {
      r.sees('Add a cover');
      r.misses('Change cover');
    });
  }

  flow('stories go through every campaign of a brand', Role.creator, '/c', (
    r,
  ) async {
    await r.tap('Azania');
    r.sees('Ramadan breakfast stories');
    await r.tap('Next campaign');
    r.sees('Slow Sunday mornings');
    await r.tap('See brief');
    r.sees('Keep the natural sound');
    await r.tap('Apply');
    await r.type('I bake bread with my mum every Sunday.');
    await r.tap('Send proposal');
    r.sees('Proposal sent');
    await r.tap('Next campaign');
    r.sees('Family table challenge');
    await r.tap('Next campaign');
    r.sees('Funky phone launch');
  });

  flow(
    'a story of accepted work opens the work',
    Role.creator,
    '/c/campaigns/ramadan/story',
    (r) async {
      await r.tap('See brief');
      r.misses('Apply');
      await r.tap('Open my work');
      r.sees('Ramadan breakfast stories');
      r.misses('See brief');
    },
  );

  flow('home shows the whole For you feed', Role.creator, '/c', (r) async {
    for (final text in [
      'Post a video. Earn from every view.',
      'Growth tips',
      'New brands on Krietas',
      'SHARE & EARN',
    ]) {
      await r.t.scrollUntilVisible(
        find.text(text),
        250,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      await r.settle();
      r.sees(text);
    }
  });

  flow('tips and new brands open', Role.creator, '/c/tips/2', (r) async {
    r.sees('Growth tip 2 of 3');
    r.sees('Add to portfolio');
  });
  flow('a new brand has a page', Role.creator, '/people/zuri-skin', (r) async {
    r.sees('Skincare made in Arusha.');
  });
}

/// Large text, a small phone and dark mode must not break any page.
void everyPage() {
  const pages = <(Role, String)>[
    (Role.creator, '/c'),
    (Role.creator, '/c/tips/1'),
    (Role.creator, '/c/earn'),
    (Role.creator, '/c/earn/talk-krietas'),
    (Role.creator, '/c/earn/golden-trip'),
    (Role.creator, '/c/earn/talk-krietas/add'),
    (Role.creator, '/c/earn/talk-krietas/record'),
    (Role.creator, '/c/earn/find-work/video'),
    (Role.creator, '/c/earn/first-job/video'),
    (Role.creator, '/c/earn/breakfast-friends/video'),
    (Role.creator, '/c/earn/lunchbox-ideas/video'),
    (Role.creator, '/c/earn/phone-minute/video'),
    (Role.creator, '/c/campaigns/slow-sunday/story'),
    (Role.creator, '/people/saa-watches'),
    (Role.brand, '/b/campaigns?show=earn'),
    (Role.brand, '/b/earn/new'),
    (Role.brand, '/b/earn/breakfast-friends'),
    (Role.brand, '/b/earn/breakfast-friends?tab=1'),
    (Role.brand, '/b/earn/breakfast-friends?tab=2'),
    (Role.brand, '/b/earn/before-work'),
    (Role.brand, '/b/earn/video/breakfast-friends-jack'),
    (Role.brand, '/b/earn/video/breakfast-friends-alice'),
    (Role.brand, '/b/earn/video/breakfast-friends-jack/analytics'),
    (Role.brand, '/b/earn/nothing'),
    (Role.admin, '/a/earn'),
    (Role.admin, '/a/campaigns'),
    (Role.admin, '/a/earn/new'),
    (Role.admin, '/a/earn/find-work'),
    (Role.admin, '/a/earn/lunchbox-ideas'),
    (Role.admin, '/a/earn/before-work'),
    (Role.admin, '/a/earn/video/lunchbox-ideas-zuhura'),
  ];
  for (final (role, path) in pages) {
    for (final (theme, scale) in [('dark', 1.0), ('light', 1.6)]) {
      testWidgets('$path fits, $theme at $scale', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final r = Robot(t);
        await r.open(role, path, theme: theme);
        if (scale > 1) {
          t.view.physicalSize = const Size(360, 740);
          await r.settle();
        }
        final list = find.byType(Scrollable).hitTestable();
        for (var i = 0; i < 5 && list.evaluate().isNotEmpty; i++) {
          await t.drag(list.first, const Offset(0, -600), warnIfMissed: false);
          await r.settle();
        }
        expect(t.takeException(), isNull);
        await r.close();
      });
    }
  }
}
