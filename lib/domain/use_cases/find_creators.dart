import '../models/models.dart';

/// What a brand looks for. The API searches, because the list of everyone is
/// too long for a phone.
typedef CreatorSearch = ({
  /// In thousands. A highest value of null is no limit.
  double followers,
  double? maxFollowers,

  /// In percent.
  double er,
  double? maxEr,
  Set<Platform> platforms,
  CreatorSort sort,
  bool verified,

  /// A word on the creator's card, like "Food". Empty for all.
  String topic,
});

enum CreatorSort { trusted, followers, engagement }

const everyCreator = (
  followers: 0.0,
  maxFollowers: null,
  er: 0.0,
  maxEr: null,
  platforms: <Platform>{},
  sort: CreatorSort.trusted,
  verified: false,
  topic: '',
);

/// One page of creators, how many there are in all, and where the next page
/// starts. [next] is null on the last page.
typedef CreatorPage = ({List<Person> people, int total, String? next});

/// "56K" becomes 56000 and "7.4%" becomes 7.4.
double readNumber(String s) {
  final n = double.tryParse(s.replaceAll(RegExp('[^0-9.]'), '')) ?? 0;
  return s.contains('M')
      ? n * 1000000
      : s.contains('K')
      ? n * 1000
      : n;
}

/// The same search over the sample people, which have no API.
List<Person> pickCreators(
  Iterable<Person> all,
  CreatorSearch f,
  Set<Platform> Function(String id) platformsOf,
) {
  double followers(Person p) => readNumber(p.stats.firstOrNull?.$1 ?? '0');
  double er(Person p) => readNumber(p.er ?? '0');
  final list = [
    for (final p in all)
      if (p.stats.isNotEmpty &&
          followers(p) >= f.followers * 1000 &&
          followers(p) <= (f.maxFollowers ?? double.infinity) * 1000 &&
          er(p) >= f.er &&
          er(p) <= (f.maxEr ?? double.infinity) &&
          (f.platforms.isEmpty ||
              platformsOf(p.id).any(f.platforms.contains)) &&
          (!f.verified || p.verified) &&
          p.about.toLowerCase().contains(f.topic.toLowerCase()))
        p,
  ];
  switch (f.sort) {
    case CreatorSort.trusted:
      break;
    case CreatorSort.followers:
      list.sort((a, z) => followers(z).compareTo(followers(a)));
    case CreatorSort.engagement:
      list.sort((a, z) => er(z).compareTo(er(a)));
  }
  return list;
}
