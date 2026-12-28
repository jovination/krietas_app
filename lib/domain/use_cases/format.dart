/// 1234567 becomes 1,234,567.
String groupDigits(int v) => v.abs().toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);

/// Money as it is written across Krietas.
String tsh(int v) => 'TSH ${groupDigits(v)}';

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
