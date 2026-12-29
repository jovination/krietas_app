import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/uploads/local_upload_io.dart';
import 'package:krietas/data/uploads/upload.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/widgets/controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  uploadChecks();
  uploadDetailChecks();
}

class _ControlledUpload extends FixtureUploads {
  _ControlledUpload(
    this.total, {
    this.name = 'breakfast-final.mp4',
    this.initial = 28800000,
  });
  final String name;
  final int initial;
  final int? total;
  late Completer<void> resume;
  Completer<void>? commit;
  bool fail = false;
  int attempts = 0, releases = 0;
  @override
  Future<PickedUpload> pick(FileUse use) async => PickedUpload(
    name,
    total,
    () => const Stream.empty(),
    release: () async {
      releases++;
    },
  );

  @override
  Future<String> save(
    PickedUpload source,
    UploadControl control,
    UploadProgress progress, {
    int? maxBytes,
  }) async {
    attempts++;
    resume = Completer<void>();
    progress(initial);
    await resume.future;
    control.check();
    if (fail) throw const FormatException('Fixture read interrupted.');
    progress(total ?? 29000000);
    control.beginCommit();
    if (commit != null) await commit!.future;
    return Uri.file('/fixture/${source.name}').toString();
  }
}

void uploadChecks() {
  test('Private copy commits exact data, isolates duplicate filenames, and cleans partial failures', () async {
    final directory = await Directory.systemTemp.createTemp('krietas-test-');
    addTearDown(() => directory.delete(recursive: true));
    final s = LocalUploadService(directory: directory);
    final fixture = Uint8List.fromList([21, 22, 23]);
    PickedUpload input(int? size) => PickedUpload(
      'work.pdf',
      size,
      () => Stream.fromIterable([fixture, fixture]),
    );
    final counts = <int>[];
    final one = await s.save(input(6), UploadControl(), counts.add);
    final two = await s.save(input(null), UploadControl(), (_) {});
    expect(counts, [3, 6]);
    expect(one, isNot(two));
    expect(await File.fromUri(Uri.parse(one)).readAsBytes(), [
      ...fixture,
      ...fixture,
    ]);
    for (final size in [4, 7]) {
      await expectLater(
        s.save(input(size), UploadControl(), (_) {}),
        throwsFormatException,
      );
    }
    await expectLater(
      s.save(input(null), UploadControl(), (_) {}, maxBytes: 5),
      throwsFormatException,
    );
    final stop = UploadControl();
    await expectLater(
      s.save(input(6), stop, (_) => stop.cancel()),
      throwsA(isA<UploadCancelled>()),
    );
    expect(await directory.list().length, 2);
  });
  testWidgets(
    'Determinate upload presents the filename and measured bytes, retries and commits only on success',
    (t) async {
      final s = _ControlledUpload(48000000);
      final r = Robot(t);
      await r.open(Role.creator, '/c/work/lime-case/submit', uploads: s);
      await r.tap('Add a file');
      r.sees('Uploading your file');
      r.sees('This may take a moment');
      expect(find.text('breakfast-final.mp4').hitTestable(), findsOneWidget);
      expect(find.text('60% · 28.8 of 48 MB').hitTestable(), findsOneWidget);
      final slot = find.byKey(const ValueKey('file-status-slot'));
      final arcFinder = find.descendant(
        of: slot,
        matching: find.byType(CircularProgressIndicator),
      );
      final arc = t.widget<CircularProgressIndicator>(arcFinder);
      expect(arc.value, .6);
      expect(arc.strokeCap, StrokeCap.round);
      expect(arc.strokeWidth, 5);
      expect(arc.strokeAlign, CircularProgressIndicator.strokeAlignInside);
      expect(t.getSize(arcFinder), const Size.square(42));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      final center = t.getCenter(slot);
      expect(
        t
            .getSemantics(find.bySemanticsLabel('File progress'))
            .getSemanticsData()
            .value,
        contains('60%'),
      );
      if (Robot.onDevice) {
        debugPrint('AUDIT_FRAME_upload');
        await Future<void>.delayed(const Duration(seconds: 3));
      }
      s.fail = true;
      s.resume.complete();
      await r.settle();
      r.sees('Fixture read interrupted.');
      expect(find.text('breakfast-final.mp4').hitTestable(), findsOneWidget);
      expect(find.text('60% · 28.8 of 48 MB').hitTestable(), findsOneWidget);
      expect(
        find.descendant(of: slot, matching: find.byType(CheckDot)),
        findsNothing,
      );
      r.misses('Done');
      await r.tap('Retry');
      s.fail = false;
      s.commit = Completer<void>();
      s.resume.complete();
      await r.settle();
      r.sees('Finishing the local copy');
      expect(t.widget<CircularProgressIndicator>(arcFinder).value, 1);
      expect(
        find.descendant(of: slot, matching: find.byType(CheckDot)),
        findsNothing,
      );
      expect(
        t.widget<Btn>(find.widgetWithText(Btn, 'Cancel upload')).enabled,
        isFalse,
      );
      s.commit!.complete();
      await r.settle();
      r.sees('Upload complete');
      r.sees('Your file is ready.');
      expect(find.text('breakfast-final.mp4').hitTestable(), findsOneWidget);
      expect(find.text('100% · 48 of 48 MB').hitTestable(), findsOneWidget);
      final tick = find.descendant(of: slot, matching: find.byType(CheckDot));
      expect(t.widget<CheckDot>(tick).size, 24);
      expect(t.getCenter(tick).dx, center.dx);
      expect(t.getCenter(tick), t.getCenter(slot));
      expect(arcFinder, findsNothing);
      if (Robot.onDevice) {
        debugPrint('AUDIT_FRAME_upload_done');
        await Future<void>.delayed(const Duration(seconds: 3));
      }
      await r.tap('Done');
      expect(s.attempts, 2);
      expect(s.releases, 1);
      r.seesFile('breakfast-final.mp4');
      r.sees('Case Bar');
      await r.close();
    },
  );
  testWidgets(
    'Unknown-length cancel under reduced motion leaves the original draft intact',
    (t) async {
      final s = _ControlledUpload(null);
      final r = Robot(t);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await r.open(
        Role.creator,
        '/c/work/lime-case/submit',
        uploads: s,
        theme: 'dark',
      );
      await r.tap('Add a file');
      r.sees('bytes copied');
      expect(r.words(), isNot(contains('%')));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('file-status-slot')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(find.bySemanticsLabel('File progress'), findsOneWidget);
      await r.tap('Cancel upload');
      r.sees('Cancelling upload');
      s.resume.complete();
      await r.settle();
      r.sees('Add a file');
      r.sees('Case Bar');
      r.misses('breakfast-final.mp4');
      expect(s.releases, 1);
      await r.close();
    },
  );
  testWidgets(
    'Unknown total uses a circular indeterminate indicator without a percentage',
    (t) async {
      final s = _ControlledUpload(null), r = Robot(t);
      await r.open(Role.creator, '/c/work/lime-case/submit', uploads: s);
      await r.tap('Add a file');
      final arc = find.descendant(
        of: find.byKey(const ValueKey('file-status-slot')),
        matching: find.byType(CircularProgressIndicator),
      );
      expect(t.widget<CircularProgressIndicator>(arc).value, isNull);
      expect(r.words(), isNot(contains('%')));
      await r.tap('Cancel upload');
      s.resume.complete();
      await r.settle();
      await r.close();
    },
  );
  for (final (role, prefix) in [
    (Role.creator, 'c'),
    (Role.brand, 'b'),
    (Role.admin, 'a'),
  ]) {
    testWidgets(
      '${role.name} attachment is committed to the selected mock conversation',
      (t) async {
        final r = Robot(t), data = SampleRepositories(delay: Duration.zero);
        final original = data.chats(role).first;
        final uploads = FixtureUploads(['thread-note.pdf']);
        await r.open(
          role,
          '/$prefix/chats/${original.id}',
          uploads: uploads,
          data: data,
        );
        await r.tap('Add to message');
        await r.tap('File');
        await r.tap('Send');
        expect(uploads.requests, [FileUse.any]);
        expect(
          data.chat(role, original.id)!.messages.last.file,
          'file:///fixture/thread-note.pdf',
        );
        r.sees('thread-note.pdf');
        await r.close();
      },
    );
  }
}

