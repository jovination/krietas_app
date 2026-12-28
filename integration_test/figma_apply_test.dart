import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:krietas/data/exports/pdf.dart';
import 'package:krietas/data/previews/file_preview_service.dart';
import 'package:krietas/data/uploads/local_upload_io.dart';
import 'package:krietas/data/uploads/upload.dart';

import '../test/flows/figma_apply_test.dart';
import '../test/flows/helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  figmaFlows();

  Future<File> save(String name, Uint8List bytes) async => File.fromUri(
    Uri.parse(
      await const LocalUploadService().save(
        PickedUpload(name, bytes.length, () => Stream.value(bytes)),
        UploadControl(),
        (_) {},
      ),
    ),
  );

  test('the phone draws the first page of a saved PDF', () async {
    final file = await save(
      'preview.pdf',
      writePdf(title: 'Preview', subtitle: 'Mock', rows: const [('A', 'B')]),
    );
    try {
      final picture = await const DevicePreviewService().picture(
        file.uri.toString(),
      );
      expect(picture, isNotNull);
      final image = await decodeImageFromList(picture!);
      expect(image.width, greaterThan(200));
    } finally {
      await file.parent.delete(recursive: true);
    }
  });

  test('files outside the app are refused, and a broken one is safe', () async {
    final file = await save('broken.pdf', utf8.encode('not a pdf'));
    try {
      const previews = DevicePreviewService();
      expect(await previews.open('file:///etc/hosts'), isFalse);
      expect(await previews.picture('file:///etc/hosts'), isNull);
      // Some phones draw a file icon instead. Neither may crash.
      await previews.picture(file.uri.toString());
    } finally {
      await file.parent.delete(recursive: true);
    }
  });
}
