import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Work on data that runs beside the screen, so scrolling and animations never
/// wait for it. Small pieces stay where they are: moving them takes longer
/// than doing them.
const _much = 24 * 1024;

typedef Decoded = ({Object? value, String text});

Future<Decoded> decodeAnswer(Uint8List bytes) => bytes.length < _much
    ? Future.sync(() => _bytes(bytes))
    : compute(_bytes, bytes);

Decoded _bytes(Uint8List bytes) {
  final text = utf8.decode(bytes);
  return (value: jsonDecode(text), text: text);
}

Future<Object?> decodeText(String text) => text.length < _much
    ? Future.sync(() => jsonDecode(text))
    : compute(jsonDecode, text);

/// Each answer with the time it came, in milliseconds.
typedef Kept = Map<String, (int, String)>;

Future<Kept> readKept(File file) async =>
    await file.length() < _much ? _read(file.path) : compute(_read, file.path);

Kept _read(String path) => {
  for (final MapEntry(:key, :value)
      in (jsonDecode(File(path).readAsStringSync()) as Map).entries)
    '$key': ((value as List)[0] as int, value[1] as String),
};

/// Written beside it first, so half a file never takes the place of a whole.
Future<void> writeKept(File file, Kept all) {
  final size = all.values.fold(0, (n, x) => n + x.$2.length);
  final job = (file.path, all);
  return size < _much ? Future.sync(() => _write(job)) : compute(_write, job);
}

void _write((String, Kept) job) {
  final (path, all) = job;
  File('$path.part')
    ..writeAsStringSync(
      jsonEncode({
        for (final MapEntry(:key, :value) in all.entries)
          key: [value.$1, value.$2],
      }),
    )
    ..renameSync(path);
}
