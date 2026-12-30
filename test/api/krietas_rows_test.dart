import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/admin_numbers.dart';
import 'package:krietas/ui/core/theme/photos.dart';

void main() {
  test(
    'money of Krietas itself shows its logo, a person their photo',
    () async {
      Map<String, Object?> move(String user, String name) => {
        'id': 'm-$user',
        'user_id': user,
        'user_name': name,
        'direction': 'inbound',
        'transaction_type': 'earn_fund',
        'status': 'completed',
        'amount': 1000,
      };
      final data = ApiRepositories(
        ApiClient(
          Uri.parse('https://test.example/api/v1'),
          MemoryTokenStore((access: 'a', refresh: 'r')),
          client: MockClient((r) async {
            final path = r.url.path.replaceFirst('/api/v1', '');
            final brand = r.url.queryParameters['user_type'] == 'brand';
            final items = switch (path) {
              '/admin/users' when brand => [
                {'user_id': 'azania', 'logo_url': 'https://x.test/a.png'},
              ],
              // A brand that is called the same is not Krietas.
              '/admin/users' => [
                {'user_id': 'other', 'avatar_url': 'https://x.test/o.png'},
              ],
              '/admin/transactions' => [
                move('team', 'Krietas'),
                move('azania', 'Azania Foods'),
                move('other', 'Krietas'),
                move('gone', 'Closed'),
              ],
              _ => <Object>[],
            };
            return http.Response(
              jsonEncode({'items': items, 'has_more': false}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );
      final photos = {for (final m in await data.moves()) m.id: m.photo};
      expect(photos['m-team'], Photos.krietasMark);
      expect(photos['m-azania'], contains('a.png'));
      expect(photos['m-other'], contains('o.png'));
      expect(photos['m-gone'], isEmpty);
    },
  );

  test('the fee on Create and earn is part of platform earnings', () async {
    final now = DateTime.now().toUtc().toIso8601String();
    final data = ApiRepositories(
      ApiClient(
        Uri.parse('https://test.example/api/v1'),
        MemoryTokenStore((access: 'a', refresh: 'r')),
        client: MockClient((r) async {
          final path = r.url.path.replaceFirst('/api/v1', '');
          final Object body = switch (path) {
            '/admin/earn/campaigns' => {
              'items': [
                {
                  'id': 'c1',
                  'title': 'Talk about Krietas',
                  'stage': 'open',
                  'funded_at': now,
                  'total_paid': 110000,
                  'service_fee': 10000,
                  'brand': {'name': 'Krietas'},
                },
                {'id': 'c2', 'title': 'Not paid', 'service_fee': 0},
              ],
              'has_more': false,
            },
            '/admin/dashboard/metrics' ||
            '/platform/commission-rates' => <String, Object?>{},
            _ => {'items': <Object>[], 'has_more': false},
          };
          return http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );
    final n = await data.numbers();
    final month = n.earnings['This month']!;
    expect((month.total, month.parts[Fee.earn]), (10000, 10000));
    expect(n.latest.single.title, 'Talk about Krietas');
  });
}
