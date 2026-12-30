import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/mobile_money.dart';

/// Answers like the API, and keeps what the app asked.
class _Server {
  final asked = <(String, Map<String, dynamic>)>[];
  http.Response Function(String path)? answer;
  List<Map<String, dynamic>> deposits = [];

  late final data = ApiRepositories(
    ApiClient(
      Uri.parse('https://test.example/api/v1'),
      MemoryTokenStore((access: 'a', refresh: 'r')),
      client: MockClient((r) async {
        final path = r.url.path.replaceFirst('/api/v1', '');
        if (r.method == 'GET') {
          return _json(path == '/wallet' ? {'deposits': deposits} : {});
        }
        asked.add((
          path,
          r.body.isEmpty ? {} : jsonDecode(r.body) as Map<String, dynamic>,
        ));
        return answer!(path);
      }),
    ),
  );
}

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 20));

/// The app looks again after four seconds.
Future<void> _look(PhonePayment p) async {
  await Future<void>.delayed(const Duration(milliseconds: 4100));
  p.refresh();
  await _wait();
}

void main() {
  test('a deposit asks the phone once and is followed by its id', () async {
    final s = _Server()
      ..answer = (path) => path.endsWith('sync-status')
          ? _json({'id': 'd1', 'status': 'completed'})
          : _json({'id': 'd1', 'status': 'pending'}, 201);
    PhonePayment pay(int amount) => s.data.mobileMoney.deposit(
      Role.brand,
      amount,
      'M-Pesa',
      '+255 754 000 222',
    );
    final p = pay(50000);
    expect(p.amount, 50750);
    await _wait();
    expect(s.asked.single.$1, '/wallet/deposits');
    expect(s.asked.single.$2, {'phone': '0754000222', 'amount': 50000});
    expect(pay(50000), same(p));
    await _look(p);
    expect(s.asked.last.$1, '/wallet/deposits/d1/sync-status');
    expect(p.status, PaymentStatus.confirmed);
    // Money can be added again.
    expect(pay(50000), isNot(same(p)));
  });

  test('a deposit whose answer got lost is found again', () async {
    final s = _Server();
    s.answer = (path) => path == '/wallet/deposits'
        ? _json({'detail': 'Try later'}, 503)
        : _json({'id': 'd2', 'status': 'completed'});
    final p = s.data.mobileMoney.deposit(Role.admin, 50000, 'M-Pesa', '0754');
    await _wait();
    expect(p.status, PaymentStatus.pending);
    // An old one with the same amount is not this one.
    s.deposits = [
      {
        'id': 'old',
        'amount': 50000,
        'mine': true,
        'created_at': '2026-01-01T10:00:00Z',
      },
      {
        'id': 'd2',
        'amount': 50000,
        'mine': true,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
    ];
    s.data.api.forget();
    await _look(p);
    expect(s.asked.last.$1, '/wallet/deposits/d2/sync-status');
    expect(p.status, PaymentStatus.confirmed);
  });

  test('the wallet pays with the 2-step code and never by phone', () async {
    final s = _Server()..answer = (_) => _json({'status': 'completed'});
    final p = s.data.mobileMoney.badge(
      Role.brand,
      'M-Pesa',
      '0754',
      walletCode: '123456',
    );
    await _wait();
    expect(s.asked.single.$1, '/kyc/fee/initiate');
    expect(s.asked.single.$2, {'from_wallet': true, 'totp_code': '123456'});
    expect(p.network, 'Your wallet');
  });

  test(
    'a wallet payment that is refused says why and can be retried',
    () async {
      final s = _Server()
        ..answer = (_) => _json({'detail': 'A payment is still open.'}, 409);
      PhonePayment pay() => s.data.mobileMoney.badge(
        Role.brand,
        'M-Pesa',
        '0754',
        walletCode: '',
      );
      final p = pay();
      await _wait();
      expect(p.status, PaymentStatus.failed);
      expect(p.problem, contains('still open'));
      expect(pay(), isNot(same(p)));
    },
  );
}
