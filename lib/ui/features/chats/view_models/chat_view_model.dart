import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';

/// Reads the current conversation from the same local store as the inbox.
class ChatViewModel extends ChangeNotifier {
  ChatViewModel(this._chats, this.role, this.id) {
    if (_chats.chat(role, id) == null && !_chats.loaded) _wait;
    _changes = _chats.changes.listen((_) => notifyListeners());
    _chats
      ..watch(id)
      ..seen(role, id);
  }

  final ChatRepository _chats;
  final Role role;
  final String id;
  late final StreamSubscription<void> _changes;

  Chat? get chat => _chats.chat(role, id);
  List<ChatMessage> get messages => chat?.messages ?? const [];

  /// Whether the person may still come in.
  bool get loading => chat == null && !_waited;
  bool _waited = false;
  late final _wait = Timer(const Duration(seconds: 8), () {
    _waited = true;
    notifyListeners();
  });

  Future<void> send(ChatMessage message) => _chats.send(role, id, message);

  Future<void> like(int i) =>
      _put(i, messages[i].copyWith(liked: !messages[i].liked));

  Future<void> edit(int i, String text) =>
      _put(i, messages[i].copyWith(text: text, edited: true));

  Future<void> unsend(int i) =>
      _chats.update(role, id, [...messages]..removeAt(i));

  Future<void> _put(int i, ChatMessage m) =>
      _chats.update(role, id, [...messages]..[i] = m);

  @override
  void dispose() {
    _changes.cancel();
    _wait.cancel();
    _chats.watch(null);
    super.dispose();
  }
}
