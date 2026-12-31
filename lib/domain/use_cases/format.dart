/// 1234567 becomes 1,234,567.
String groupDigits(int v) => v.abs().toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);

/// Money as it is written across Krietas.
/// "5%" or "1.5%", without zeros that say nothing.
String plainPercent(num p) =>
    '${p.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}%';

/// Puts a dot between the parts that are known.
String dots(Iterable<String?> parts) =>
    parts.where((x) => x != null && x.isNotEmpty).join(' · ');

/// A rating, or "New" for someone nobody rated yet.
String ratingText(double v) => v == 0 ? 'New' : '$v';

String tsh(int v) => 'TZS ${groupDigits(v)}';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

DateTime? parseLongDay(String text) {
  final parts = text.split(' ');
  if (parts.length != 3) return null;
  final day = int.tryParse(parts.first);
  final month = _months.indexWhere((m) => m.substring(0, 3) == parts[1]) + 1;
  final year = int.tryParse(parts.last);
  if (day == null || month == 0 || year == null) return null;
  final result = DateTime.utc(year, month, day);
  return result.day == day && result.month == month ? result : null;
}

String monthName(DateTime d) => '${_months[d.month - 1]} ${d.year}';
String shortDay(DateTime d) =>
    '${d.day} ${_months[d.month - 1].substring(0, 3)}';
String longDay(DateTime d) => '${shortDay(d)} ${d.year}';

String short(int v) => v >= 1000000
    ? '${((v / 10000).round() / 100).toString().replaceFirst(RegExp(r'\.0$'), '')}M'
    : v >= 1000
    ? '${v ~/ 1000}K'
    : '$v';

/// "https://www.krietas.com/" reads as "krietas.com".
String shortSite(String address) => address
    .replaceFirst(RegExp(r'^https?://(www\.)?', caseSensitive: false), '')
    .replaceFirst(RegExp(r'/$'), '');
