import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';

/// The order of the creator's home for these campaigns.
Future<List<Object>> _order(List<String> campaigns) async {
  final data = ApiRepositories(
    ApiClient(
      Uri.parse('https://api.example.test/api/v1'),
      MemoryTokenStore((access: 'a', refresh: 'r')),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'campaigns': [
              for (final id in campaigns) {'id': id, 'title': id},
            ],
            'earn': [
              {'id': 'e'},
            ],
          }),
          200,
        ),
      ),
    ),
  );
  return [
    for (final item in (await data.creatorHome()).feed)
      switch (item) {
        CampaignItem(:final campaign) => campaign.id,
        SectionItem(:final section) => section,
      },
  ];
}

void main() {
  test('a campaign stays above Create and earn', () async {
    expect(await _order(['one']), [
      'one',
      HomeSection.earn,
      HomeSection.tips,
      HomeSection.share,
    ]);
    expect((await _order(['one', 'two'])).take(3), [
      'one',
      HomeSection.earn,
      'two',
    ]);
  });

  test('without campaigns Create and earn is first', () async {
    expect((await _order([])).first, HomeSection.earn);
  });
}
