import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  brandFlows();
}

void brandFlows() {
  flow(
    'a brand accepts a creator and starts a funding request',
    Role.brand,
    '/b',
    (r) async {
      await r.tap('Menu');
      await r.tap('My campaigns');
      await r.tap('Ramadan breakfast stories');
      await r.tap('See 24 applications');
      await r.tap('View', last: true);
      r.sees('TZS 300,000');
      await r.tap('Accept');
      r.sees('Ben is hired');
      await r.tap('Add funds', last: true);
      r.sees('Add project funds');
      // 300,000 + 10% funding fee, from the wallet
      r.sees('From your wallet');
      r.sees('Pay TZS 330,000');
      await r.tap('Change');
      await r.tap('Pay with this number');
      // + 1.5% checkout fee
      await r.tap('Pay TZS 334,950');
      r.sees('Waiting for confirmation...');
      r.misses('Project funded');
    },
  );

  flow(
    'a brand rejects a proposal',
    Role.brand,
    '/b/campaigns/ramadan/applications',
    (r) async {
      await r.tap('View', last: true);
      await r.tap('Reject');
      r.sees('Reject this proposal?');
      await r.tap('Reject');
      r.misses('Ben');
    },
  );

  flow('a brand approves work, pays and rates', Role.brand, '/b', (r) async {
    await r.tap('Review the work');
    r.sees('Version 2');
    await r.tap('Approve and release payout');
    r.sees('TZS 427,500');
    await r.tap('Release');
    r.sees('Payout released');
    await r.tap('Rate Jovination');
    await r.tap('Send review');
    r.sees('Hired creators');
  });

  flow('a brand asks for a revision', Role.brand, '/b/deliverables', (r) async {
    await r.tap('Ramadan breakfast stories');
    await r.tap('Request revision');
    await r.type('Please show the packet longer.');
    await r.tap('Send request');
    r.sees('Asked today');
  });

  flow('a brand posts a campaign in six steps', Role.brand, '/b', (r) async {
    await r.tap('Create');
    await r.tap('Post a campaign');
    await r.type('Mango season');
    await r.tap('Continue');
    await r.type('Film your family with fresh mangoes.');
    await r.tap('Continue');
    await r.tap('One more');
    r.sees('TZS 2,400,000');
    await r.tap('Continue');
    await r.tap('Continue');
    await r.tap('Continue');
    r.sees('Mango season');
    await r.tap('Submit for review');
    r.sees('In review');
    await r.tap('Go to home');
    await r.tap('Menu');
    await r.tap('My campaigns');
    r.sees('Mango season');
  });

  flow('a draft is kept when the brand leaves', Role.brand, '/b/post', (
    r,
  ) async {
    await r.type('Half an idea');
    await r.tap('Leave');
    await r.tap('Save and leave');
    r.sees('Half an idea');
    // It can be thrown away again, after a question.
    await r.tap('Delete draft');
    r.sees('Delete this draft?');
    await r.tap('Cancel');
    r.sees('Half an idea');
    await r.tap('Delete draft');
    await r.tap('Delete');
    r.misses('Half an idea');
  });

  flow('a brand leaves and deletes what it wrote', Role.brand, '/b/post', (
    r,
  ) async {
    await r.type('Half an idea');
    await r.tap('Leave');
    await r.tap('Delete draft');
    r.sees('“Half an idea” can’t be brought back.');
    await r.tap('Delete');
    r.sees('My campaigns');
    r.misses('Half an idea');
  });

  flow('a saved draft is deleted from its form', Role.brand, '/b/campaigns', (
    r,
  ) async {
    await r.tap('Drafts');
    r.sees('Snack swap');
    await r.tap('Snack swap');
    await r.tap('Leave');
    await r.tap('Delete draft');
    await r.tap('Delete');
    r.misses('Snack swap');
  });

  flow(
    'a brand edits and closes a campaign',
    Role.brand,
    '/b/campaigns/ramadan',
    (r) async {
      await r.tap('More');
      await r.tap('Edit campaign');
      await r.type('Ramadan mornings');
      await r.tap('Continue');
      await r.tap('Continue');
      await r.tap('Save changes');
      r.sees('Ramadan mornings');
      await r.tap('More');
      await r.tap('Close campaign');
      await r.tap('Close campaign');
      r.misses('Ramadan mornings');
    },
  );

  flow('a brand filters creators and invites one', Role.brand, '/b/discover', (
    r,
  ) async {
    await r.tap('Verified');
    r.misses('Ben');
    await r.tap('Open Alice');
    await r.tap('Invite');
    await r.tap('Send invite');
    r.sees('Invite sent');
  });

  flow('a new brand sets up and must verify to post', null, '/setup/role', (
    r,
  ) async {
    await r.tap('Brand. Post campaigns and hire creators.');
    await r.tap('Continue as a brand');
    await r.type('Mama Lishe');
    await r.tap('Continue');
    await r.tap('Skip for now');
    await r.tap('Finish setup');
    r.sees('Your brand is ready');
    await r.tap('Find creators');
    await r.tap('Create');
    await r.tap('Post a campaign');
    r.sees('Verify once to post');
    await r.tap('Verify my business');
    r.sees('Business information');
  });

  flow('a brand buys the verified badge', Role.brand, '/b/verification', (
    r,
  ) async {
    await r.tap('Get the verified badge');
    r.sees('Get better applicants');
  });

  flow('a brand sees its receipts', Role.brand, '/b/billing', (r) async {
    r.sees('Where it is held');
    await r.tap('Receipt');
    r.sees('Project funding fee');
  });
}
