import 'package:flutter/services.dart';

/// Hands a finished file to the phone. The person chooses where it goes.
abstract interface class ExportService {
  /// True once the file is written, false when the person closes the picker.
  Future<bool> save(String name, String type, Uint8List bytes);

  /// Opens the phone's share sheet. True when it was shown.
  Future<bool> share(String name, String type, Uint8List bytes);
}

class DeviceExportService implements ExportService {
  const DeviceExportService();

  static const _channel = MethodChannel('krietas/files');

  Future<bool> _send(
    String method,
    String name,
    String type,
    Uint8List bytes,
  ) => _channel
      .invokeMethod<bool>(method, {
        'name': name.replaceAll(RegExp(r'[/\\:\x00-\x1f]'), '-'),
        'type': type,
        'bytes': bytes,
      })
      .then((done) => done ?? false);

  @override
  Future<bool> save(String name, String type, Uint8List bytes) =>
      _send('export', name, type, bytes);

  @override
  Future<bool> share(String name, String type, Uint8List bytes) =>
      _send('share', name, type, bytes);
}
