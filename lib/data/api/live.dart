import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'api_client.dart';
import 'api_json.dart';

/// The open line to Krietas. While it is there, the people someone chats with
/// see them as active, and the app hears at once who comes and goes.
class Live {
  Live(this._api, {required this.onEvent, required this.onChange});

  final ApiClient _api;

  /// Something happened, such as "presence.updated".
  final void Function(String type, Json payload) onEvent;

  /// The line opened or broke.
  final void Function() onChange;

  /// The server forgets someone after 90 seconds of silence.
  static const _ping = Duration(seconds: 25);

  /// Waiting before the first new try. Tests make it shorter.
  static Duration pause = const Duration(milliseconds: 1500);

  bool _wanted = false, _opening = false;
  WebSocket? _line;
  Timer? _beat, _again;
  int _tries = 0;

  bool get connected => _line != null;

  void want(bool wanted) {
    if (_wanted == wanted) return;
    _wanted = wanted;
    _tries = 0;
    if (wanted) {
      unawaited(_open());
    } else {
      _again?.cancel();
      unawaited(_line?.close());
      _ended();
    }
  }

  Future<void> _open() async {
    if (!_wanted || _opening || connected) return;
    _opening = true;
    WebSocket? line;
    try {
      final access = await _api.access();
      if (access != null) {
        line = await WebSocket.connect(
          '${_api.base.replace(scheme: _api.base.scheme == 'https' ? 'wss' : 'ws', path: '${_api.base.path}/ws')}',
          // Not in the address, which servers write down.
          headers: {'Authorization': 'Bearer $access'},
        ).timeout(const Duration(seconds: 15));
      }
    } on Object {
      // Offline, or the server is busy. The next try comes by itself.
    } finally {
      _opening = false;
    }
    if (line == null) return _retry();
    if (!_wanted) return unawaited(line.close());
    final open = _line = line;
    open.listen(
      (said) {
        if (open == _line) _hear(said);
      },
      onError: (Object _) {},
      onDone: () {
        if (open != _line) return;
        _ended();
        _retry();
      },
      cancelOnError: false,
    );
    _beat = Timer.periodic(_ping, (_) => open.add('{"type":"ping"}'));
    onChange();
  }

  void _hear(Object? said) {
    if (said is! String) return;
    final Object? message;
    try {
      message = jsonDecode(said);
    } on FormatException {
      return;
    }
    // The line really works, so a later break is tried again quickly.
    _tries = 0;
    if (message is! Map || message['type'] is! String) return;
    final payload = message['payload'];
    onEvent(
      message['type'] as String,
      payload is Map ? Json.from(payload) : Json(),
    );
  }

  void _ended() {
    _beat?.cancel();
    if (_line == null) return;
    _line = null;
    onChange();
  }

  void _retry() {
    if (!_wanted) return;
    _again?.cancel();
    final wait = pause * (1 << min(_tries++, 5));
    _again = Timer(
      wait > const Duration(seconds: 30) ? const Duration(seconds: 30) : wait,
      () => unawaited(_open()),
    );
  }
}
