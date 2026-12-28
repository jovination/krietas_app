import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:krietas/data/uploads/local_upload_io.dart';
import 'package:krietas/data/uploads/upload.dart';

import '../test/flows/helpers.dart';
import '../test/flows/upload_entries_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  entryChecks();
  test('Native private attachment directory accepts and returns the isolated fixture', () async {
    final ref = await const LocalUploadService().save(
      PickedUpload(
        'device-fixture.pdf',
        4,
        () => Stream.value(Uint8List.fromList([1, 2, 3, 4])),
      ),
      UploadControl(),
      (_) {},
    );
    final file = File.fromUri(Uri.parse(ref));
    try {
      expect(await file.readAsBytes(), [1, 2, 3, 4]);
    } finally {
      await file.parent.delete(recursive: true);
    }
  });
}
