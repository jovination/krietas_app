import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  creatorFlows();
}

void creatorFlows() {
  flow('a guest is asked to join before applying', null, '/guest/campaigns', (
    r,
  ) async {
    await r.tap('Ramadan breakfast stories');
    await r.tap('Join to apply');
    await r.tap('Create your account');
    r.sees('Create your');
  });

  testWidgets('apply to a campaign in three steps', (t) async {
    final r = Robot(t);
    await r.open(
      Role.creator,
      '/c/campaigns/lime-case/apply',
      data: SampleRepositories(delay: Duration.zero, jobs: []),
    );
    r.sees('Name your price');
    await r.tap('Continue');
    await r.type('I film an unboxing at the market.');
    await r.tap('Continue');
    r.sees('Ready to send?');
    await r.tap('Send proposal');
    r.sees('Proposal sent');
    await r.tap('See my applications');
    r.sees('My work');
    await r.close();
  });

  flow('submit work and see it under review', Role.creator, '/c/work/ramadan', (
    r,
  ) async {
    await r.tap('Submit your work');
    await r.tap('Add a file');
    await r.tap('Done');
    await r.tap('Continue');
    await r.type('instagram.com/reel/abc');
    await r.tap('Continue');
    await r.tap('Submit for review');
    r.sees('Under review');
    r.sees('instagram.com/reel/abc');
  });

  flow('withdraw money, then cancel it', Role.creator, '/c/earnings', (
    r,
  ) async {
    await r.tap('Withdraw');
    await r.tap('50,000');
    await r.tap('Withdraw TZS 50,000');
    await r.tap('Use passkey');
    r.sees('On its way');
    await r.tap('See withdrawals');
    await r.tap('TZS 50,000');
    await r.tap('Cancel withdrawal');
    await r.tap('Cancel it');
    r.sees('Withdrawals');
    r.sees('TZS 427,500');
  });

  flow(
    'a withdrawal below the minimum is not possible',
    Role.creator,
    '/c/withdraw',
    (r) async {
      await r.tap('5');
      await r.tap('000');
      await r.tap('Withdraw TZS 5,000');
      r.misses('Use passkey');
    },
  );

  flow('edit profile and change the price range', Role.creator, '/c/profile', (
    r,
  ) async {
    await r.tap('Edit profile');
    await r.tap('Continue');
    await r.tap('Continue');
    await r.tap('Save changes');
    r.sees('Jovination');
  });
}
