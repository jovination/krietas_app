import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/theme/photos.dart';

void main() {
  test('a notification shows the person, brand or Krietas behind it', () async {
    Map<String, Object?> notice(String title, String? kind, String? url) => {
      'id': title,
      'type': 'message',
      'title': title,
      'description': '',
      'read': false,
      'image_kind': ?kind,
      'image_url': url,
    };
    final data = ApiRepositories(
      ApiClient(
        Uri.parse('https://test.example/api/v1'),
        MemoryTokenStore((access: 'a', refresh: 'r')),
        client: MockClient(
          (r) async => http.Response(
            jsonEncode([
              notice('person', 'person', 'https://x.test/face.png'),
              notice('brand', 'brand', 'https://x.test/logo.png'),
              notice('nobody', 'person', null),
              notice('campaign', 'campaign', 'https://x.test/cover.png'),
              notice('plain campaign', 'campaign', null),
              notice('krietas', 'krietas', null),
              notice('old server', null, null),
            ]),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      ),
    );
    final all = {for (final n in await data.notices(Role.creator)) n.title: n};
    (NoticeFace, String) look(String title) =>
        (all[title]!.face, all[title]!.photo);
    expect(look('person'), (NoticeFace.round, 'https://x.test/face.png'));
    expect(look('brand'), (NoticeFace.round, 'https://x.test/logo.png'));
    // The person's own sign stands here, never the logo of Krietas.
    expect(look('nobody'), (NoticeFace.round, ''));
    expect(look('campaign'), (NoticeFace.square, 'https://x.test/cover.png'));
    for (final title in ['plain campaign', 'krietas', 'old server']) {
      expect(look(title), (NoticeFace.square, Photos.krietasMark));
    }
  });
}
