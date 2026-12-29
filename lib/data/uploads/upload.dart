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

/// The name of a file in a list: without the key it is stored under, and short
/// enough for one line. The ending stays.
String shortFile(String? ref) {
  final all = attachmentName(ref ?? '')
      .split('/')
      .last
      .replaceFirst(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f-]{27}[_-]?', caseSensitive: false),
        '',
      );
  final dot = all.lastIndexOf('.');
  final stem = dot > 0 ? all.substring(0, dot) : all;
  if (stem.length <= 16) return all;
  return '${stem.substring(0, 14).trimRight()}…${dot > 0 ? all.substring(dot) : ''}';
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

/// "Attachment: PXL_2026 (1).jpg" is how the server tells of a file. People
/// read "Photo", "Video" or "File".
String fileWords(String words) {
  final many = RegExp(r'^(\d+) attachments$').firstMatch(words);
  if (many != null) return '${many[1]} files';
  if (!words.startsWith('Attachment: ')) return words;
  final name = words.toLowerCase();
  if (RegExp(r'\.(jpe?g|png|webp|gif|bmp|heic|heif|avif)$').hasMatch(name)) {
    return 'Photo';
  }
  return RegExp(r'\.(mp4|mov|m4v|webm|3gp|mkv)$').hasMatch(name)
      ? 'Video'
      : 'File';
}
