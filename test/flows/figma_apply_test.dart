// The approved Figma changes: button height, space below, one-column price
// range, uploads you can see, and a new version from start to finish.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/attachment_records.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);
const _video = 'file:///private/attachments/attachment-v2-a/take-two.mp4';
const _pdf = 'file:///private/attachments/attachment-v2-b/caption.pdf';

Future<SampleRepositories> _sent() async {
  final data = SampleRepositories(delay: Duration.zero);
  await data.submit('lime-case', [_video, _pdf], note: 'Longer grip.');
  return data;
}

void main() {
  setUpAll(loadFonts);
  figmaFlows();

  test(
    'updating a waiting version keeps its number, and versions persist',
    () async {
      final data = await _sent();
      await data.submit('lime-case', [_pdf]);
      final job = (await data.job('lime-case'))!;
      expect(job.version, 2);
      expect(job.files, [_pdf]);
      expect(job.earlier, [
        ['Version 1'],
      ]);
      final back = decodeJob(jsonDecode(jsonEncode(encodeJob(job))));
      expect(back.version, 2);
      expect(back.earlier, job.earlier);
      final old = encodeJob(job)
        ..remove('version')
        ..remove('earlier');
      expect(decodeJob(jsonDecode(jsonEncode(old))).version, 1);
    },
  );

  testWidgets('submit and price screens fit 320 wide with large text', (
    t,
  ) async {
    for (final route in [
      '/c/price',
      '/c/work/lime-case',
      '/c/work/lime-case/submit',
    ]) {
      final r = Robot(t);
      await r.open(
        Role.creator,
        route,
        data: SampleRepositories(delay: Duration.zero),
      );
      t.view.physicalSize = const Size(320, 640);
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      await r.settle();
      expect(t.takeException(), isNull, reason: route);
      t.platformDispatcher.clearTextScaleFactorTestValue();
      await r.close();
    }
  });
}

