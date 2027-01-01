import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/admin.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/admin_repository.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/features/admin/views/admin_people_views.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers.dart';

const _path = '/admin/users/creator/ben';
const _account = '$_path/social-accounts/ig-second';

class _Server {
  final profile = <String, Object>{
    'user_id': 'ben',
    'name': 'Ben',
    'username': 'ben',
    'bio': 'Food',
    'followers': 34200,
  };
  // Two accounts on the same platform must keep distinct handles and IDs.
  final accounts = [
    {
      'id': 'ig-first',
      'platform': 'instagram',
      'username': 'first',
      'followers': 9400,
    },
    {
      'id': 'ig-second',
      'platform': 'instagram',
      'username': 'second',
      'followers': 24801,
    },
  ];
  final writes = <Map<String, Object?>>[];
  late final data = ApiRepositories(
    ApiClient(
      Uri.parse('https://fixture.invalid'),
      MemoryTokenStore(),
      client: MockClient((request) async {
        final path = request.url.path;
        final body = request.body.isEmpty
            ? null
            : jsonDecode(request.body) as Map<String, dynamic>;
        if (request.method != 'GET') {
          writes.add({
            'method': request.method,
            'path': path,
            'body': ?body,
            if (request.url.hasQuery) 'query': request.url.queryParameters,
          });
        }
        Object response = {};
        switch ((request.method, path)) {
          case ('GET', '/admin/lists/people/ben'):
            response = {'role': 'creator'};
          case ('GET', _path):
            response = profile;
          case ('GET', '$_path/activity'):
            response = {'summary': {}};
          case ('GET', '$_path/social-accounts'):
            response = {'accounts': accounts};
          case ('PATCH', '$_path/profile'):
            profile.addAll(body!.cast<String, Object>());
          case ('PATCH', _account):
            accounts.last.addAll(body!.cast<String, Object>());
          case ('POST', '$_account/resync'):
            accounts.last['followers'] = 25001;
          case ('DELETE', _account):
            accounts.last['status'] = 'disconnected';
          default:
            throw StateError('Unexpected request: ${request.method} $path');
        }
        return http.Response(
          jsonEncode(response),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
  );
}

Future<void> _openLive(Robot r, ApiRepositories data) async {
  final router = GoRouter(
    initialLocation: '/a/users/ben',
    routes: [
      GoRoute(
        path: '/a/users/:id',
        builder: (_, s) => UserView(s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, s) => EditUserView(s.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  r.t.view
    ..physicalSize = const Size(402, 874)
    ..devicePixelRatio = 1;
  addTearDown(r.t.view.reset);
  await r.t.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AppData>.value(value: data),
        Provider<AdminRepository>.value(value: data),
        Provider<DataChanges>.value(value: data),
      ],
      child: MaterialApp.router(
        theme: AppTheme.of(Brightness.light),
        routerConfig: router,
      ),
    ),
  );
  await r.settle();
}

Future<void> _editProfile(Robot r) async {
  await r.tap('More actions');
  await r.tap('Edit profile');
  expect(r.t.widgetList<Field>(find.byType(Field)).map((f) => f.label), [
    'Display name',
    'Username',
    'Bio',
  ]);
  r.misses('Only change followers if the sync keeps returning 0.');
  await r.type('Ben Updated');
  await r.type('ben.updated', field: 1);
  await r.type('New bio', field: 2);
  await r.tap('Save changes');
  r.sees('Ben Updated');
}

void _socialSheet(Robot r, String summary) {
  final sheet = find.byType(KSheet);
  expect(
    find.descendant(of: sheet, matching: find.textContaining(summary)),
    findsOneWidget,
  );
  expect(
    r.t
        .widgetList<Field>(
          find.descendant(of: sheet, matching: find.byType(Field)),
        )
        .map((f) => f.label),
    ['Username'],
  );
  for (final action in ['Save changes', 'Refresh now', 'Disconnect']) {
    expect(
      find.descendant(of: sheet, matching: find.text(action)),
      findsOneWidget,
    );
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'sample Admin saves profile and social username without changing follower counts',
    (t) async {
      final r = Robot(t), data = SampleRepositories(delay: Duration.zero);
      final original = (await data.user('ben'))!;
      await r.open(Role.admin, '/a/users/ben', data: data);
      await _editProfile(r);
      var saved = (await data.user('ben'))!;
      expect(
        (saved.username, saved.bio, saved.followers),
        ('ben.updated', 'New bio', original.followers),
      );
      await r.tap('Social');
      await r.tap('Instagram');
      _socialSheet(r, '@ben · 24.8K followers');
      await r.type('@bens.food');
      await r.tap('Save changes');
      r.sees('@bens.food · 24.8K followers');
      r.sees('@ben · 9.4K followers');
      await r.tap('Instagram');
      await r.tap('Refresh now');
      r.sees('@bens.food · 24.8K followers');
      await r.tap('Instagram');
      await r.tap('Disconnect');
      saved = (await data.user('ben'))!;
      expect(saved.socials.single.platform, Platform.tiktok);
      expect(saved.followers, original.followers);
      r.misses('Instagram');
      await r.close();
    },
  );

  testWidgets(
    'live Admin saves username only, refreshes provider count and disconnects the selected ID',
    (t) async {
      final r = Robot(t), server = _Server();
      await _openLive(r, server.data);
      await _editProfile(r);
      await r.tap('Social');
      await r.tap('@second · 24.8K followers');
      _socialSheet(r, '@second · 24.8K followers');
      expect(
        t.widget<EditableText>(find.byType(EditableText)).controller.text,
        'second',
      );
      await r.type('renamed');
      await r.tap('Save changes');
      await r.tap('@renamed · 24.8K followers');
      await r.tap('Refresh now');
      await r.tap('@renamed · 25K followers');
      _socialSheet(r, '@renamed · 25K followers');
      await r.tap('Disconnect');
      r.sees('@first · 9.4K followers');
      r.misses('@renamed · 25K followers');
      expect(server.writes, [
        {
          'method': 'PATCH',
          'path': '$_path/profile',
          'body': {
            'name': 'Ben Updated',
            'username': 'ben.updated',
            'bio': 'New bio',
          },
        },
        {
          'method': 'PATCH',
          'path': _account,
          'body': {'username': 'renamed'},
        },
        {
          'method': 'POST',
          'path': '$_account/resync',
          'query': {'wait': 'true'},
        },
        {'method': 'DELETE', 'path': _account},
      ]);
      await r.close();
    },
  );

  for (final live in [false, true]) {
    test(
      '${live ? 'live' : 'sample'} profile save ignores stale or manually supplied follower totals and accounts',
      () async {
        final server = _Server();
        final AdminRepository data = live
            ? server.data
            : SampleRepositories(delay: Duration.zero);
        final before = (await data.user('ben'))!;
        final social = before.socials.first;
        await data.saveUser(
          AdminUser(
            id: before.id,
            name: before.name,
            photo: before.photo,
            username: before.username,
            bio: 'Updated',
            followers: 999999,
            badge: before.badge,
            featured: before.featured,
            kyc: before.kyc,
            socials: [
              AdminSocialAccount(
                id: social.id,
                platform: social.platform,
                username: social.username,
                followerLabel: '999K followers',
              ),
            ],
          ),
        );
        final after = (await data.user('ben'))!;
        expect(after.bio, 'Updated');
        expect(after.followers, before.followers);
        expect(
          after.socials.map((a) => (a.id, a.followerLabel)),
          before.socials.map((a) => (a.id, a.followerLabel)),
        );
        if (live) {
          expect(server.writes, [
            {
              'method': 'PATCH',
              'path': '$_path/profile',
              'body': {'bio': 'Updated'},
            },
          ]);
        }
      },
    );
  }
}
