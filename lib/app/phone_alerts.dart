import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/push/push.dart';
import '../domain/repositories/repositories.dart';

/// Push notifications of the signed-in person on this phone.
class PhoneAlerts extends ChangeNotifier {
  PhoneAlerts(this._push, this._settings, AppData data)
    : _devices = data is PushDevices ? data as PushDevices : null {
    if (available) _late = _push.tokens.listen(_changed);
  }

  final Push _push;
  final SettingsRepository _settings;
  final PushDevices? _devices;
  StreamSubscription<String>? _late;

  /// Someone is signed in and wants notifications.
  bool _wanted = false;
  String? _saved;
  bool _gone = false;

  bool get available => _push.available && _devices != null;
  bool get on => _wanted;

  /// Someone is signed in: keep notifications as they left them. With [ask],
  /// the phone puts its question to someone who never answered it.
  Future<void> start({bool ask = false}) async {
    if (!available || _settings.pushOff) return;
    if (!await _push.allowed() && !(ask && await _push.ask())) return;
    await _register();
  }

  /// False when the phone doesn't allow notifications.
  Future<bool> turnOn() async {
    if (!available || !await _push.ask()) return false;
    await _settings.setPushOff(false);
    await _register();
    return true;
  }

  Future<void> turnOff() async {
    await _settings.setPushOff(true);
    await leave();
  }

  /// Before someone signs out, so the next person doesn't get their news.
  Future<void> leave() async {
    final token = _saved;
    _saved = null;
    _set(false);
    if (!available) return;
    if (token != null) {
      await _quietly(_devices!.dropPushDevice(token));
    }
    await _quietly(_push.forget());
  }

  Future<void> _register() async {
    _set(true);
    if (await _push.token() case final token?) await _changed(token);
  }

  Future<void> _changed(String token) async {
    if (!_wanted || _saved == token) return;
    if (await _quietly(_devices!.savePushDevice(token)) && _wanted) {
      _saved = token;
    }
  }

  /// Signing out must not wait for a slow connection.
  Future<bool> _quietly(Future<void> work) async {
    try {
      await work.timeout(const Duration(seconds: 4));
      return true;
    } on Exception {
      return false;
    }
  }

  void _set(bool on) {
    if (_wanted == on || _gone) return;
    _wanted = on;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _late?.cancel();
    super.dispose();
  }
}
