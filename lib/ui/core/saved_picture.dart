import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// The address of a public picture at about the size it is shown. Null for all
/// others, such as documents and pictures with a private address.
String? smallPicture(String src, int width) {
  final uri = Uri.tryParse(src);
  if (uri == null || uri.scheme != 'https') return null;
  final ours =
      uri.host == 'krietas.com' &&
      uri.pathSegments.lastOrNull == 'social-thumbnail';
  final stored = uri.host.endsWith('.t3.tigrisfiles.io') && !uri.hasQuery;
  if (!ours && !stored) return null;
  return '${Uri.https('krietas.com', '/_next/image', {'url': src, 'w': '$width', 'q': '75'})}';
}

/// A video of ours that everyone may see, such as work in a portfolio. Its
/// tile shows a still, which the phone reads from the video itself.
bool isPublicVideo(String src) {
  final uri = Uri.tryParse(src);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host.endsWith('.t3.tigrisfiles.io') &&
      !uri.hasQuery &&
      RegExp(r'\.(mp4|mov|m4v|webm)$', caseSensitive: false).hasMatch(uri.path);
}

/// A public picture from the internet that stays on the phone, so it is there
/// at once the next time.
class SavedPicture extends ImageProvider<SavedPicture> {
  SavedPicture(this.src, this.width) : _same = sameAddress(src);

  /// Platforms sign their addresses anew all the time. Without the signature
  /// it is the same picture, which doesn't have to be loaded again.
  static String sameAddress(String src) {
    final uri = Uri.tryParse(src);
    if (uri?.pathSegments.lastOrNull != 'social-thumbnail') return src;
    final inner = Uri.tryParse(uri!.queryParameters['url'] ?? '');
    if (inner == null || !inner.hasQuery) return src;
    final kept = {
      for (final MapEntry(:key, :value) in inner.queryParameters.entries)
        if (!_signs.hasMatch(key)) key: value,
    };
    final names = kept.keys.toList()..sort();
    return '${inner.host}${inner.path}?${[for (final n in names) '$n=${kept[n]}'].join('&')}';
  }

  static final _signs = RegExp(
    r'^(oh|oe|x-expires|x-signature|x-signature-expires|_nc_.*)$',
    caseSensitive: false,
  );

  final String _same;

  final String src;
  final int width;

  static final _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..idleTimeout = const Duration(seconds: 90);
  static const _most = 600;
  static Future<Directory>? _room;

  static Future<Directory> _open() async {
    final room = await Directory(
      '${Directory.systemTemp.path}/krietas_pictures',
    ).create(recursive: true);
    // The ones that were saved first go first.
    final all = [
      await for (final f in room.list())
        if (f is File) (f, (await f.stat()).modified),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    for (final (f, _) in all.take(
      all.length > _most ? all.length - _most : 0,
    )) {
      await f.delete();
    }
    return room;
  }

  /// The same for one address every time, also after a restart.
  static String _name(String address) {
    var a = 0x811c9dc5, b = 5381;
    for (final c in address.codeUnits) {
      a = ((a ^ c) * 0x01000193) & 0xffffffff;
      b = (b * 33 + c) & 0xffffffff;
    }
    return '${a.toRadixString(16)}_${b.toRadixString(16)}_${address.length}';
  }

  static Future<Uint8List?> _fetch(String address) async {
    try {
      final asked = await _http.getUrl(Uri.parse(address));
      asked.headers.set(HttpHeaders.acceptHeader, 'image/webp,image/*');
      final answer = await asked.close();
      if (answer.statusCode != 200) {
        await answer.drain<void>();
        return null;
      }
      return await consolidateHttpClientResponseBytes(answer);
    } on Exception {
      return null;
    }
  }

  static Future<Uint8List?> _still(String src) async {
    try {
      return await const MethodChannel('krietas/files')
          .invokeMethod<Uint8List>('frame', src);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// The small one from the server, or the whole one when it has none.
  Future<Uint8List?> _picture() async {
    if (isPublicVideo(src)) return _still(src);
    final small = smallPicture(src, width);
    return (small == null ? null : await _fetch(small)) ?? await _fetch(src);
  }

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    File? file;
    try {
      file = File(
        '${(await (_room ??= _open())).path}/${_name('$width $_same')}',
      );
      if (await file.exists()) {
        final kept = await file.readAsBytes();
        return await decode(await ui.ImmutableBuffer.fromUint8List(kept));
      }
    } on Exception {
      // A phone without room still shows the picture.
    }
    final bytes = await _picture();
    if (bytes == null || bytes.isEmpty) {
      // Tried again the next time it is shown.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      throw StateError('No picture');
    }
    final codec = await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    if (file != null) unawaited(_keep(file, bytes));
    return codec;
  }

  /// Written beside it first, so half a picture is never kept.
  static Future<void> _keep(File file, Uint8List bytes) async {
    try {
      final part = File('${file.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
    } on Exception {
      // It is asked for again the next time.
    }
  }

  @override
  Future<SavedPicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    SavedPicture key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1);

  @override
  bool operator ==(Object other) =>
      other is SavedPicture && other._same == _same && other.width == width;

  @override
  int get hashCode => Object.hash(_same, width);
}

/// The picture at [src], kept on the phone when it is a public one.
/// [side] is the longest side it is shown at, in the phone's own dots.
ImageProvider webPicture(String src, {required double side}) {
  if (isPublicVideo(src)) return SavedPicture(src, 640);
  // Room for the part that is cut off when a wide picture fills a square.
  final width = _widths.firstWhere((w) => w >= side * 1.2, orElse: () => 1200);
  final public =
      smallPicture(src, width) != null ||
      Uri.tryParse(src)?.host == 'i.ytimg.com';
  return public ? SavedPicture(src, width) : NetworkImage(src);
}

/// The sizes the server makes.
const _widths = [128, 256, 384, 640, 828, 1200];
