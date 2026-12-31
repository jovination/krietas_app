// What the Krietas team does on their phone, from the overview to the end.
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  adminFlows();
}

void adminFlows() {
  flow('approve a person', Role.admin, '/a', (a) async {
    a.sees('4 people waiting');
    await a.tap('Verifications');
    await a.tap('Jack');
    a.sees('Jack Mwakyusa');
    await a.tap('Approve');
    a.sees('Approve Jack?');
    await a.tap('Approve');
    a.sees('Jack is verified');
    await a.tap('See who is waiting');
    a.sees('3 people');
    a.misses('Jack');
  });

  flow('ask a person to fix their details', Role.admin, '/a/reviews/ben', (
    a,
  ) async {
    await a.tap('Reject');
    await a.tap('Name');
    await a.type('Your name does not match the card.');
    await a.tap('Reject');
    a.sees('Verification rejected');
    await a.tap('Rejected');
    a.sees('Ben');
  });

  flow('approve a campaign and send one back', Role.admin, '/a/campaigns', (
    a,
  ) async {
    await a.tap('Funky phone launch');
    await a.tap('Approve');
    a.sees('Funky phone launch is live');
    await a.tap('See what is waiting');
    await a.tap('In review');
    a.misses('Funky phone launch');
    await a.tap('Morning porridge');
    await a.tap('Send back');
    await a.type('Please say how many videos you need.');
    await a.tap('Send back');
    a.sees('Sent back to the brand');
  });

  flow('release project funds', Role.admin, '/a/funds', (a) async {
    await a.tap('Ramadan breakfast stories');
    a.sees('TZS 427,500');
    await a.tap('Release payout', last: true);
    a.sees('Release TZS 427,500?');
    await a.tap('Release payout');
    a.sees('Now in Jovination’s balance');
    await a.tap('Done');
    a.sees('Overview');
  });

  flow('pay withdrawals', Role.admin, '/a/withdrawals', (a) async {
    a.sees('3 requests');
    await a.tap('Jovination, TZS 200,000');
    await a.tap('Approve payout', last: true);
    await a.tap('Send with Snippe');
    a.sees('On its way to Jovination now');
    await a.tap('Next withdrawal');
    a.sees('Alice');
    await a.tap('Approve payout', last: true);
    await a.tap('I paid it myself');
    await a.type('RKL8M2Q7XT');
    await a.tap('Mark as paid');
    a.sees('Marked as paid');
  });

  flow('reject a withdrawal', Role.admin, '/a/withdrawals/ben', (a) async {
    await a.tap('Reject', last: true);
    await a.type('The name does not match.');
    await a.tap('Reject');
    a.sees('Withdrawal rejected');
  });

  flow('suspend and activate a user', Role.admin, '/a/users', (a) async {
    await a.tap('Ben');
    await a.tap('More actions');
    await a.tap('Suspend user');
    await a.tap('Suspend');
    a.sees('Suspended');
    await a.tap('More actions');
    await a.tap('Activate user');
    await a.tap('Activate');
    a.misses('Suspended');
  });

  flow('filter users', Role.admin, '/a/users', (a) async {
    await a.tap('Filter');
    await a.tap('Waiting');
    await a.tap('Show users');
    a.sees('Jack');
    a.misses('Jovination');
    await a.type('ben');
    a.misses('Jack');
  });

  flow('look into a payment', Role.admin, '/a/transactions', (a) async {
    await a.tap('Azania Foods, TZS 502,425');
    a.sees('Snippe');
    await a.tap('Full record');
    a.sees('Project fund');
  });

  flow('close a report', Role.admin, '/a/reports', (a) async {
    await a.tap('Case Bar');
    a.sees('Asked to pay outside Krietas');
    await a.tap('Close report');
    await a.type('We warned them.');
    await a.tap('Mark as resolved');
    a.sees('Report closed');
  });

  flow('change fees safely', Role.admin, '/a/platform/fees', (a) async {
    a.sees('TZS 495,000');
    await a.type('12');
    a.sees('TZS 504,000');
    await a.tap('Save changes');
    a.sees('Confirm it’s you');
    await a.tap('Use passkey');
    a.sees('Saved');
  });

  flow('invite an admin', Role.admin, '/a/admins', (a) async {
    await a.type('neema@example.com');
    await a.tap('Support');
    await a.tap('Send invitation');
    await a.tap('Use passkey');
    a.sees('Support · expires in 7 days');
  });

  flow('work with FRIDAY', Role.admin, '/a/friday', (a) async {
    await a.type('Which brands should we write to?');
    await a.tap('Send');
    a.sees('I’m working on it');
    await a.tap('Leads');
    await a.tap('Mbezi Bakery');
    await a.tap('Send email');
    a.sees('Emailed');
    await a.tap('Record a reply');
    await a.tap('Save reply');
    a.sees('Interested');
  });

  flow('answer an email', Role.admin, '/a/email', (a) async {
    await a.tap('Azania Foods');
    await a.tap('Edit answer');
    await a.type('Yes, tap Edit on the campaign.');
    await a.tap('Save draft');
    a.sees('Yes, tap Edit');
    await a.tap('Send this answer');
    a.sees('Reply sent');
  });

  flow('every page in the menu opens', Role.admin, '/a/menu', (a) async {
    expect(a.words(), contains('Krietas team'));
    await a.tap('Platform settings');
    a.sees('Admin invitations');
  });
}
