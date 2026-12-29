import 'package:flutter/foundation.dart';

/// The amount being typed on the keypad.
class WithdrawViewModel extends ChangeNotifier {
  WithdrawViewModel(int available)
    : amount = available < 200000 ? available : 200000;

  int amount;
  bool _typing = false;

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
}
