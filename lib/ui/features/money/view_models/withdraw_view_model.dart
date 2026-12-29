import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';

/// The amount being typed on the keypad.
class WithdrawViewModel extends ChangeNotifier {
  WithdrawViewModel(this._money, this.wallet)
    : amount = wallet.available < 200000 ? wallet.available : 200000;

  final MoneyRepository _money;
  final Wallet wallet;
  int amount;
  bool _typing = false;

  String? get problem => Withdrawals.problem(amount, wallet.available);

  void set(int v) {
    amount = v;
    _typing = false;
    notifyListeners();
  }

  void key(String k) {
    final now = _typing ? '$amount' : '0';
    if (k == '⌫') {
      final s = '$amount';
      amount = s.length < 2 ? 0 : int.parse(s.substring(0, s.length - 1));
    } else {
      final next = int.parse(now + k);
      if (next > 99999999) return;
      amount = next;
    }
    _typing = true;
    notifyListeners();
  }

  Future<MoneyMove> send([String code = '']) =>
      _money.withdraw(amount, twoStep: code);
}
