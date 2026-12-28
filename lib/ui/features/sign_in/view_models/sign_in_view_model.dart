import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../domain/repositories/repositories.dart';

/// Email first, then a 4-digit code. Shared by sign up and log in.
class SignInViewModel extends ChangeNotifier {
  SignInViewModel(this._auth);

  final AuthRepository _auth;

  String name = '';
  String email = '';
  String code = '';
  bool busy = false;
  bool codeSent = false;
  bool wrongCode = false;
  int resendIn = 0;
  Timer? _timer;

  bool get validEmail => RegExp(r'^\S+@\S+\.\S{2,}$').hasMatch(email.trim());
  bool canSend({required bool needsName}) =>
      validEmail && (!needsName || name.trim().length > 1);

  void setName(String v) => _set(() => name = v);
  void setEmail(String v) => _set(() => email = v);
  void setCode(String v) => _set(() {
    code = v;
    wrongCode = false;
  });

  void changeEmail() => _set(() {
    codeSent = false;
    code = '';
    wrongCode = false;
  });

  Future<void> send() async {
    _set(() => busy = true);
    await _auth.sendCode(email.trim());
    _set(() {
      busy = false;
      codeSent = true;
      code = '';
      resendIn = 30;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      _set(() => resendIn--);
      if (resendIn <= 0) t.cancel();
    });
  }

  Future<bool> check() async {
    _set(() => busy = true);
    final ok = await _auth.checkCode(email.trim(), code);
    _set(() {
      busy = false;
      wrongCode = !ok;
    });
    return ok;
  }

  bool _gone = false;

  void _set(VoidCallback f) {
    if (_gone) return;
    f();
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _timer?.cancel();
    super.dispose();
  }
}
