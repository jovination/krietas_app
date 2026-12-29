import 'dart:typed_data';

enum FileUse { image, media, document, deliverable, any, camera }

class PickedUpload {
  const PickedUpload(this.name, this.size, this.stream, {this.release});
  final String name;
  final int? size;
  // Reopening supplies a fresh stream from byte zero on retry.
  final Stream<Uint8List> Function() stream;
  final Future<void> Function()? release;
}

class UploadCancelled implements Exception {
  const UploadCancelled();
}

class UploadControl {
  UploadControl({this.onCommit});
  final void Function()? onCommit;
  bool _cancelled = false;
  bool _committing = false;
  bool get canCancel => !_cancelled && !_committing;
  void cancel() {
    if (canCancel) _cancelled = true;
  }

  void check() {
    if (_cancelled) throw const UploadCancelled();
  }

  void beginCommit() {
    check();
    _committing = true;
    onCommit?.call();
  }
}

typedef UploadProgress = void Function(int written);

abstract interface class UploadService {
  Future<PickedUpload?> pick(FileUse use);
  Future<String> save(
    PickedUpload source,
    UploadControl control,
    UploadProgress progress, {
    int? maxBytes,
  });
}

String attachmentName(String ref) {
  final uri = Uri.tryParse(ref);
  if (uri == null || !const {'file', 'http', 'https'}.contains(uri.scheme)) {
    return ref;
  }
  return uri.pathSegments.where((x) => x.isNotEmpty).lastOrNull ?? ref;
}

/// A file on the web that is not a picture, such as a video or a PDF.
bool isWebFile(String ref) =>
    ref.startsWith('http') &&
    RegExp(
      r'\.(mp4|mov|m4v|webm|pdf|zip|docx?|txt)$',
      caseSensitive: false,
    ).hasMatch(Uri.tryParse(ref)?.path ?? '');

bool isLocalAttachment(String ref) => ref.startsWith('file:');
bool isImageAttachment(String ref) =>
    !isLocalAttachment(ref) ||
    RegExp(
      r'\.(jpe?g|png|webp|gif|bmp|heic|heif|avif)$',
      caseSensitive: false,
    ).hasMatch(attachmentName(ref));
