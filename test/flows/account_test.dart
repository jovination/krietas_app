import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  accountFlows();
}

void accountFlows() {
  flow('send, edit and unsend a message', Role.creator, '/c/chats', (r) async {
    await r.tap('Azania Foods');
    await r.type('I will send it on Friday');
    await r.tap('Send');
    r.sees('I will send it on Friday');
    await r.tap('I will send it on Friday');
    await r.tap('Edit');
    await r.type('I will send it on Monday', field: 1);
    await r.tap('Save');
    r.sees('Edited');
    await r.tap('I will send it on Monday');
    await r.tap('Unsend');
    await r.tap('Unsend');
    r.misses('I will send it on Monday');
  });

  flow('opening a chat clears its unread count', Role.creator, '/c/chats', (
    r,
  ) async {
    await r.tap('Azania Foods');
    await r.tap('Back');
    await r.tap('Unread');
    r.misses('Azania Foods');
    r.sees('Case Bar');
  });

  flow(
    'badge checkout waits for phone approval',
    Role.creator,
    '/c/verification',
    (r) async {
      await r.tap('Get the verified badge');
      await r.tap('Pay with mobile money');
      await r.tap('Pay TZS 10,150');
      r.sees('Waiting for confirmation...');
      r.misses('You’re verified');
    },
  );

  flow(
    'an old confirmation link cannot start a payment',
    Role.creator,
    '/c/badge/confirm?to=1',
    (r) async {
      r.sees('No payment request');
      await r.tap('Return to checkout');
      r.sees('Pay for the badge');
    },
  );

  flow(
    'send identity details for review',
    Role.creator,
    '/c/verification/edit',
    (r) async {
      await r.tap('Continue');
      await r.tap('Continue');
      await r.tap(
        'I agree to Krietas using my ID details to verify my account.',
      );
      await r.tap('Submit');
      r.sees('Under review');
    },
  );

  flow('dark theme can be chosen', Role.creator, '/c/settings', (r) async {
    await r.tap('Appearance');
    await r.tap('Dark');
    await r.tap('Back');
    r.sees('Dark');
  });

  flow('make a tracked link', Role.creator, '/c/links', (r) async {
    await r.tap('Make a new link');
    await r.tap('Telegram');
    await r.tap('Make and copy link');
    r.sees('Telegram status');
  });

  flow(
    'delete needs the right email and a code',
    Role.creator,
    '/c/settings/delete',
    (r) async {
      await r.tap('Send me a code');
      r.sees('Send me a code');
      await r.type('designer@jovinshija.tech');
      await r.tap('Send me a code');
      r.sees('Delete permanently');
      await r.type('1234', field: 1);
      await r.tap('Delete permanently');
      r.misses('This can’t be undone');
    },
  );

  flow('the plus button opens a page from the sheet', Role.creator, '/c', (
    r,
  ) async {
    await r.tap('Create');
    await r.tap('Add to portfolio');
    r.sees('Add work');
  });
}
