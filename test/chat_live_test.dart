import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_json.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';

Map<String, Object?> _row(int n, String body, {String from = 'me'}) => {
  'id': 'm$n',
  'conversation_id': 'c1',
  'sender_id': from,
  'body': body,
  'sent_at': '2026-12-30T10:00:${'$n'.padLeft(2, '0')}.000001Z',
};

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> _soon() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late List<Map<String, Object?>> rows;
  late List<String> posted;
  late List<Completer<void>> answers;
  late int reads;
  late ApiRepositories data;

  setUp(() async {
    rows = [_row(1, 'Hi', from: 'asha')];
    posted = [];
    answers = [];
    reads = 0;
    data = ApiRepositories(
      ApiClient(
        Uri.parse('https://test.example/api/v1'),
        MemoryTokenStore((access: 'a', refresh: 'r')),
        client: MockClient((r) async {
          final path = r.url.path.replaceFirst('/api/v1', '');
          if (r.method == 'POST' && path.endsWith('/messages')) {
            final body = (jsonDecode(r.body) as Map)['body'] as String;
            posted.add(body);
            // Saved at once. The answer takes as long as the test wants.
            final row = _row(rows.length + 1, body);
            rows.add(row);
            final wait = Completer<void>();
            answers.add(wait);
            await wait.future;
            return _json(row);
          }
          if (path.endsWith('/messages')) reads++;
          return _json(switch (path) {
            '/me' => {'id': 'me', 'role': 'brand'},
            '/conversations' => [
              {
                'id': 'c1',
                'brand_id': 'me',
                'creator_id': 'asha',
                'last_message_preview': rows.last['body'],
              },
            ],
            '/conversations/c1/messages' => {'items': rows},
            _ => {'user_id': 'asha', 'name': 'Asha'},
          });
        }),
      ),
    );
    await data.messages.refresh();
    data.messages.watch('c1');
    await _soon();
  });
  tearDown(() => data.messages.watch(null));

  List<String> seen() => [
    for (final m in data.messages.chat(Role.brand, 'c1')!.messages) m.text,
  ];
  void say(String type, Map<String, Object?> payload) =>
      data.messages.live.onEvent(type, Json.from(payload));

  test('a sent message is there at once and never twice', () async {
    final ever = <int>{};
    final heard = data.messages.changes.listen(
      (_) => ever.add(seen().where((x) => x == 'Hello').length),
    );
    final sent = data.messages.send(
      Role.brand,
      'c1',
      const ChatMessage('Hello', mine: true),
    );
    expect(seen(), ['Hi', 'Hello']);
    await _soon();
    // The server shows it before it answers, by the line and in the list.
    say('messages.updated', {'conversation_id': 'c1', 'message': rows.last});
    say('messages.updated', {'conversation_id': 'c1'});
    await _soon();
    expect(seen(), ['Hi', 'Hello']);
    answers.single.complete();
    await sent;
    await _soon();
    expect(seen(), ['Hi', 'Hello']);
    expect(ever, {1});
    await heard.cancel();
  });

  test('the same words twice are two messages, in order', () async {
    const ok = ChatMessage('Ok', mine: true);
    final all = [
      data.messages.send(Role.brand, 'c1', ok),
      data.messages.send(Role.brand, 'c1', ok),
      data.messages.send(
        Role.brand,
        'c1',
        const ChatMessage('Bye', mine: true),
      ),
    ];
    expect(seen(), ['Hi', 'Ok', 'Ok', 'Bye']);
    for (var i = 0; i < 3; i++) {
      await _soon();
      expect(posted, ['Ok', 'Ok', 'Bye'].take(i + 1));
      say('messages.updated', {'conversation_id': 'c1'});
      await _soon();
      expect(seen(), ['Hi', 'Ok', 'Ok', 'Bye']);
      answers[i].complete();
    }
    await Future.wait(all);
    expect(seen(), ['Hi', 'Ok', 'Ok', 'Bye']);
  });

  test('a new message shows without asking the server', () async {
    final before = reads;
    final row = _row(2, 'Are you there?', from: 'asha');
    say('messages.updated', {'conversation_id': 'c1', 'message': row});
    expect(seen(), ['Hi', 'Are you there?']);
    expect(reads, before);
    final chat = data.messages.chats(Role.brand).single;
    expect((chat.last, chat.unread), ('Are you there?', 0));
    // The same news again changes nothing.
    say('messages.updated', {'conversation_id': 'c1', 'message': row});
    expect(seen(), hasLength(2));
  });

  test('away from the conversation it counts as unread', () async {
    data.messages.watch(null);
    say('messages.updated', {
      'conversation_id': 'c1',
      'message': _row(2, 'Hey', from: 'asha'),
    });
    expect(data.messages.chats(Role.brand).single.unread, 1);
  });

  test('a message that is not sent goes away', () async {
    data.messages.watch(null);
    final sent = data.messages.send(
      Role.brand,
      'c1',
      const ChatMessage('Lost', mine: true),
    );
    await _soon();
    rows.removeLast();
    answers.single.completeError(http.ClientException('gone'));
    await expectLater(sent, throwsA(anything));
    expect(seen(), ['Hi']);
  });
}
