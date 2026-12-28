import 'package:flutter/services.dart';

/// Shows files kept in the app's private folder with the phone's own tools, so
/// a video or PDF needs no extra package.
abstract interface class FilePreviewService {
  /// A picture of the first video frame or PDF page. Null when there is none.
  Future<Uint8List?> picture(String ref);

  /// Opens the phone's viewer. False when no app can show the file.
  Future<bool> open(String ref);
}

class DevicePreviewService implements FilePreviewService {
  const DevicePreviewService();

  static const _channel = MethodChannel('krietas/files');

  static String _path(String ref) => Uri.parse(ref).toFilePath();

  @override
  Future<Uint8List?> picture(String ref) async {
    try {
      return await _channel.invokeMethod<Uint8List>('picture', _path(ref));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> open(String ref) async {
    try {
      return await _channel.invokeMethod<bool>('view', _path(ref)) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
