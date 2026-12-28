import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'upload.dart';
import 'attachment_store.dart';

class LocalUploadService implements UploadService {
  const LocalUploadService({this.directory});
  // Tests supply an isolated directory. Mobile uses private, non-backed-up storage.
  final Directory? directory;
  static const _channel = MethodChannel('krietas/files');

  @override
  Future<PickedUpload?> pick(FileUse use) async {
    final selected = await _channel.invokeMapMethod<String, dynamic>(
      'pick',
      use.name,
    );
    if (selected == null) return null;
    final id = selected['id'] as String;
    Stream<Uint8List> read() async* {
      await _channel.invokeMethod<void>('begin', id);
      try {
        while (true) {
          final bytes = await _channel.invokeMethod<Uint8List>('read', id);
          if (bytes == null || bytes.isEmpty) break;
          yield bytes;
        }
      } finally {
        await _channel.invokeMethod<void>('close', id);
      }
    }

    return PickedUpload(
      selected['name'] as String,
      selected['size'] as int?,
      read,
      release: () => _channel.invokeMethod<void>('release', id),
    );
  }

  @override
  Future<String> save(
    PickedUpload source,
    UploadControl control,
    UploadProgress progress, {
    int? maxBytes,
  }) async {
    control.check();
    if (maxBytes != null && (source.size ?? 0) > maxBytes) {
      throw const FormatException('This file exceeds the allowed size.');
    }
    final root =
        directory ??
        Directory((await _channel.invokeMethod<String>('directory'))!);
    await root.create(recursive: true);
    final folder = await root.createTemp('attachment-v2-');
    var committed = false;
    try {
      // Random private directory isolates equal filenames and concurrent transfers.
      final name = source.name
          .replaceAll(RegExp(r'[/\\\x00-\x1f]'), '_')
          .trim();
      if (name.isEmpty || name == '.' || name == '..') {
        throw const FormatException('Invalid filename.');
      }
      final partial = File('${folder.path}/.part');
      final output = await partial.open(mode: FileMode.writeOnly);
      var written = 0;
      try {
        await for (final bytes in source.stream()) {
          control.check();
          final next = written + bytes.length;
          if (maxBytes != null && next > maxBytes) {
            throw const FormatException('This file exceeds the allowed size.');
          }
          if (source.size != null && next > source.size!) {
            throw const FormatException(
              'File size changed. Choose the file again.',
            );
          }
          await output.writeFrom(bytes);
          written = next;
          progress(written);
        }
        control.check();
        if (source.size != null && written != source.size) {
          throw const FormatException('The file was incomplete.');
        }
        await output.flush();
      } finally {
        await output.close();
      }
      control.beginCommit();
      final file = await partial.rename(
        '${folder.path}/${name == '.part' ? 'file.part' : name}',
      );
      committed = true;
      return file.uri.toString();
    } finally {
      if (!committed && await folder.exists()) {
        await folder.delete(recursive: true);
      }
    }
  }
}

Future<Uint8List> readAttachment(String ref) =>
    File.fromUri(Uri.parse(ref)).readAsBytes();

/// "4.2 MB", or null when the file is gone.
String? attachmentSize(String ref) {
  try {
    final kb = File.fromUri(Uri.parse(ref)).lengthSync() / 1024;
    return kb < 1000
        ? '${kb.ceil()} KB'
        : '${(kb / 1024).toStringAsFixed(1)} MB';
  } on FileSystemException {
    return null;
  }
}

ImageProvider localImage(String ref) => FileImage(File.fromUri(Uri.parse(ref)));

/// A single atomic index covers all roles, so removing one owner cannot
/// invalidate another owner's file. Live drafts are protected by collecting
/// only at startup, before a picker or draft can be active.
class DeviceAttachmentStore implements AttachmentStore {
  DeviceAttachmentStore(this.root);
  final Directory root;
  File get index => File.fromUri(root.uri.resolve('owners-v1.json'));
  final Set<String> _retained = {};
  String? _last;

  static bool _component(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      !name.contains(RegExp(r'[/\\\x00]'));

  @override
  Map<String, dynamic> read() {
    _retained.clear();
    if (!index.existsSync()) return {};
    final source = index.readAsStringSync();
    final decoded = jsonDecode(
      source,
      reviver: (_, value) {
        if (value is Map && value.containsKey('localAttachment')) {
          final parts = List<String>.from(value['localAttachment'] as List);
          if (parts.length != 2 ||
              !parts.first.startsWith('attachment-') ||
              !parts.every(_component)) {
            throw const FormatException('Invalid attachment path');
          }
          _retained.add(parts.first);
          return File('${root.path}/${parts.first}/${parts.last}').uri
              .toString();
        }
        return value;
      },
    ) as Map<String, dynamic>;
    if (decoded['version'] != 1) {
      throw const FormatException('Unknown attachment index version');
    }
    _last = source;
    return decoded['owners'] as Map<String, dynamic>;
  }

  Object? _relative(Object? value) {
    if (value is Map) return value.map((k, v) => MapEntry(k, _relative(v)));
    if (value is List) return value.map(_relative).toList();
    if (value is String && value.startsWith(root.uri.toString())) {
      final parts = Uri.parse(value).pathSegments
          .skip(root.uri.pathSegments.where((s) => s.isNotEmpty).length)
          .toList();
      if (parts.length == 2 &&
          parts.first.startsWith('attachment-') &&
          parts.every(_component)) {
        return {'localAttachment': parts};
      }
    }
    return value;
  }

  @override
  void write(Map<String, dynamic> records) {
    final next = jsonEncode({'version': 1, 'owners': _relative(records)});
    if (_last == next) return;
    final pending = File('${index.path}.tmp');
    pending.writeAsStringSync(next, flush: true);
    pending.renameSync(index.path);
    _last = next;
  }

  @override
  void cleanAtStartup() {
    for (final entity in root.listSync(followLinks: false)) {
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entity is! Directory ||
          !name.startsWith('attachment-v2-') ||
          _retained.contains(name)) {
        continue;
      }
      try {
        entity.deleteSync(recursive: true);
      } on FileSystemException {
        // Retry on the next cold launch (e.g. file protection while locked).
      }
    }
  }
}

Future<AttachmentStore?> openAttachmentStore() async {
  if (!Platform.isIOS && !Platform.isAndroid) return null;
  final path = await LocalUploadService._channel.invokeMethod<String>(
    'directory',
  );
  final root = await Directory(path!).create(recursive: true);
  return DeviceAttachmentStore(root);
}
