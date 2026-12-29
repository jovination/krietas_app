import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'attachment_store.dart';
import 'upload.dart';

class LocalUploadService implements UploadService {
  const LocalUploadService();
  @override
  Future<PickedUpload?> pick(FileUse use) async =>
      throw UnsupportedError('File selection is unavailable on this platform.');
  @override
  Future<String> save(
    PickedUpload source,
    UploadControl control,
    UploadProgress progress, {
    int? maxBytes,
  }) async => throw UnsupportedError('Device storage is unavailable.');
}

Future<Uint8List> readAttachment(String ref) async =>
    throw UnsupportedError('Local file unavailable');

String? attachmentSize(String ref) => null;

ImageProvider localImage(String ref) =>
    throw UnsupportedError('Local image unavailable');

Future<AttachmentStore?> openAttachmentStore() async => null;