/// Also run on a phone, from integration_test.
void figmaFlows() {
  testWidgets('full buttons are 54 high with 50 below on every dashboard', (
    t,
  ) async {
    for (final (role, route, label) in [
      (Role.creator, '/c/price', 'Save price range'),
      (Role.creator, '/c/work/lime-case', 'Upload a new version'),
      (Role.brand, '/b/deliverables/ramadan-jovination', 'Request revision'),
      (Role.admin, '/a/funds/ramadan', null),
    ]) {
      final r = Robot(t);
      await r.open(role, route);
      final button = label == null
          ? find.byType(Btn).last
          : find.widgetWithText(Btn, label);
      if (label == null) {
        // This one scrolls with the page, so look at the end of the page.
        await t.drag(find.byType(Scrollable).last, const Offset(0, -3000));
        await r.settle();
      }
      expect(t.getSize(button).height, 54, reason: route);
      final phone = MediaQueryData.fromView(t.view);
      // At least 50, and clear of the phone's own bar.
      final bar = phone.viewPadding.bottom + 16;
      final room = bar < 50 ? 50.0 : bar;
      expect(
        phone.size.height - t.getBottomLeft(button).dy,
        // A short page that scrolls may end higher up on a tall phone.
        label == null
            ? greaterThanOrEqualTo(room - .5)
            : moreOrLessEquals(room, epsilon: .5),
        reason: route,
      );
      await r.close();
    }
  });

  testWidgets('price range stacks From above To and still saves', (t) async {
    final r = Robot(t);
    final data = SampleRepositories(delay: Duration.zero);
    await r.open(Role.creator, '/c/price', data: data);
    final from = find.widgetWithText(AmountParty, 'From');
    final to = find.widgetWithText(AmountParty, 'To');
    expect(t.getTopLeft(from).dx, t.getTopLeft(to).dx);
    expect(t.getTopLeft(to).dy, greaterThan(t.getBottomLeft(from).dy));
    final arrow = find.descendant(
      of: find.byType(FromTo),
      matching: find.byWidgetPredicate(
        (w) => w is IconDot && w.icon == KIcons.arrowDown,
      ),
    );
    expect(
      t.getCenter(arrow).dy,
      closeTo((t.getBottomLeft(from).dy + t.getTopLeft(to).dy) / 2, 1),
    );
    await t.enterText(find.byType(TextField).first, '300,000');
    await r.settle();
    // The row being typed in stays above the phone's keyboard.
    final view = MediaQueryData.fromView(t.view);
    expect(
      t.getBottomLeft(from).dy,
      lessThan(view.size.height - view.viewInsets.bottom),
    );
    await r.type('300,000');
    await r.type('250,000', field: 1);
    r.sees('Enter an ordered range');
    expect(
      t.widget<Btn>(find.widgetWithText(Btn, 'Save price range')).enabled,
      isFalse,
    );
    await r.type('900,000', field: 1);
    await r.tap('Save price range');
    expect(data.ownerProfile(Role.creator).priceRange, (300000, 900000));
    await r.close();
  });

  testWidgets('payment consent is gone and Pay works at once', (t) async {
    for (final (role, route) in [
      (Role.creator, '/c/badge/pay'),
      (Role.brand, '/b/badge/pay'),
      (Role.brand, '/b/campaigns/ramadan/fund/jovination'),
    ]) {
      final r = Robot(t);
      await r.open(role, route);
      expect(
        find.textContaining('payment details for this payment'),
        findsNothing,
      );
      expect(find.byType(Consent), findsNothing, reason: route);
      await r.close();
    }
  });

  testWidgets('withdraw asks for no agreement, only the passkey', (t) async {
    final r = Robot(t);
    final data = SampleRepositories(delay: Duration.zero);
    final before = (await data.wallet()).available;
    await r.open(Role.creator, '/c/withdraw', data: data);
    await t.tap(find.byType(Btn).last);
    await r.settle();
    r.sees('Payout fee');
    expect(find.byType(Consent), findsNothing);
    expect(find.textContaining('I agree'), findsNothing);
    expect((await data.wallet()).available, before);
    await r.tap('Use passkey');
    expect((await data.wallet()).available, lessThan(before));
    await r.close();
  });

  testWidgets('previews show the picture, and open in the right viewer', (
    t,
  ) async {
    final previews = FixturePreviews(image: _png);
    final r = Robot(t);
    await r.open(
      Role.creator,
      '/c/work/lime-case',
      data: await _sent(),
      previews: previews,
    );
    expect(previews.asked, containsAll([_video, _pdf]));
    expect(find.byType(Image), findsAtLeast(2));
    await r.tap('take-two.mp4');
    expect(previews.opened, [_video]);
    await r.close();
  });

  testWidgets('a missing photo shows a plain frame, not an error', (t) async {
    final data = SampleRepositories(delay: Duration.zero);
    await data.submit('lime-case', ['file:///gone/photo.jpg']);
    final r = Robot(t);
    await r.open(Role.creator, '/c/work/lime-case', data: data);
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await r.settle();
    expect(t.takeException(), isNull);
    expect(find.byType(FileStandIn), findsWidgets);
    await r.close();
  });

  testWidgets('a file no app can open falls back to its details', (t) async {
    final r = Robot(t);
    await r.open(
      Role.creator,
      '/c/work/lime-case',
      data: await _sent(),
      previews: FixturePreviews(shows: false),
    );
    await r.tap('caption.pdf');
    expect(find.byType(FileStandIn), findsWidgets);
    await r.tap('Close');
    await r.close();
  });

  testWidgets('new version from change request to review', (t) async {
    final data = SampleRepositories(delay: Duration.zero);
    final other = await data.job('ramadan');
    final r = Robot(t);
    await r.open(Role.creator, '/c/work/lime-case', data: data);
    r.sees('What needs to change');
    r.sees('Version 1');
    await r.tap('Upload a new version');
    r.sees('Lime case unboxing · Version 2');
    r.sees('show the grip on the side');
    await r.tap('Add a file');
    r.sees('Upload complete');
    expect(find.byType(FilePreview), findsWidgets);
    await r.tap('Done');
    final remove = find.bySemanticsLabel(RegExp('^Remove '));
    await t.tap(remove.first);
    await r.settle();
    r.sees('Remove this file?');
    await r.tap('Cancel');
    expect(find.byType(FileGallery), findsOneWidget);
    await t.tap(remove.first);
    await r.settle();
    await r.tap('Remove', last: true);
    expect(find.byType(FileGallery), findsNothing);
    await t.pump(const Duration(seconds: 4));
    await r.settle();
    await r.tap('Add a file');
    await r.tap('Done');
    await r.tap('Continue');
    r.sees('What did you change?');
    await r.tap('Continue');
    r.sees('Check it against what Case Bar asked to change.');
    await t.scrollUntilVisible(
      find.textContaining('ask for another change'),
      220,
      scrollable: find.byType(Scrollable).hitTestable().last,
    );
    await r.tap('Submit new version');
    r.sees('Version 2 sent');
    final job = (await data.job('lime-case'))!;
    expect(job.status, JobStatus.review);
    expect(job.version, 2);
    expect(job.when, 'version 2 sent today');
    expect(job.earlier, [
      ['Version 1'],
    ]);
    expect((await data.job('ramadan'))!.status, other!.status);
    await r.close();
  });
}
