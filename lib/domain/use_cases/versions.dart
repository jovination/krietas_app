/// Whether version [a], such as "1.2.0", came before [b]. False when either
/// can't be read, so a mistake on the server never locks anyone out.
bool isOlder(String a, String b) {
  List<int>? numbers(String v) {
    if (!RegExp(r'^\d+(\.\d+){0,3}$').hasMatch(v.trim())) return null;
    return [for (final n in v.trim().split('.')) int.parse(n)];
  }

  final x = numbers(a), y = numbers(b);
  if (x == null || y == null) return false;
  for (var i = 0; i < 4; i++) {
    final m = x.elementAtOrNull(i) ?? 0, n = y.elementAtOrNull(i) ?? 0;
    if (m != n) return m < n;
  }
  return false;
}
