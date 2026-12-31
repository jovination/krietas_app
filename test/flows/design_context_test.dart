import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/services/sample_data.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  contextFlows();
}

void contextFlows() {
  testWidgets('Selected portfolio work belongs to the displayed creator', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.brand, '/people/jovination');
    await r.tap('Lime case');
    r.sees('Lime case');
    r.sees('Jovination');
    r.sees('1.2K');
    r.misses('Alice');
    await r.close();
  });
  testWidgets(
    'Local guest entry keeps the inviter and returns login to the selected campaign',
    (t) async {
      final r = Robot(t);
      await r.open(null, '/invite/neema');
      r.sees('Neema invited you');
      await r.tap('Join Krietas');
      expect(
        GoRouter.of(t.element(find.byType(Scaffold).last))
            .state
            .uri
            .queryParameters['from'],
        'neema',
      );
      await r.close();
      await r.open(null, '/campaigns/funky-phone');
      r.sees('Funky phone launch');
      await r.tap('Join to apply');
      await r.tap('I have an account');
      await r.type('creator@example.test');
      await r.tap('Send OTP');
      final semantics = t.ensureSemantics();
      try {
        expect(find.bySemanticsLabel('Code'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
      await r.type('1234');
      r.sees('Funky phone launch');
      expect(
        GoRouter.of(t.element(find.byType(Scaffold).last)).state.uri.path,
        '/c/campaigns/funky-phone',
      );
      await r.close();
    },
  );
  testWidgets('Brand filters only known connected platforms', (t) async {
    final data = SampleRepositories(delay: Duration.zero);
    final people = (await data.creators()).people;
    final connected = people
        .where((p) => data.creatorPlatforms(p.id).contains(Platform.instagram))
        .toList();
    final r = Robot(t);
    await r.open(Role.brand, '/b/discover', data: data, theme: 'dark');
    await r.tap('Filter creators');
    await r.tap('Instagram');
    await r.tap('Show ${connected.length} creators');
    r.sees(connected.first.name);
    final unknown = people.firstWhere(
      (p) => data.creatorPlatforms(p.id).isEmpty,
    );
    r.misses(unknown.name);
    await r.close();
  });
  testWidgets(
    'Brand revision and cancellation target only the displayed mock delivery',
    (t) async {
      final r = Robot(t);
      final d = SampleRepositories(delay: Duration.zero);
      await r.open(Role.brand, '/b/deliverables/ramadan-jovination', data: d);
      r.sees('Version 2');
      await r.tap('Approve and release payout');
      r.sees('Release to Jovination');
      await r.tap('Cancel');
      expect(
        (await d.delivery('ramadan-jovination'))!.status,
        JobStatus.review,
      );
      await r.tap('Request revision');
      await r.tap('Caption');
      await r.type('Mock revision of the second hook.');
      await r.tap('Send request');
      final saved = (await d.delivery('ramadan-jovination'))!;
      expect(saved.revisionNote, 'Mock revision of the second hook.');
      expect(saved.revisionTopics, contains('Caption'));
      expect(saved.note, contains('Two hooks'));
      expect(saved.status, JobStatus.revision);
      expect((await d.delivery('lunchbox-alice'))!.revisionNote, isEmpty);
      await r.close();
    },
  );
  testWidgets(
    'Admin document preview and campaign send-back use the selected brand',
    (t) async {
      final r = Robot(t);
      final d = SampleRepositories(delay: Duration.zero);
      final check = (await d.checks()).firstWhere(
        (c) => c.userId == 'zanzibar',
      );
      await r.open(Role.admin, '/a/reviews/zanzibar', data: d, theme: 'dark');
      r.sees('Business and identity');
      await r.tap(check.files.first.$1);
      r.sees(check.files.first.$2);
      await r.tap('Close');
      await r.tap('Approve');
      r.sees('Approve Zanzibar Stays?');
      await r.tap('Cancel');
      expect(
        (await d.checks()).firstWhere((c) => c.userId == 'zanzibar').kyc,
        Kyc.review,
      );
      await r.close();
      await r.open(Role.admin, '/a/campaigns/porridge', data: d);
      await r.tap('Send back');
      await r.type('Please specify the required clip length.');
      await r.tap('Send back');
      final updated = (await d.brandCampaign('porridge'))!;
      expect(updated.stage, CampaignStage.changes);
      expect(updated.note, 'Please specify the required clip length.');
      await r.close();
    },
  );
  testWidgets('Missing project never renders an unrelated sample', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/work/unavailable/submit');
    r.sees('No project here');
    r.misses('Add your files');
    await r.close();
  });
  testWidgets('Existing application cannot be replaced through a direct link', (
    t,
  ) async {
    final r = Robot(t);
    final d = SampleRepositories(delay: Duration.zero);
    await r.open(Role.creator, '/c/campaigns/ramadan/apply', data: d);
    r.sees('Open my work');
    r.misses('Send proposal');
    await expectLater(
      d.apply(Sample.ramadan, 200000, 'Duplicate'),
      throwsStateError,
    );
    expect((await d.job('ramadan'))!.status, JobStatus.accepted);
    await r.close();
  });
  testWidgets('Admin public profile opens the existing Case Bar thread', (
    t,
  ) async {
    final r = Robot(t);
    final d = SampleRepositories(delay: Duration.zero);
    await r.open(Role.admin, '/people/case-bar', data: d, theme: 'dark');
    await r.tap('Message');
    r.sees('Case Bar');
    final thread = d.chat(Role.admin, 'case-bar')!;
    expect(thread.id, 'caseBar');
    expect(thread.messages, isNotEmpty);
    expect(d.chat(Role.admin, 'caseBar')!.unread, 0);
    expect(d.chat(Role.admin, 'no-such-account'), isNull);
    await r.close();
  });
}
