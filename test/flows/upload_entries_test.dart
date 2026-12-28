import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/uploads/upload.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/theme/photos.dart';
import 'package:krietas/ui/core/widgets/controls.dart';
import 'package:krietas/ui/features/setup/views/pickers.dart';

import 'helpers.dart';

class _DismissPicker extends FixtureUploads {
  @override
  Future<PickedUpload?> pick(FileUse use) async {
    requests.add(use);
    return null;
  }
}

void main() {
  setUpAll(loadFonts);
  entryChecks();
}

void entryChecks() {
  testWidgets(
    'Camera cancellation preserves the document field and Files fallback',
    (t) async {
      final r = Robot(t), picker = _DismissPicker();
      await r.open(null, '/setup/identity', uploads: picker);
      await r.tap('Take a photo');
      expect(picker.requests, [FileUse.camera]);
      r.sees('Choose a file');
      r.misses('Upload complete');
      await r.close();
    },
  );
  testWidgets(
    'Cancel from photo and media pickers retains each onboarding, owner, portfolio and campaign route',
    (t) async {
      final r = Robot(t);
      for (final (role, path, label, use) in <(Role?, String, String, FileUse)>[
        (null, '/setup/profile', 'Change photo', FileUse.image),
        (null, '/setup/portfolio', 'Add', FileUse.media),
        (null, '/setup/brand', 'Change logo', FileUse.image),
        (Role.creator, '/c/profile/edit', 'Change photo', FileUse.image),
        (Role.creator, '/c/portfolio/add', 'Add', FileUse.media),
        (Role.brand, '/b/profile/edit', 'Change logo', FileUse.image),
        (Role.brand, '/b/post', 'Change cover', FileUse.image),
        (
          Role.brand,
          '/b/campaigns/ramadan/edit',
          'Change cover',
          FileUse.image,
        ),
      ]) {
        final s = _DismissPicker();
        await r.open(role, path, uploads: s);
        await r.tap(label);
        await r.tap('Choose from device');
        expect(s.requests, [use], reason: path);
        r.sees(label);
        r.misses('Upload complete');
        await r.close();
      }
    },
  );

  testWidgets(
    'A Creator portfolio group saves the selected files under the owner only',
    (t) async {
      final data = SampleRepositories(delay: Duration.zero), r = Robot(t);
      await r.open(
        Role.creator,
        '/c/portfolio/add',
        data: data,
        uploads: FixtureUploads(['mock-work.mp4']),
      );
      await r.tap('Add');
      await r.tap('Choose from device');
      await r.tap('Done');
      await r.tap('Add');
      await r.tap('Photo 1');
      await r.type('Isolated new work');
      await r.tap('Add to portfolio');
      final me = data.ownerProfile(Role.creator);
      expect(me.portfolio.first.files, [
        'file:///fixture/mock-work.mp4',
        Photos.jovination,
      ]);
      expect(
        (await data.publicProfile(me.id)).person.portfolio.first.title,
        'Isolated new work',
      );
      expect(
        (await data.publicProfile('alice')).person.portfolio
            .where((w) => w.title == 'Isolated new work'),
        isEmpty,
      );
      await r.close();
    },
  );

  testWidgets(
    'Onboarding identity and owner verification use the document picker for the selected field',
    (t) async {
      final r = Robot(t);
      await r.open(
        null,
        '/setup/identity',
        uploads: FixtureUploads(['mock-id.pdf']),
      );
      await r.tap('Choose a file');
      await r.tap('Done');
      r.sees('mock-id.pdf');
      await r.close();
      final data = SampleRepositories(delay: Duration.zero);
      await r.open(
        Role.creator,
        '/c/verification/edit',
        data: data,
        uploads: FixtureUploads(['replacement.pdf']),
      );
      await r.tap('Continue');
      await r.tap('Remove file');
      await r.tap('Choose a file');
      await r.tap('Done');
      await r.tap('Continue');
      await r.tap(
        'I agree to Krietas using my ID details to verify my account.',
      );
      await r.tap('Submit');
      expect(
        (await data.account()).document,
        'file:///fixture/replacement.pdf',
      );
      expect(
        data
            .verificationFor(data.ownerProfile(Role.creator).id)!
            .files
            .single
            .$2,
        'file:///fixture/replacement.pdf',
      );
      await r.close();
    },
  );

  testWidgets(
    'Three distinct Brand documents reach the selected Admin review',
    (t) async {
      final data = SampleRepositories(delay: Duration.zero), r = Robot(t);
      final uploads = FixtureUploads([
        'mock-tin.pdf',
        'mock-owner.pdf',
        'mock-registration.pdf',
      ]);
      await r.open(
        Role.brand,
        '/b/verification/edit',
        uploads: uploads,
        data: data,
      );
      await r.tap('Continue');
      await r.tap('Continue');
      Future<void> replace(String label) async {
        final field = find.byWidgetPredicate(
          (w) => w is DocumentField && w.label == label,
        );
        // Existing documents must be removed individually, preserving the other field.
        if (t.widget<DocumentField>(field).file != null) {
          final button = find.descendant(
            of: field,
            matching: find.byWidgetPredicate((w) => w is RoundBtn),
          );
          await t.ensureVisible(button);
          await r.settle();
          await t.tap(button);
          await r.settle();
        }
        await r.tap('Choose a file');
        await r.tap('Done');
      }

      await replace('TIN certificate');
      await replace('NIDA document');
      await r.tap('Continue');
      await replace('BRELA certificate (optional)');
      await r.tap(
        'I agree to Krietas using my ID details to verify my account.',
      );
      await r.tap('Submit');
      final check = data.verificationFor(data.ownerProfile(Role.brand).id)!;
      expect(check.brand, isTrue);
      expect(check.files.map((entry) => attachmentName(entry.$2)), [
        'mock-tin.pdf',
        'mock-owner.pdf',
        'mock-registration.pdf',
      ]);
      expect(uploads.requests, List.filled(3, FileUse.document));
      await r.close();
    },
  );

  test('Only an eligible Creator job can attach files to its matching Brand review', () async {
    final data = SampleRepositories(delay: Duration.zero);
    await data.submit('ramadan', [
      'file:///fixture/v2.pdf',
    ], note: 'Local test');
    expect((await data.delivery('ramadan-jovination'))!.files, [
      'file:///fixture/v2.pdf',
    ]);
    expect((await data.delivery('lunchbox-alice'))!.files, isEmpty);
    await expectLater(data.submit('missing', ['anything']), throwsStateError);
    await expectLater(data.submit('ramadan', []), throwsStateError);
  });
}
