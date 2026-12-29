import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../domain/repositories/repositories.dart';
import '../../../core/answers.dart';

/// Email first, then a 4-digit code. Shared by sign up and log in.
class SignInViewModel extends ChangeNotifier {
  SignInViewModel(this._auth, {this.isNew = false, this.invitation});

  /// Code of the invitation link that brought a new person.
  final String? invitation;

  /// A new account sends its name along.
  final bool isNew;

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
    if (!await worked(_auth.sendCode(email.trim(), name: _name))) {
      return _set(() => busy = false);
    }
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

  String? get _name => isNew ? name.trim() : null;

  /// Null when the code could not be checked.
  Future<SignInStep?> check() async {
    if (busy) return null;
    _set(() => busy = true);
    SignInStep? step;
    await worked(() async {
      step = await _auth.checkCode(
        email.trim(),
        code,
        name: _name,
        invitation: invitation,
      );
    }());
    _set(() {
      busy = false;
      wrongCode = step is WrongCode;
    });
    return step;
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
