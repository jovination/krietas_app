import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/app/app.dart';
import 'package:krietas/app/phone_alerts.dart';
import 'package:krietas/app/web_links.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/data/passkeys/passkeys.dart';
import 'package:krietas/data/push/push.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/domain/use_cases/versions.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class _Data extends SampleRepositories implements AppVersions, PushDevices {
  _Data({this.store, this.passkeys = false}) : super(delay: Duration.zero);
  final String? store;
  final bool passkeys;
  final said = <String>[];

  @override
  Future<String?> updateFor(String version) async => store;
  @override
  Future<bool> passkeysReady() async => passkeys;
  @override
  Future<void> savePushDevice(String token) async => said.add('save $token');
  @override
  Future<void> dropPushDevice(String token) async => said.add('drop $token');
  @override
  Future<void> signOut() async => said.add('sign out');
  @override
  Future<SignInStep> checkCode(
    String email,
    String code, {
    String? name,
    String? invitation,
  }) {
    said.add('invited by $invitation');
    return super.checkCode(email, code, name: name);
  }
}

/// An account that is not part of the design.
class _Real extends _Data {
  _Real({super.passkeys});
  @override
  bool get isSample => false;
}

class _Push implements Push {
  bool phoneAllows = true, answer = true;
  int questions = 0;
  final taps = StreamController<String>.broadcast();
  final later = StreamController<String>.broadcast();
  int forgotten = 0;

  @override
  bool get available => true;
  @override
  Future<bool> allowed() async => phoneAllows;
  @override
  Future<bool> ask() async {
    questions++;
    return phoneAllows = answer;
  }

  @override
  Future<String?> token() async => 'phone-1';
  @override
  Stream<String> get tokens => later.stream;
  @override
  Future<void> forget() async => forgotten++;
  @override
  Stream<String> get opened => taps.stream;
  @override
  Future<String?> first() async => null;
}

class _Keys implements Passkeys {
  Map<String, Object?>? answer = {'id': 'k'};
  Map<String, Object?>? asked;
  @override
  Future<Map<String, Object?>?> use(Map<String, Object?> options) async {
    asked = options;
    return answer;
  }

  @override
  Future<Map<String, Object?>?> create(Map<String, Object?> options) =>
      use(options);
}

