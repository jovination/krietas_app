import 'dart:math';

import '../../domain/models/models.dart';
import '../../domain/use_cases/format.dart';

/// Reads values from the API without trusting that each one is there.
typedef Json = Map<String, dynamic>;

extension JsonRead on Json {
  String str(String key, [String or = '']) {
    final v = this[key];
    return v == null || '$v'.isEmpty ? or : '$v';
  }

  String? text(String key) => str(key).isEmpty ? null : str(key);

  int count(String key, [int or = 0]) => switch (this[key]) {
    final num n => n.round(),
    final String s => num.tryParse(s)?.round() ?? or,
    _ => or,
  };

  double? decimal(String key) => switch (this[key]) {
    final num n => n.toDouble(),
    final String s => double.tryParse(s),
    _ => null,
  };

  bool flag(String key) => this[key] == true;

  DateTime? time(String key) => DateTime.tryParse(str(key))?.toLocal();

  Json? child(String key) =>
      this[key] is Map ? Json.from(this[key] as Map) : null;

  List<Json> rows(String key) => [
    if (this[key] case final List<Object?> all)
      for (final x in all)
        if (x is Map) Json.from(x),
  ];

  List<String> strings(String key) => [
    if (this[key] case final List<Object?> all)
      for (final x in all) '$x',
  ];

  List<Platform> platforms(String key) => [
    for (final x in strings(key)) ?platformOf(x),
  ];
}

Platform? platformOf(String name) =>
    Platform.values.asNameMap()[name.toLowerCase()];

/// 34200 becomes 34.2K.
String shortCount(num n) {
  String cut(num v, String unit) =>
      '${v.toStringAsFixed(1).replaceFirst('.0', '')}$unit';
  return n >= 1000000
      ? cut(n / 1000000, 'M')
      : n >= 1000
      ? cut(n / 1000, 'K')
      : '${n.round()}';
}

/// Captions are shown as plain words.
String withoutHashtags(String caption) => caption
    .replaceAll(RegExp(r'[#＃][\p{L}\p{M}\p{N}_]+', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String percent(num n) =>
    '${n.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}%';

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

int daysAgo(DateTime t) =>
    (_day(DateTime.now()).difference(_day(t)).inHours / 24).round();

String clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "9 min", "3 h", "Yesterday", "4 d" or a day.
String ago(DateTime? t) {
  if (t == null) return '';
  final gone = DateTime.now().difference(t);
  return gone.inMinutes < 1
      ? 'Now'
      : gone.inMinutes < 60
      ? '${gone.inMinutes} min'
      : daysAgo(t) == 0
      ? '${gone.inHours} h'
      : daysAgo(t) == 1
      ? 'Yesterday'
      : daysAgo(t) < 7
      ? '${daysAgo(t)} d'
      : shortDay(t);
}

/// "today", "yesterday", "3 days ago" or "18 Dec".
String daysAgoText(DateTime? t) => t == null
    ? ''
    : switch (daysAgo(t)) {
        <= 0 => 'today',
        1 => 'yesterday',
        final n when n < 7 => '$n days ago',
        _ => shortDay(t),
      };

/// Title above a group of moves.
String dayTitle(DateTime? t) => t == null
    ? ''
    : switch (daysAgo(t)) {
        0 => 'Today',
        1 => 'Yesterday',
        _ => '${t.day} ${monthName(t).split(' ').first}',
      };

String fullTime(DateTime? t) => t == null ? '' : '${longDay(t)}, ${clock(t)}';

String chatTime(DateTime? t) => t == null
    ? ''
    : switch (daysAgo(t)) {
        0 => clock(t),
        1 => 'Yesterday',
        _ => shortDay(t),
      };

/// Days as the API stores them.
String isoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Numbers are saved as 07…, +255… or 255…, and shown one way.
String phoneText(String phone) {
  final d = phone.replaceAll(RegExp(r'\D'), '');
  final local = d.startsWith('255')
      ? d.substring(3)
      : d.startsWith('0')
      ? d.substring(1)
      : d;
  return local.length != 9
      ? phone
      : '+255 ${local.substring(0, 3)} ${local.substring(3, 6)} ${local.substring(6)}';
}

/// The way the API reads a number: 0612345678.
String phoneDigits(String phone) {
  final d = phone.replaceAll(RegExp(r'\D'), '');
  return d.startsWith('255') ? '0${d.substring(3)}' : d;
}

/// The mobile money company behind a number, by its first digits.
String networkOf(String phone) {
  final d = phoneDigits(phone);
  return switch (d.length < 3 ? '' : d.substring(0, 3)) {
    '074' || '075' || '076' || '079' => 'M-Pesa',
    '071' || '065' || '067' || '077' => 'Mixx by Yas',
    '078' || '068' || '069' => 'Airtel Money',
    '061' || '062' => 'HaloPesa',
    _ => 'Mobile money',
  };
}

final _random = Random.secure();

/// A random name for one request.
String uuid() {
  final b = List.generate(16, (_) => _random.nextInt(256));
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
