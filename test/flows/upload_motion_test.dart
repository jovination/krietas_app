import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/uploads/upload.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/widgets/controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// The test can deliver a late callback or completion even after Cancel.
class _Transfer extends FixtureUploads {
  _Transfer() : super(['lime-revision.pdf']);
  late UploadProgress report;
  late UploadControl control;
  late Completer<String> result;
  @override
  Future<String> save(
    PickedUpload file,
    UploadControl request,
    UploadProgress progress, {
    int? maxBytes,
  }) {
    control = request;
    report = progress;
    result = Completer<String>();
    return result.future;
  }

  @override
  Future<PickedUpload> pick(FileUse use) async =>
      PickedUpload('lime-revision.pdf', 100, () => const Stream.empty());
}

void main() {
  setUpAll(loadFonts);
  uploadMotionChecks();
}

void uploadMotionChecks() {
  final slot = find.byKey(const ValueKey('file-status-slot'));
  final arc = find.descendant(
    of: slot,
    matching: find.byType(CircularProgressIndicator),
  );
  final tick = find.descendant(of: slot, matching: find.byType(CheckDot));
  double level(WidgetTester t) =>
      t.widget<CircularProgressIndicator>(arc).value!;
  Future<void> open(Robot r, _Transfer transfer) async {
    await r.open(Role.creator, '/c/work/lime-case/submit', uploads: transfer);
    await r.tap('Add a file');
  }

  testWidgets(
    'Arc follows measured bytes, holds when stalled, and crossfades only on commit',
    (t) async {
      final r = Robot(t), transfer = _Transfer();
      await open(r, transfer);
      transfer.report(5);
      await r.settle();
      expect(level(t), .05);
      transfer.report(90);
      await t.pump();
      await t.pump(const Duration(milliseconds: 55));
      expect(level(t), allOf(greaterThan(.05), lessThan(.90)));
      r.sees('90% · 90 of 100 bytes');
      r.sees('lime-revision.pdf');
      await r.settle();
      expect(level(t), .90);
      expect(tick, findsNothing);
      transfer.report(100);
      transfer.control.beginCommit();
      await r.settle();
      expect(level(t), 1);
      expect(tick, findsNothing);
      expect(
        t.widget<Btn>(find.widgetWithText(Btn, 'Cancel upload')).enabled,
        isFalse,
      );
      transfer.result.complete('file:///fixture/lime-revision.pdf');
      await t.pump();
      await t.pump(); // Start the switcher's first frame after the Future resolves.
      await t.pump(const Duration(milliseconds: 80));
      expect(arc, findsOneWidget);
      expect(tick, findsOneWidget);
      final fades = t.widgetList<FadeTransition>(
        find.descendant(of: slot, matching: find.byType(FadeTransition)),
      );
      expect(fades.length, 2);
      for (final fade in fades) {
        expect(fade.opacity.value, allOf(greaterThan(0), lessThan(1)));
      }
      r.sees('Upload complete');
      r.sees('100% · 100 of 100 bytes');
      await t.pump(const Duration(milliseconds: 310));
      await t.pump();
      expect(arc, findsNothing);
      expect(tick, findsOneWidget);
      await r.tap('Done');
      r.seesFile('lime-revision.pdf');
      r.sees('Case Bar');
      await r.close();
    },
  );

  testWidgets(
    'Cancel interrupts an advancing arc and rejects a late provider success',
    (t) async {
      final r = Robot(t), transfer = _Transfer();
      await open(r, transfer);
      transfer.report(80);
      await t.pump();
      await t.pump(const Duration(milliseconds: 45));
      expect(level(t), allOf(greaterThan(0), lessThan(.8)));
      await t.tap(find.text('Cancel upload'));
      await t.pump();
      r.sees('Cancelling upload');
      transfer.report(100);
      transfer.result.complete('file:///fixture/late.pdf');
      await r.settle();
      r.misses('Upload complete');
      r.misses('late.pdf');
      r.sees('Add a file');
      r.sees('Case Bar');
      expect(tick, findsNothing);
      await r.close();
    },
  );

  testWidgets(
    'Failed transfer discards late progress across retry; Done works during the fade',
    (t) async {
      final r = Robot(t), transfer = _Transfer();
      await open(r, transfer);
      final stale = transfer.report;
      stale(50);
      await t.pump();
      transfer.result.completeError(const FormatException('Interrupted'));
      await r.settle();
      stale(90);
      await t.pump();
      r.sees('50% · 50 of 100 bytes');
      expect(tick, findsNothing);
      await r.tap('Retry');
      stale(99);
      transfer.report(20);
      await r.settle();
      expect(level(t), .2);
      r.sees('20% · 20 of 100 bytes');
      transfer.report(100);
      transfer.control.beginCommit();
      transfer.result.complete('file:///fixture/lime-revision.pdf');
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      expect(arc, findsOneWidget);
      expect(tick, findsOneWidget);
      await r.tap('Done');
      r.sees('Case Bar');
      r.seesFile('lime-revision.pdf');
      await r.close();
    },
  );

  testWidgets(
    'Reduced motion updates both measured arc and committed Tick immediately',
    (t) async {
      final r = Robot(t), transfer = _Transfer();
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await open(r, transfer);
      transfer.report(90);
      await t.pump();
      expect(level(t), .9);
      r.sees('90% · 90 of 100 bytes');
      transfer.report(100);
      transfer.control.beginCommit();
      transfer.result.complete('file:///fixture/lime-revision.pdf');
      await t.pump();
      await t.pump();
      expect(arc, findsNothing);
      expect(tick, findsOneWidget);
      expect(
        find.descendant(of: slot, matching: find.byType(FadeTransition)),
        findsNothing,
      );
      await r.tap('Done');
      await r.close();
    },
  );
}