/// Check visible file details on the same shared sheet from each dashboard.
void uploadDetailChecks() {
  for (final (role, prefix, name) in [
    (Role.creator, 'c', 'Creator revision notes.pdf'),
    (Role.brand, 'b', 'Brand campaign brief.pdf'),
    (Role.admin, 'a', 'Admin review attachment.pdf'),
  ]) {
    testWidgets(
      '${role.name} keeps the selected filename and both sizes through retry and completion',
      (t) async {
        final r = Robot(t), data = SampleRepositories(delay: Duration.zero);
        final thread = data.chats(role).first;
        final upload = _ControlledUpload(
          48000000,
          name: name,
          initial: 2000000,
        );
        await r.open(
          role,
          '/$prefix/chats/${thread.id}',
          data: data,
          uploads: upload,
        );
        await r.tap('Add to message');
        await r.tap('File');
        void details(String counts) {
          expect(find.text(shortFile(name)).hitTestable(), findsOneWidget);
          expect(find.text(counts).hitTestable(), findsOneWidget);
        }

        details('4% · 2 of 48 MB');
        upload.fail = true;
        upload.resume.complete();
        await r.settle();
        r.sees('Upload interrupted');
        details('4% · 2 of 48 MB');
        await r.tap('Retry');
        details('4% · 2 of 48 MB');
        upload.fail = false;
        upload.resume.complete();
        await r.settle();
        r.sees('Upload complete');
        details('100% · 48 of 48 MB');
        await r.tap('Send');
        expect(
          attachmentName(data.chat(role, thread.id)!.messages.last.file!),
          name,
        );
        await r.close();
      },
    );
  }
  testWidgets(
    'An unknown-size file keeps its name and transferred bytes at completion without inventing a total',
    (t) async {
      final r = Robot(t);
      const name = 'selected-story.mov';
      final upload = _ControlledUpload(null, name: name, initial: 2000000);
      await r.open(Role.creator, '/c/work/lime-case/submit', uploads: upload);
      await r.tap('Add a file');
      void unknown(String copied) {
        expect(find.text(shortFile(name)).hitTestable(), findsOneWidget);
        expect(find.text(copied).hitTestable(), findsOneWidget);
        expect(find.textContaining('%'), findsNothing);
        expect(
          find.textContaining(RegExp(r'of [0-9,]+ (bytes|KB|MB)')),
          findsNothing,
        );
      }

      unknown('2,000,000 bytes copied');
      upload.resume.complete();
      await r.settle();
      r.sees('Upload complete');
      unknown('29,000,000 bytes copied');
      await r.tap('Done');
      r.sees('Case Bar');
      await r.close();
    },
  );
}
