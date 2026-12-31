import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/services/sample_data.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/use_cases/find_creators.dart';
import 'package:krietas/ui/features/discover/view_models/people_search.dart';

import 'flows/helpers.dart';

Person _person(int n, {String? name}) => Person(
  id: 'p$n',
  name: name ?? 'Person $n',
  handle: '@p$n',
  photo: Sample.jovination.photo,
  stats: const [('20K', 'Followers')],
);

/// 90 creators, 40 on a page, and someone only the API knows.
class _Many extends SampleRepositories {
  _Many() : super(delay: Duration.zero);

  final asked = <(CreatorSearch, String?)>[];
  final names = <String>[];

  @override
  Future<CreatorPage> creators([
    CreatorSearch search = everyCreator,
    String? after,
  ]) async {
    asked.add((search, after));
    if (search.topic == 'Food') {
      return (people: [_person(500, name: 'Cook')], total: 1, next: null);
    }
    final from = int.parse(after ?? '0');
    final to = (from + 40).clamp(0, 90);
    return (
      people: [for (var i = from; i < to; i++) _person(i)],
      total: 90,
      next: to < 90 ? '$to' : null,
    );
  }

  @override
  Future<List<Person>> people([String name = '']) async {
    names.add(name);
    return name.isEmpty
        ? [for (var i = 0; i < 50; i++) _person(i)]
        : [_person(700, name: 'Zawadi')];
  }
}

Future<void> _drag(Robot r, double by) async {
  await r.t.drag(find.byType(CustomScrollView).last, Offset(0, by));
  await r.settle();
}

Future<void> more(Robot r) => _drag(r, -9000);
Future<void> up(Robot r) => _drag(r, 9000);

void main() {
  testWidgets('creators come a page at a time', (t) async {
    final data = _Many();
    final r = Robot(t);
    await r.open(Role.brand, '/b/discover', data: data);
    expect(data.asked.map((a) => a.$2), [null]);
    // 20 are drawn at once. The next 20 are here already.
    await r.tap('Show more', last: true);
    expect(data.asked, hasLength(1));
    await r.tap('Show more', last: true);
    expect(data.asked.last.$2, '40');
    await more(r);
    r.sees('Person 50');
    await up(r);
    // Other words above the list start again from the first page.
    await r.tap('Food');
    expect(data.asked.last, (
      (
        followers: 0.0,
        maxFollowers: null,
        er: 0.0,
        maxEr: null,
        platforms: everyCreator.platforms,
        sort: CreatorSort.trusted,
        verified: false,
        topic: 'Food',
      ),
      null,
    ));
    r.sees('Cook');
    r.misses('Person 50');
    await r.close();
  });

  testWidgets('a name is looked up by the API', (t) async {
    final data = _Many();
    final r = Robot(t);
    await r.open(Role.brand, '/b/search', data: data);
    await more(r);
    r.sees('The first 50 creators. Search a name to find others.');
    await up(r);
    await t.enterText(find.byType(EditableText), 'zaw');
    await t.pump(PeopleSearch.wait);
    await t.pump();
    expect(data.names, ['', 'zaw']);
    r.sees('Zawadi');
    r.sees('1 creator');
    await r.close();
  });
}
