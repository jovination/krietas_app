import '../models/models.dart';

/// Who stands on top of a brand's home: only the creators it hired, newest
/// first, and then the verified ones.
List<Person> yourCreators({
  required Iterable<Person> hired,
  required Iterable<Person> all,
  int most = 8,
}) {
  final known = {for (final p in all) p.id: p};
  final chosen = <String, Person>{
    for (final p in hired) p.id: known[p.id] ?? p,
  };
  for (final p in all) {
    if (p.verified) chosen.putIfAbsent(p.id, () => p);
  }
  return chosen.values.take(most).toList();
}

/// All creators, with the ones a brand can rely on first: hired, then
/// verified, then the rest. Within each the order stays.
List<Person> trustedFirst(
  Iterable<Person> all, {
  Set<String> hired = const {},
}) {
  int rank(Person p) => hired.contains(p.id)
      ? 0
      : p.verified
      ? 1
      : 2;
  return [
    for (var r = 0; r < 3; r++)
      for (final p in all)
        if (rank(p) == r) p,
  ];
}
