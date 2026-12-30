import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/api/api_creator.dart' show appRoute;
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/ui/core/kit.dart';

import 'helpers.dart';

void main() {
  const first = 'Azania Foods accepted your proposal';
  final button = find.descendant(
    of: find.byType(SwipeToClear),
    matching: find.byWidgetPredicate((w) => w is Tap && w.label == 'Clear'),
  );

  testWidgets('a tap marks it as read and opens its page', (t) async {
    final data = SampleRepositories(delay: Duration.zero);
    final r = Robot(t);
    await r.open(Role.creator, '/c/notifications', data: data);
    for (final word in ['Open', 'View', 'Reply', 'Fix', 'Read']) {
      r.misses(word);
    }
    await r.tap(first);
    expect(find.byType(KSheet), findsNothing);
    expect(find.byType(SwipeToClear), findsNothing);
    final now = await data.notices(Role.creator);
    expect(now.firstWhere((n) => n.title == first).unread, isFalse);
    await r.close();
  });

  testWidgets('one without a page opens in a sheet with all its words', (
    t,
  ) async {
    final long = 'The mail connection stopped working. ' * 8;
    final r = Robot(t);
    await r.open(Role.admin, '/a/notifications', data: _Says(long));
    await r.tap('Finance: 2 payment items stuck');
    expect(find.byType(KSheet), findsOneWidget);
    final words = find.descendant(
      of: find.byType(KSheet),
      matching: find.text(long.trim()),
    );
    expect(words, findsOneWidget);
    expect(
      find.descendant(of: find.byType(KSheet), matching: find.text('3 h ago')),
      findsOneWidget,
    );
    await r.close();
  });

  test('links of notifications open their own page', () {
    for (final (role, link, page) in [
      (Role.admin, '/admin/users/creator/u1', '/a/users/u1'),
      (Role.admin, '/admin/users/brand/u2?tab=social&account=3', '/a/users/u2'),
      (Role.admin, '/admin/users', '/a/users'),
      (Role.admin, '/admin/kyc', '/a/reviews'),
      (Role.admin, '/admin/kyc/k1', '/a/reviews/k1'),
      (Role.admin, '/admin/emails?tab=inbox&thread=t1', '/a/email/t1'),
      (Role.admin, '/admin/emails?tab=agent', '/a/email'),
      (Role.admin, '/admin/submissions', '/a/messages'),
      (Role.admin, '/admin/operations?tab=leads', '/a/leads'),
      (Role.admin, '/admin/operations', '/a'),
      (Role.admin, '/admin/settings', '/a/settings'),
      (Role.admin, '/admin/messages?conversation=c1', '/a/chats/c1'),
      (Role.creator, '/creator/settings/kyc/trust', '/c/badge'),
      (Role.creator, '/creator/verification', '/c/verification'),
      (Role.creator, '/creator/deliverables/d1/edit', '/c/work'),
      (Role.brand, '/brand/settings/kyc', '/b/verification'),
      (Role.brand, '/brand/post', '/b/post'),
      (Role.brand, '', '/b'),
    ]) {
      expect(appRoute(role, link), page, reason: link);
    }
  });

  testWidgets('a short swipe shows Clear, a tap closes it again', (t) async {
    final data = SampleRepositories(delay: Duration.zero);
    final before = (await data.notices(Role.creator)).length;
    final r = Robot(t);
    await r.open(Role.creator, '/c/notifications', data: data);
    expect(button, findsNothing);
    await t.drag(find.text(first), const Offset(-120, 0));
    await r.settle();
    expect(t.getSize(button).width, closeTo(88, 1));
    // Opening another row closes this one.
    await t.drag(find.text('Project funds are secured'), const Offset(-120, 0));
    await r.settle();
    expect(button, findsOneWidget);
    // A tap on the open row closes it and opens nothing.
    await t.tapAt(t.getCenter(button) - const Offset(120, 0));
    await r.settle();
    expect(button, findsNothing);
    expect(find.byType(KSheet), findsNothing);
    expect(await data.notices(Role.creator), hasLength(before));
    await t.drag(find.text(first), const Offset(-120, 0));
    await r.settle();
    await t.tap(button);
    await r.settle();
    await r.settle();
    r.misses(first);
    expect(await data.notices(Role.creator), hasLength(before - 1));
    await r.close();
  });

  testWidgets('a long swipe clears at once', (t) async {
    final data = SampleRepositories(delay: Duration.zero);
    final before = (await data.notices(Role.creator)).length;
    final r = Robot(t);
    await r.open(Role.creator, '/c/notifications', data: data);
    await t.drag(find.text(first), const Offset(-300, 0));
    await r.settle();
    await r.settle();
    r.misses(first);
    expect(await data.notices(Role.creator), hasLength(before - 1));
    await r.close();
  });

  testWidgets('a notification comes back when it was not cleared', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/notifications', data: _Refuses());
    await t.drag(find.text(first), const Offset(-300, 0));
    await r.settle();
    await r.settle();
    r.sees(first);
    expect(button, findsNothing);
    expect(t.getSize(find.byType(SwipeToClear).first).height, greaterThan(50));
    await r.close();
  });

  for (final (role, home) in [
    (Role.creator, 'c'),
    (Role.brand, 'b'),
    (Role.admin, 'a'),
  ]) {
    testWidgets('${role.name} clears every notification once sure', (t) async {
      final data = SampleRepositories(delay: Duration.zero);
      final r = Robot(t);
      await r.open(role, '/$home/notifications', data: data);
      await r.tap('More');
      await r.tap('Clear all');
      await r.tap('Cancel');
      expect(await data.notices(role), isNotEmpty);
      await r.tap('More');
      await r.tap('Clear all');
      await r.tap('Clear all');
      expect(await data.notices(role), isEmpty);
      r.sees('You’re up to date');
      await r.close();
    });
  }
}

class _Says extends SampleRepositories {
  _Says(this.words) : super(delay: Duration.zero);

  final String words;

  @override
  Future<List<Notice>> notices(Role role) async => [
    Notice(
      NoticeKind.alert,
      'Finance: 2 payment items stuck',
      '${words.trim()} · 3 h',
      Photos.krietasMark,
      '/a',
      unread: true,
    ),
  ];
}

class _Refuses extends SampleRepositories {
  _Refuses() : super(delay: Duration.zero);

  @override
  Future<void> clearNotice(Role role, Notice notice) async =>
      throw const ApiException('That didn’t work.');
}
