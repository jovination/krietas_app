import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/domain/use_cases/log_text.dart';

void main() => test('the activity log reads like words', () {
  const id = '7cd0033a-f553-4bff-b355-972bc030998e';
  const texts = {
    'Mailbox received an email.': 'Email received',
    'Admin verified creator $id': 'Creator verified',
    'Admin unverified brand $id': 'Brand verification removed',
    'Admin deleted creator account $id': 'Creator account deleted',
    'New creator account registered: Asha K (asha@example.com)':
        'Asha K joined as a creator',
    'Snippe webhook: payment.failed (flow=kyc_fee, ref=SN179)':
        'Badge payment failed',
    'Snippe webhook: payout.completed (flow=creator_withdraw, ref=SN1)':
        'Withdrawal completed',
    'Withdrawal of TZS 5,000 paid (manual)':
        'Withdrawal of TZS 5,000 paid (manual)',
  };
  texts.forEach((from, to) => expect(plainLog(from), to));
});
