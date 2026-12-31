import 'dart:io' show Directory;

import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/uploads/local_upload_io.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/widgets/controls.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  creatorPriceChecks();
}

void creatorPriceChecks() {
  testWidgets(
    'Creator range rejects invalid input, saves and reopens from disk',
    (t) async {
      final root = Directory.systemTemp.createTempSync('krietas-price-fixture');
      addTearDown(() => root.deleteSync(recursive: true));
      SampleRepositories reopen() => SampleRepositories(
        delay: Duration.zero,
        attachmentStore: DeviceAttachmentStore(root),
      );
      final data = reopen(), r = Robot(t);
      await r.open(Role.creator, '/c/settings', data: data);
      await r.tap('Price range');
      await r.type('750000', field: 0);
      expect(
        t.widget<Btn>(find.widgetWithText(Btn, 'Save price range')).enabled,
        isFalse,
      );
      await r.type('925000', field: 1);
      r.sees('Use increments');
      await r.type('950000', field: 1);
      r.sees('750K – 950K');
      await r.tap('Save price range');
      r.sees('TZS 750K – 950K');
      await r.close();
      final restored = reopen();
      expect(restored.ownerProfile(Role.creator).priceRange, (750000, 950000));
      expect(restored.ownerProfile(Role.brand).priceRange, isNull);
      await r.open(Role.creator, '/c/price', data: restored);
      r.sees('750K – 950K');
      await r.close();
    },
  );
}
