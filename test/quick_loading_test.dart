import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_json.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/saved_answers.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/features/welcome/views/intro_view.dart';
import 'package:material_ui/material_ui.dart';

import 'flows/helpers.dart';

const _utf8 = {'content-type': 'application/json; charset=utf-8'};

void main() {
  final base = Uri.parse('https://api.example.test/api/v1');
  late Directory room;
  var n = 0;
  var offline = false;
  late List<String> asked;

  Future<ApiClient> open() async => ApiClient(
    base,
    MemoryTokenStore((access: 'a', refresh: 'r')),
    saved: await SavedAnswers.open(room),
    client: MockClient((r) async {
      asked.add('${r.method} ${r.url.path}');
      if (offline) throw http.ClientException('offline');
      return http.Response(jsonEncode({'n': ++n}), 200);
    }),
  );
  File file() => File('${room.path}/krietas_answers.json');
  Future<void> written() =>
      Future<void>.delayed(const Duration(milliseconds: 1300));

  setUp(() async {
    n = 0;
    offline = false;
    asked = [];
    room = await Directory.systemTemp.createTemp('krietas-answers-');
    addTearDown(() => room.delete(recursive: true));
  });

  test(
    'main pages are known after a restart, money and messages are not',
    () async {
      final first = await open();
      const open_ = [
        '/creators/me/home',
        '/campaigns/public',
        '/creators/7',
        '/creators/7/reviews',
        '/creators/7/portfolio',
      ];
      const closed = [
        '/creators/me/earnings',
        '/creators/me/withdrawals',
        '/kyc/me',
        '/conversations',
      ];
      for (final p in [...open_, ...closed]) {
        await first.get(p);
      }
      await written();
      final text = await file().readAsString();
      for (final p in closed) {
        expect(text, isNot(contains(p)));
      }
      final next = await open();
      asked.clear();
      for (final p in open_) {
        expect(await ApiClient.early(() => next.map(p)), isNotNull);
      }
      for (final p in closed) {
        expect(await ApiClient.early(() => next.map(p)), isNull);
      }
      expect(asked, isEmpty, reason: 'looking back must not use the network');
    },
  );

  test('a change forgets the old answers, a message does not', () async {
    final api = await open();
    Future<Object?> known() => ApiClient.early(() => api.map('/brands/me'));
    await api.get('/brands/me');
    await api.post('/conversations/1/messages', {'text': 'Hi'});
    expect(await known(), {'n': 1});
    await api.patch('/brands/me', {'name': 'New'});
    expect(await known(), isNull);
  });

  test('nothing stays on the phone after signing out', () async {
    final api = await open();
    final late = api.get('/brands/me');
    await api.forgetAll();
    await late;
    await written();
    expect(file().existsSync(), isFalse);
    expect(await ApiClient.early(() => api.map('/brands/me')), isNull);
  });

  test('a closed line is tried again for reading, never for sending', () async {
    final api = await open();
    offline = true;
    await expectLater(api.get('/me'), throwsA(isA<OfflineException>()));
    expect(asked, hasLength(2));
    asked.clear();
    await expectLater(api.post('/x'), throwsA(isA<OfflineException>()));
    expect(asked, hasLength(1));
  });

  test('a long answer is read and kept beside the screen', () async {
    final words = 'Habari ya asubuhi, karibu Krietas – ✅ ' * 2000;
    Future<ApiClient> long() async => ApiClient(
      base,
      MemoryTokenStore((access: 'a', refresh: 'r')),
      saved: await SavedAnswers.open(room),
      client: MockClient((r) async {
        asked.add(r.url.path);
        return r.url.path.endsWith('/broken')
            ? http.Response('{"words": "$words', 200, headers: _utf8)
            : http.Response(jsonEncode({'words': words}), 200, headers: _utf8);
      }),
    );
    final api = await long();
    expect((await api.map('/brands/me')).str('words'), words);
    await expectLater(api.get('/broken'), throwsA(isA<ApiException>()));
    await written();
    final next = await long();
    asked.clear();
    final known = await ApiClient.early(() => next.map('/brands/me'));
    expect(known?.str('words'), words);
    expect(asked, isEmpty);
  });

  test('the next pages load ahead, and stop when someone signs out', () async {
    Future<List<String>> after(Role role, {bool leave = false}) async {
      asked.clear();
      late final ApiRepositories data;
      data = ApiRepositories(
        ApiClient(
          base,
          MemoryTokenStore((access: 'a', refresh: 'r')),
          client: MockClient((r) async {
            asked.add(r.url.path.replaceFirst('/api/v1', ''));
            if (leave) data.forgetPerson();
            return http.Response(
              r.url.path.endsWith('/me')
                  ? jsonEncode({'id': '1', 'role': role.name})
                  : '{"items": []}',
              200,
            );
          }),
        ),
      );
      await data.ready(role);
      await data.ready(role);
      return asked;
    }

    final brand = await after(Role.brand);
    expect(
      brand,
      containsAll([
        '/campaigns/mine',
        '/deliverables/brand',
        '/conversations',
        '/creators',
      ]),
    );
    expect(brand.where((p) => p == '/creators'), hasLength(1));
    expect(
      await after(Role.creator),
      containsAll(['/applications/mine', '/conversations', '/brands']),
    );
    expect(await after(Role.admin), isEmpty);
    expect(await after(Role.brand, leave: true), isNot(contains('/creators')));
  });

  testWidgets('coming back after a while brings the news', (t) async {
    addTearDown(() => Back.away = const Duration(minutes: 1));
    var news = 0;
    final back = Back(() => news++);
    void go(List<AppLifecycleState> states) {
      for (final s in states) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
    }

    void visit() => go(const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    visit();
    expect(news, 0, reason: 'a short look elsewhere');
    Back.away = Duration.zero;
    visit();
    expect(news, 1);
    back.dispose();
    visit();
    expect(news, 1);
  });

  test('a page shows the known value, then the new one', () async {
    final fresh = Completer<int>();
    final seen = <int?>[];
    final l = Loader<int>(() => fresh.future, early: () async => 1);
    l.addListener(() => seen.add(l.value));
    await pumpEventQueue();
    expect((l.hasValue, l.value), (true, 1));
    fresh.complete(2);
    await pumpEventQueue();
    expect(seen, [1, 2]);
  });

  test('offline keeps the known value, and says so', () async {
    final l = Loader<int>(
      () async => throw const OfflineException(),
      early: () async => 1,
    );
    await pumpEventQueue();
    expect((l.value, l.failed, l.offline), (1, false, true));
    final none = Loader<int>(
      () async => throw const OfflineException(),
      early: () async => null,
    );
    await pumpEventQueue();
    expect((none.hasValue, none.failed), (false, true));
  });

  testWidgets('someone signed in starts at home, without the opening page', (
    t,
  ) async {
    final r = Robot(t);
    await r.open(Role.brand, '/');
    expect(find.byType(SplashView), findsNothing);
    expect(find.byType(HomeBar), findsOneWidget);
    await r.close();
  });
}