void main() {
  setUpAll(loadFonts);

  test('versions are compared by number', () {
    expect(isOlder('1.9.0', '1.10.0'), isTrue);
    expect(isOlder('1.2', '1.2.0'), isFalse);
    expect(isOlder('2.0.0', '1.9.9'), isFalse);
    expect(isOlder('1.0.0', ''), isFalse);
    expect(isOlder('1.0.0', 'next'), isFalse);
  });

  test('pages of the website open in the app', () {
    String? to(String path, [Role? role]) =>
        webLink(Uri.parse('https://krietas.com$path'), role);
    expect(to('/r/AbC123'), '/invited?code=AbC123');
    expect(to('/r/AbC123', Role.creator), '/');
    expect(to('/creator/campaigns/42', Role.creator), '/campaigns/42');
    expect(to('/creator/brands/7'), '/people/7');
    expect(to('/creator/earn/9'), '/welcome');
    expect(to('/creator/earn/9', Role.creator), '/c/earn/9');
    expect(to('/c/chats', Role.creator), isNull);
    expect(to('/login'), isNull);
  });

  test('push follows who is signed in', () async {
    final data = _Data(), push = _Push(), settings = MemorySettings(null);
    final alerts = PhoneAlerts(push, settings, data);
    await alerts.start();
    expect(alerts.on, isTrue);
    expect(data.said, ['save phone-1']);
    push.later.add('phone-2');
    await pumpEventQueue();
    await alerts.leave();
    expect(data.said, ['save phone-1', 'save phone-2', 'drop phone-2']);
    expect((alerts.on, push.forgotten), (false, 1));
    // An address that comes after signing out belongs to nobody.
    push.later.add('phone-3');
    await pumpEventQueue();
    expect(data.said, hasLength(3));

    await alerts.turnOff();
    await alerts.start();
    expect(alerts.on, isFalse);
    expect(await alerts.turnOn(), isTrue);
    push.answer = false;
    expect(await alerts.turnOn(), isFalse);
    alerts.dispose();
  });

  test('someone who never answered is asked, unless they said no', () async {
    final data = _Data(), push = _Push()..phoneAllows = false;
    final alerts = PhoneAlerts(push, MemorySettings(null), data);
    await alerts.start();
    expect(push.questions, 0);
    expect(data.said, isEmpty);
    await alerts.start(ask: true);
    expect(push.questions, 1);
    expect(data.said, ['save phone-1']);

    await alerts.turnOff();
    push.phoneAllows = false;
    await alerts.start(ask: true);
    expect((push.questions, alerts.on), (1, false));
    alerts.dispose();
  });

  Future<Uri?> open(
    WidgetTester t,
    _Data data, {
    Role? role = Role.creator,
    String start = '/c',
    Push push = const NoPush(),
    String version = '',
    Future<void> Function()? then,
  }) async {
    t.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Uri? opened;
    await t.pumpWidget(
      KrietasApp(
        settings: MemorySettings(role),
        repositories: data,
        start: start,
        push: push,
        version: version,
        openWebsite: (uri) async {
          opened = uri;
          return true;
        },
      ),
    );
    await Robot(t).settle();
    await then?.call();
    await Robot(t).settle();
    return opened;
  }

  testWidgets('opening the app while signed in registers the phone', (t) async {
    final data = _Data(), push = _Push()..phoneAllows = false;
    await open(t, data, push: push);
    expect(push.questions, 1);
    expect(data.said, ['save phone-1']);
  });

  testWidgets('a version that is too old only opens the store', (t) async {
    final opened = await open(
      t,
      _Data(store: 'https://store.test/krietas'),
      version: '1.0.0',
      then: () async {
        expect(find.text('New version'), findsOneWidget);
        await t.tap(find.text('Update Krietas'));
      },
    );
    expect('$opened', 'https://store.test/krietas');
    expect(find.text('New version'), findsOneWidget);
  });

  testWidgets('passkeys show once the server says this phone can', (t) async {
    await open(t, _Real(), start: '/c/settings/passkeys');
    expect(find.text('Add a passkey'), findsNothing);
    expect(find.text('Add passkeys on krietas.com.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, _Real(passkeys: true), start: '/c/settings/passkeys');
    expect(find.text('Add a passkey'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open(t, _Real(), role: null, start: '/login');
    expect(find.text('Use a passkey'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await open(t, _Real(passkeys: true), role: null, start: '/login');
    expect(find.text('Use a passkey'), findsOneWidget);
  });

  testWidgets('a tapped notification opens its page', (t) async {
    final push = _Push();
    await open(
      t,
      _Data(),
      push: push,
      then: () async => push.taps.add('/creator/settings/kyc'),
    );
    expect(find.textContaining('erif'), findsWidgets);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('an invitation goes along to the sign-up', (t) async {
    final data = _Data();
    await open(
      t,
      data,
      role: null,
      start: 'https://krietas.com/r/abc123',
      then: () async {
        expect(find.text('Alice invited you'), findsOneWidget);
        await t.tap(find.text('Join Krietas').last);
        await Robot(t).settle();
        await t.enterText(find.byType(TextFormField).first, 'Asha Juma');
        await t.enterText(find.byType(TextFormField).last, 'asha@test.dev');
        await t.pump();
        await t.tap(find.text('Continue'));
        await Robot(t).settle();
        await t.enterText(find.byType(TextField).first, '1234');
      },
    );
    expect(data.said, contains('invited by abc123'));
    await t.pump(const Duration(seconds: 31));
  });

  testWidgets('a blocked person can be let back in', (t) async {
    final data = _Data();
    final who = data
        .chats(Role.creator)
        .firstWhere((c) => c.person.photo != Photos.krietasMark);
    await open(
      t,
      data,
      start: '/c/chats/${who.id}',
      then: () async {
        await t.tap(find.bySemanticsLabel('More').first);
        await Robot(t).settle();
        await t.tap(find.text('Block'));
        await Robot(t).settle();
        await t.tap(find.text('Block').last);
        await Robot(t).settle();
        expect(find.text('You blocked ${who.person.name}'), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        await t.tap(find.text('Unblock'));
      },
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(await data.blocked(), isEmpty);
    await t.pump(const Duration(seconds: 5));
  });

  group('with the server', () {
    late List<(String, Object?)> sent;
    late ApiRepositories data;
    late _Keys keys;
    setUp(() {
      sent = [];
      keys = _Keys();
      data = ApiRepositories(
        ApiClient(
          Uri.parse('https://krietas.test/api/v1'),
          MemoryTokenStore(null),
          client: MockClient((r) async {
            final path = r.url.path.replaceFirst('/api/v1', '');
            sent.add((
              '${r.method} $path',
              r.body.isEmpty ? null : jsonDecode(r.body),
            ));
            final body = switch (path) {
              '/auth/passkeys/login/options' => {
                'ceremony': 'c1',
                'publicKey': {'challenge': 'x', 'rpId': 'krietas.com'},
              },
              '/auth/passkeys/login/verify' => {
                'access_token': 'a',
                'refresh_token': 'b',
              },
              '/me' => {
                'id': 'me',
                'role': 'brand',
                'onboarding_complete': true,
              },
              '/platform/app-version' => {
                'android': {
                  'minimum': '1.1.0',
                  'store_url': 'https://s.test',
                  'passkeys': true,
                },
                'ios': {'minimum': '1.1.0', 'store_url': ''},
              },
              '/referrals/invite/abc' => {'inviter': 'Asha'},
              _ => null,
            };
            return body == null
                ? http.Response('', 204)
                : http.Response(
                    jsonEncode(body),
                    200,
                    headers: {'content-type': 'application/json'},
                  );
          }),
        ),
      )..passkeys = keys;
    });

    test('a passkey signs in', () async {
      final step = await data.signInWithPasskey();
      expect(step, isA<SignedIn>().having((s) => s.role, 'role', Role.brand));
      expect(keys.asked, {'challenge': 'x', 'rpId': 'krietas.com'});
      expect(sent[1].$2, {
        'ceremony': 'c1',
        'credential': {'id': 'k'},
      });
    });

    test('changing your mind about a passkey changes nothing', () async {
      keys.answer = null;
      expect(await data.signInWithPasskey(), isNull);
      expect(sent, hasLength(1));
    });

    test('old versions, invitations and push', () async {
      expect(await data.updateFor('1.0.0'), 'https://s.test');
      expect(await data.updateFor('1.1.0'), isNull);
      expect(await data.passkeysReady(), isTrue);
      expect(await data.inviter('abc'), 'Asha');
      await data.savePushDevice('t');
      expect(sent.last.$1, 'PUT /me/push-devices');
      expect(sent.last.$2, {'token': 't', 'platform': 'android'});
    });
  });
}
