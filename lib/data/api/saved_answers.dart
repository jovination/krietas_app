import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'aside.dart';

/// The last answer to each question, so a page can show what it knew while the
/// new answer is on its way. The main pages also find theirs after a restart.
class SavedAnswers {
  SavedAnswers([this._file]);

  /// Kept in the app's own cache, which is not part of a backup.
  static Future<SavedAnswers> open([Directory? room]) async {
    final file = File(
      '${(room ?? Directory.systemTemp).path}/krietas_answers.json',
    );
    final all = SavedAnswers(file);
    try {
      if (await file.exists()) {
        final now = DateTime.now();
        for (final MapEntry(:key, value: (at, text)) in (await readKept(
          file,
        )).entries) {
          final time = DateTime.fromMillisecondsSinceEpoch(at);
          if (now.difference(time) < _longest) {
            all._texts[key] = (time, text);
          }
        }
      }
    } on Object {
      // Half a file is the same as none.
      all._texts.clear();
    }
    return all;
  }

  static const _longest = Duration(days: 7);
  static const _most = 150, _mostText = 400 * 1024;

  /// Money, identity and sign-in are always asked for.
  static final _never = RegExp(
    r'^/(auth|files|kyc|payments|admin|operations|me/(security|payment-destination)|'
    r'brands/me/billing|creators/me/(earnings|withdrawals?))(/|$)',
  );

  /// What the main pages of creators and brands show.
  static final _pages = RegExp(
    r'^/(me|me/counts|creators|creators/me|creators/me/(home|insights|social/accounts)|'
    r'creators/[^/]+(/(portfolio|content|insights|reviews))?|brands|brands/[^/]+|'
    r'growth-tips|campaigns/[^/]+|'
    r'applications/(mine|brand)|'
    r'deliverables/(mine|brand)|escrow/mine|earn/(campaigns|videos)/mine|'
    r'platform/commission-rates|reviews/me)$',
  );

  final File? _file;
  final _values = <String, Object?>{};
  final _texts = <String, (DateTime, String)>{};
  Timer? _soon;
  Future<void> _writing = Future.value();

  bool has(String key) => _values.containsKey(key) || _texts.containsKey(key);

  Future<Object?> read(String key) async {
    if (_values.containsKey(key)) return _values[key];
    final kept = _texts[key]!;
    final value = await decodeText(kept.$2);
    // A newer answer may have come, or someone signed out.
    if (_texts[key] == kept) _values.putIfAbsent(key, () => value);
    return value;
  }

  /// [raw] is the answer as it came, so it needs no writing out again.
  void save(String path, String key, Object? value, [String? raw]) {
    if (_never.hasMatch(path)) return;
    _values
      ..remove(key)
      ..[key] = value;
    if (_values.length > _most) _values.remove(_values.keys.first);
    if (_file == null || !_pages.hasMatch(path)) return;
    final text = raw ?? jsonEncode(value);
    if (text.length > _mostText) {
      _texts.remove(key);
    } else {
      _texts
        ..remove(key)
        ..[key] = (DateTime.now(), text);
      if (_texts.length > _most) _texts.remove(_texts.keys.first);
    }
    _later();
  }

  /// Forgets the answers of [paths]. The counts change with them.
  void drop(RegExp paths) {
    bool gone(String key) {
      final path = (Uri.tryParse(key)?.path ?? key).replaceFirst(
        RegExp(r'^.*/api/v1'),
        '',
      );
      return paths.hasMatch(path) || path == '/me/counts';
    }

    _values.removeWhere((key, _) => gone(key));
    _texts.removeWhere((key, _) => gone(key));
  }

  /// After a change the old answers are wrong.
  void clear() {
    _values.clear();
    if (_texts.isEmpty) return;
    _texts.clear();
    _later();
  }

  /// Someone signed out: nothing of theirs may stay, not even for a moment.
  Future<void> wipe() {
    _values.clear();
    _texts.clear();
    _soon?.cancel();
    _soon = null;
    return _write();
  }

  void _later() {
    if (_file == null) return;
    _soon ??= Timer(const Duration(seconds: 1), () {
      _soon = null;
      unawaited(_write());
    });
  }

  /// One at a time, so an older one never lands on a newer one.
  Future<void> _write() => _writing = _writing.then((_) async {
    final file = _file;
    if (file == null) return;
    try {
      if (_texts.isEmpty) {
        if (await file.exists()) await file.delete();
        return;
      }
      await writeKept(file, {
        for (final MapEntry(:key, :value) in _texts.entries)
          key: (value.$1.millisecondsSinceEpoch, value.$2),
      });
    } on Exception catch (e) {
      debugPrint('Answers were not kept: $e');
    }
  });
}
