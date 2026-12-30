import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/live.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';

const _json = {'content-type': 'application/json; charset=utf-8'};

String _token(DateTime end, String name) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o)));
  return '${part({})}.${part({'exp': end.millisecondsSinceEpoch ~/ 1000, 'n': name})}.x';
}

void main() {
  late HttpServer server;
  late List<String?> tokens;
  late List<WebSocket> lines;
  late Set<String> here;
  late int asked;
  late MemoryTokenStore store;
  late ApiRepositories data;

  Future<void> until(bool Function() ready) async {
    for (var i = 0; i < 200 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  setUp(() async {
    Live.pause = const Duration(milliseconds: 20);
    tokens = [];
    lines = [];
    here = {};
    asked = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      expect(r.uri.query, isEmpty);
      tokens.add(r.headers.value('authorization')?.replaceFirst('Bearer ', ''));
      expect(r.uri.path, '/api/v1/ws');
      lines.add(await WebSocketTransformer.upgrade(r));
      lines.last.listen((_) {});
    });
    store = MemoryTokenStore((
      access: _token(DateTime.now().add(const Duration(hours: 1)), 'first'),
      refresh: 'r',
    ));
    data = ApiRepositories(
      ApiClient(
        Uri.parse('http://127.0.0.1:${server.port}/api/v1'),
        store,
        client: MockClient((r) async {
          final path = r.url.path.replaceFirst('/api/v1', '');
          final Object body = switch (path) {
            '/me' => {'id': 'me', 'role': 'brand'},
            '/conversations' => [
              for (final who in ['asha', 'juma'])
                {
                  'id': 'c-$who',
                  'brand_id': 'me',
                  'creator_id': who,
                  'last_message_preview': 'Hi',
                },
            ],
            '/presence' => {
              'online_user_ids': [
                ...?r.url.queryParametersAll['user_ids']?.where(here.contains),
              ],
            },
            '/auth/refresh' => {
              'access_token': _token(
                DateTime.now().add(const Duration(hours: 1)),
                'renewed',
              ),
            },
            _ => {'user_id': path.split('/').last, 'name': path},
          };
          if (path == '/presence') asked++;
          return http.Response(jsonEncode(body), 200, headers: _json);
        }),
      ),
    );
  });

  tearDown(() async {
    data.present(false);
    await server.close(force: true);
  });

  bool active(String who) => data.messages.chat(Role.brand, who)!.online;
  void say(String type, Map<String, Object?> payload) =>
      lines.last.add(jsonEncode({'type': type, 'payload': payload}));

  test('people come and go in the chats', () async {
    here = {'asha'};
    data.present(true);
    await data.messages.refresh();
    await until(() => active('asha'));
    expect(active('juma'), isFalse);
    await until(() => lines.isNotEmpty);

    here = {'juma'};
    say('presence.updated', {'user_id': 'juma', 'online': true});
    say('presence.updated', {'user_id': 'asha', 'online': false});
    lines.last.add('not json');
    await until(() => active('juma') && !active('asha'));

    // Nobody new, so the line is trusted and nothing is asked again.
    final before = asked;
    await data.messages.refresh();
    expect(asked, before);
  });

  test('the line is there only while the app is open', () async {
    data.present(true);
    await until(() => data.messages.live.connected);
    data.present(false);
    await until(() => lines.single.closeCode != null);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(lines, hasLength(1));
    data.present(true);
    await until(() => lines.length == 2);
  });

  test('a line that breaks comes back', () async {
    data.present(true);
    await until(() => data.messages.live.connected);
    await lines.single.close();
    await until(() => lines.length == 2 && data.messages.live.connected);
  });

  test('a sign-in that ran out is renewed first', () async {
    store.tokens = (
      access: _token(DateTime.now().subtract(const Duration(hours: 1)), 'old'),
      refresh: 'r',
    );
    data.present(true);
    await until(() => tokens.isNotEmpty);
    expect(tokens.single, store.tokens!.access);
    expect(
      utf8.decode(base64Url.decode(tokens.single!.split('.')[1])),
      contains('renewed'),
    );
  });

  test('nobody signed in means no line', () async {
    store.tokens = null;
    data.present(true);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(lines, isEmpty);
  });
}
