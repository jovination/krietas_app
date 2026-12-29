import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/use_cases/your_creators.dart';

Person _p(String id, {bool verified = false}) =>
    Person(id: id, name: id, handle: '', photo: '', verified: verified);

void main() {
  final all = [_p('a'), _p('b', verified: true), _p('c'), _p('d')];
  List<String> ids({List<Person> hired = const [], List<Person>? from}) => [
    for (final p in yourCreators(hired: hired, all: from ?? all)) p.id,
  ];

  test('hired creators come first, then verified ones, each once', () {
    expect(ids(hired: [_p('c'), _p('b'), _p('c')]), ['c', 'b']);
    expect(ids(hired: [_p('d')]), ['d', 'b']);
    expect(ids(hired: [_p('new')]), ['new', 'b']);
  });

  test('others never stand in the row', () {
    expect(ids(from: [_p('a'), _p('c')]), isEmpty);
  });

  test('Discover shows hired, then verified, then the rest', () {
    expect(trustedFirst(all, hired: {'d'}).map((p) => p.id), [
      'd',
      'b',
      'a',
      'c',
    ]);
  });
}
