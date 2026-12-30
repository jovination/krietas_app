import 'dart:async';

import '../../domain/models/models.dart';
import '../../domain/repositories/repositories.dart';
import '../../ui/core/theme/photos.dart';
import '../uploads/upload.dart';
import 'api_brand.dart';
import 'api_json.dart';
import 'api_store.dart';
import 'live.dart';

/// Conversations. They have their own signal, so a new message does not make
/// every open page load again.
class ApiChats implements ChatRepository {
  ApiChats(this._store) {
    _changed = StreamController<void>.broadcast(
      onListen: () => _tick ??= Timer.periodic(_every, (_) => refresh()),
      onCancel: () {
        _tick?.cancel();
        _tick = null;
      },
    );
  }

  /// Open while the app is, also away from the chats.
  late final Live live = Live(
    _store.api,
    onEvent: (type, payload) {
      switch (type) {
        case 'presence.updated':
          final id = payload.str('user_id');
          _heard[id] = payload.flag('online');
          if (payload.flag('online') ? _online.add(id) : _online.remove(id)) {
            _tell();
          }
        case 'messages.updated':
          _arrived(payload);
        case 'conversations.updated':
          unawaited(refresh(again: true));
      }
    },
    onChange: () {
      _lookedAt = null;
      if (live.connected && loaded) {
        // Something may have been said while the line was broken.
        unawaited(refresh(again: true));
        if (_open case final id?) unawaited(_follow(id, again: true));
      }
      if (_changed.hasListener) unawaited(_whoIsOnline());
    },
  );

  /// Ids of the people who have Krietas open right now.
  final _online = <String>{};

  /// Who came or went since the last question, which its answer may not know.
  final _heard = <String, bool>{};
  DateTime? _lookedAt;
  String _lookedFor = '';

  /// Asks who is active. The open line tells what changes after that, so with
  /// it this is only a check now and then.
  Future<void> _whoIsOnline() async {
    final ids = {for (final c in _chats.values) c.person.id}.toList()..sort();
    if (ids.isEmpty) return;
    final at = _lookedAt, now = DateTime.now();
    if (at != null &&
        _lookedFor == '$ids' &&
        now.difference(at) < (live.connected ? _everyLive : _everyOnline)) {
      return;
    }
    _lookedAt = now;
    _lookedFor = '$ids';
    _heard.clear();
    _store.api.renew('/presence');
    var found = <String>{};
    try {
      final answer = await _store.api.map('/presence', {'user_ids': ids});
      found = answer.strings('online_user_ids').toSet();
    } on ApiException {
      _lookedAt = null;
    } on OfflineException {
      _lookedAt = null;
    }
    for (final MapEntry(key: id, value: here) in _heard.entries) {
      here ? found.add(id) : found.remove(id);
    }
    if (found.length == _online.length && _online.containsAll(found)) return;
    _online
      ..clear()
      ..addAll(found);
    _tell();
  }

  static const _everyOnline = Duration(seconds: 30);
  static const _everyLive = Duration(minutes: 1);
  static const _every = Duration(seconds: 15);
  static const _everyOpen = Duration(seconds: 4);
  static const _everyOpenLive = Duration(seconds: 20);

  final ApiStore _store;
  late final StreamController<void> _changed;
  Timer? _tick, _openTick;

  final _chats = <String, Chat>{};
  final _messages = <String, List<ChatMessage>>{};

  /// The messages as the API sent them, oldest first.
  final _rows = <String, List<Json>>{};

  /// Messages that came by the open line or were just sent. An older answer
  /// that is still on its way may not have them, so they are added to it.
  final _fresh = <String, Map<String, (Json, DateTime)>>{};
  static const _keepFresh = Duration(seconds: 30);

  /// Counts looks at a conversation, so an old answer never replaces a new one.
  int _looks = 0;
  final _shown = <String, int>{};
  String _me = '';

  /// The campaign of a conversation, by conversation.
  final _campaignIds = <String, String>{};
  final _campaigns = <String, Campaign>{};

  /// People without a conversation yet, by their own id.
  final _strangers = <String, Chat>{};

  /// Messages on their way, by conversation or person.
  final _sending = <String, List<_Outgoing>>{};

  /// The last message on its way in each conversation. The next one waits for
  /// it, so they arrive in the order they were written.
  final _line = <String, Future<void>>{};
  String? _open;
  String _seenList = '';
  DateTime? _asked;
  Future<void>? _loading;
  bool _loadAgain = false;

  @override
  bool loaded = false;

  @override
  Stream<void> get changes => _changed.stream;

  void _tell() {
    if (!_changed.isClosed) _changed.add(null);
  }

  void forget() {
    for (final all in [
      _chats,
      _messages,
      _rows,
      _fresh,
      _shown,
      _line,
      _strangers,
      _sending,
      _campaignIds,
      _campaigns,
    ]) {
      all.clear();
    }
    watch(null);
    loaded = false;
    _asked = null;
    _seenList = '';
    _online.clear();
    _lookedAt = null;
    _me = '';
  }

  // Reading -------------------------------------------------------------------

  @override
  List<Chat> chats(Role role) {
    final at = _asked;
    if (at == null || DateTime.now().difference(at) > _every) {
      unawaited(refresh());
    }
    return [for (final c in _chats.values) _whole(c)];
  }

  @override
  Chat? chat(Role role, String id) {
    final c =
        _chats[id] ??
        _chats.values.where((c) => c.person.id == id).firstOrNull ??
        _strangers[id];
    return c == null ? null : _whole(c);
  }

  Chat _whole(Chat c) => c.copyWith(
    messages: [...?_messages[c.id], ..._waiting(c.id)],
    campaign: _campaigns[_campaignIds[c.id]],
    online: _online.contains(c.person.id),
  );

  /// Messages on their way. One that is in the conversation already, because
  /// the server was quicker to show it than to answer, is left out.
  Iterable<ChatMessage> _waiting(String id) {
    final line = _sending[id];
    if (line == null || line.isEmpty) return const [];
    final mine = [
      for (final m in _rows[id] ?? const <Json>[])
        if (m.str('sender_id') == _me) m,
    ];
    return [
      for (final out in line)
        if (mine.indexWhere(out.isIn) case final at)
          if (at < 0)
            out.message
          else
            ...() {
              mine.removeAt(at);
              return const <ChatMessage>[];
            }(),
    ];
  }

  /// The open conversation shows its campaign. Without it the chat still works.
  Future<void> _readCampaign(String id) async {
    final campaign = _campaignIds[id];
    if (campaign == null || _campaigns.containsKey(campaign)) return;
    try {
      _campaigns[campaign] = await _store.campaign(campaign);
      _tell();
    } on ApiException {
      _campaignIds.remove(id);
    } on OfflineException {
      // The next look tries again.
    }
  }

  /// Looks for new conversations. Being offline only means nothing is new.
  /// With [again] it is known that something is new.
  Future<void> refresh({bool again = false}) {
    if (again) {
      _store.api.renew('/conversations');
      if (_loading != null) _loadAgain = true;
    }
    return _loading ??= _refresh();
  }

  Future<void> _refresh() async {
    _asked = DateTime.now();
    try {
      final rows = await _store.api.list('/conversations');
      final seen = '$rows';
      if (seen == _seenList && loaded) return unawaited(_whoIsOnline());
      final me = await _store.whoAmI();
      final mine = me.str('role');
      final all = await each(rows, (c) => _chat(c, mine));
      _chats
        ..clear()
        ..addEntries([
          for (final c in all)
            // An empty conversation shows once something was said.
            if (c.last.isNotEmpty || c.id == _open) MapEntry(c.id, c),
        ]);
      _seenList = seen;
      loaded = true;
      _tell();
      unawaited(_whoIsOnline());
    } on ApiException {
      _failed();
    } on OfflineException {
      _failed();
    } finally {
      _loading = null;
      if (_loadAgain) {
        _loadAgain = false;
        unawaited(refresh(again: true));
      }
    }
  }

  void _failed() {
    if (loaded) return;
    loaded = true;
    _tell();
  }

  Future<Chat> _chat(Json c, String mine) async {
    final brand = c.text('brand_id'), creator = c.text('creator_id');
    final Person person;
    if (mine != 'admin' && c.text('admin_id') != null) {
      person = Person(
        id: c.str('admin_id'),
        name: c.str('admin_name', 'Krietas team'),
        handle: 'Krietas team',
        photo: Photos.krietasMark,
        verified: true,
        isBrand: true,
      );
    } else if (mine == 'brand' || (mine == 'admin' && creator != null)) {
      person = await _store.creator(
        creator!,
        name: c.str('creator_name', 'Creator'),
      );
    } else {
      person = await _store.brand(
        brand ?? '',
        name: c.str('brand_name', 'Brand'),
      );
    }
    final about = c.str('campaign_title');
    if (c.text('campaign_id') case final campaign?) {
      _campaignIds[c.str('id')] = campaign;
    }
    return Chat(
      id: c.str('id'),
      person: person,
      last: fileWords(c.str('last_message_preview')),
      when: chatTime(c.time('last_message_at')),
      unread: c.count('unread_for_$mine'),
      about: about.isEmpty
          ? (person.isBrand ? person.handle : person.about)
          : about,
      campaignTitle: about,
      blocked: c.flag('blocked'),
      messages: const [],
    );
  }

  @override
  void watch(String? id) {
    _open = id;
    _openTick?.cancel();
    _openTick = null;
    if (id == null) return;
    unawaited(_follow(id));
    var last = DateTime.now();
    _openTick = Timer.periodic(_everyOpen, (_) {
      // New messages come by the open line. This is only a check then.
      final now = DateTime.now();
      if (live.connected && now.difference(last) < _everyOpenLive) return;
      last = now;
      unawaited(_follow(id));
    });
  }

  Future<void> _follow(String id, {bool again = false}) async {
    try {
      if (chat(Role.creator, id) == null) {
        await refresh();
        if (chat(Role.creator, id) == null) await _meet(id);
      }
      final c = chat(Role.creator, id);
      if (c == null || _strangers.containsKey(c.id)) return;
      if (again) _store.api.renew('/conversations/${c.id}/messages');
      await _read(c.id);
    } on ApiException {
      // The next round may work.
    } on OfflineException {
      // The next round may work.
    }
  }

  /// Someone this person never wrote to. The conversation starts with the
  /// first message.
  Future<void> _meet(String id) async {
    final mine = (await _store.whoAmI()).str('role');
    final person = switch (mine) {
      'creator' => await _store.brand(id, name: ''),
      'brand' => await _store.creator(id, name: ''),
      _ => await _customer(id),
    };
    if (person.name.isEmpty) return;
    _strangers[id] = Chat(
      id: id,
      person: person,
      last: '',
      when: '',
      messages: const [],
    );
    _tell();
  }

  Future<Person> _customer(String id) async {
    final c = await _store.creator(id, name: '');
    if (c.name.isNotEmpty) return c;
    _store.forgetPeople();
    return _store.brand(id, name: '');
  }

  Future<void> _read(String id) async {
    unawaited(_readCampaign(id));
    final look = ++_looks;
    final body = await _store.api.map('/conversations/$id/messages', {
      'limit': 100,
    });
    _me = await _store.myId;
    if (look < (_shown[id] ?? 0)) return;
    _shown[id] = look;
    _lay(id, body.rows('items'));
    if (_chats[id]?.unread case final n? when n > 0 && _isOpen(id)) {
      await seen(Role.creator, id);
    }
  }

  bool _isOpen(String id) =>
      _open != null && (_open == id || _open == _chats[id]?.person.id);

  /// Shows the API's answer, with what is newer than it.
  void _lay(String id, List<Json> rows) {
    final known = {for (final m in rows) m.str('id')};
    final now = DateTime.now();
    final fresh = _fresh[id] ?? {};
    fresh.removeWhere(
      (m, x) => known.contains(m) || now.difference(x.$2) > _keepFresh,
    );
    _place(id, [...rows, for (final x in fresh.values) x.$1]);
  }

  void _place(String id, List<Json> rows) {
    _rows[id] = rows
      ..sort((a, b) => a.str('sent_at').compareTo(b.str('sent_at')));
    final before = _messages[id];
    final after = [for (final m in _rows[id]!) ..._bubbles(m, _me)];
    _messages[id] = after;
    if (before == null || !_same(before, after)) _tell();
  }

  /// Adds one message without asking for the whole conversation.
  void _add(String id, Json message) {
    final key = message.str('id');
    (_fresh[id] ??= {})[key] = (message, DateTime.now());
    // Not opened yet: opening it reads all of it.
    if (_rows[id] case final rows?) {
      _place(id, [
        for (final m in rows)
          if (m.str('id') != key) m,
        message,
      ]);
    }
    final c = _chats[id];
    if (c == null) return;
    // The newest conversation is on top.
    _chats.remove(id);
    final others = {..._chats};
    final names = [
      for (final f in message.rows('attachments')) f.str('file_name'),
    ];
    _chats
      ..clear()
      ..[id] = c.copyWith(
        last: message.str('body').isNotEmpty
            ? message.str('body')
            : names.isNotEmpty
            ? fileWords('Attachment: ${names.first}')
            : c.last,
        when: chatTime(message.time('sent_at')),
        unread: message.str('sender_id') == _me || _isOpen(id)
            ? c.unread
            : c.unread + 1,
      )
      ..addAll(others);
    _tell();
  }

  /// The open line says that something changed in a conversation.
  void _arrived(Json payload) {
    final id = payload.str('conversation_id');
    if (payload.child('message') case final message? when _me.isNotEmpty) {
      final known =
          _fresh[id]?.containsKey(message.str('id')) == true ||
          (_rows[id] ?? const []).any((m) => m.str('id') == message.str('id'));
      if (!known) _add(id, message);
      if (_isOpen(id) && message.str('sender_id') != _me) {
        unawaited(_markRead(id));
      }
      return;
    }
    // Edited or unsent, or from before messages came along.
    if (_isOpen(id)) unawaited(_follow(id, again: true));
  }

  static bool _same(List<ChatMessage> a, List<ChatMessage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].text != b[i].text ||
          a[i].edited != b[i].edited ||
          a[i].removed != b[i].removed) {
        return false;
      }
    }
    return true;
  }

  /// One message of the API can hold words, files and a campaign. Each gets
  /// its own bubble.
  List<ChatMessage> _bubbles(Json m, String me) {
    final id = m.str('id'), mine = m.str('sender_id') == me;
    final day = dayTitle(m.time('sent_at'));
    if (m['deleted_at'] != null) {
      return [
        ChatMessage('Message removed', mine: mine, day: day, removed: true),
      ];
    }
    final shared = m.child('shared_campaign');
    return [
      if (shared != null)
        ChatMessage(
          '',
          id: id,
          mine: mine,
          day: day,
          campaign: _store.campaignFrom({
            ...shared,
            'budget_min': shared['budget_min'] ?? 0,
          }),
          campaignRoute: '/c/campaigns/${shared.str('id')}',
        ),
      for (final f in m.rows('attachments'))
        if (f.text('url') case final url?)
          isPicture(f.str('file_name')) ||
                  f.str('content_type').startsWith('image/')
              ? ChatMessage(
                  '',
                  id: id,
                  mine: mine,
                  day: day,
                  photo: _store.api.link(url),
                )
              : ChatMessage(
                  f.str('file_name'),
                  id: id,
                  mine: mine,
                  day: day,
                  file: _store.api.link(url),
                ),
      if (m.str('body').isNotEmpty)
        ChatMessage(
          m.str('body'),
          id: id,
          mine: mine,
          day: day,
          edited: m['edited_at'] != null,
        ),
    ];
  }

  // Writing -------------------------------------------------------------------

  @override
  Future<void> send(Role role, String id, ChatMessage message) async {
    final c = chat(role, id);
    if (c == null) return;
    final line = _sending.putIfAbsent(c.id, () => []);
    final out = _Outgoing(message, _rows[c.id]?.lastOrNull?.str('sent_at'));
    line.add(out);
    _tell();
    final before = _line[c.id];
    final done = Completer<void>();
    _line[c.id] = done.future;
    try {
      await before;
      await _store.attempt(() async {
        final file = message.file ?? message.photo;
        final attachment = file == null
            ? null
            : {
                'object_key': await _store.sendFile(file, 'messages'),
                'file_name': attachmentName(file),
                'content_type': ApiStore.typeOf(attachmentName(file)),
              };
        var to = c.id;
        if (_strangers.containsKey(c.id)) {
          final made = await _store.api.post('/conversations', {
            'participant_id': c.id,
          });
          to = Json.from(made as Map).str('id');
          _open = _open == null ? null : to;
        }
        final sent = await _store.api.write(
          'POST',
          '/conversations/$to/messages',
          headers: {'Idempotency-Key': uuid()},
          body: {
            'body': file == null ? message.text : '',
            if (attachment != null) 'attachments': [attachment],
          },
        );
        if (_me.isEmpty) _me = await _store.myId;
        // The sent message takes the place of the one on its way at once.
        line.remove(out);
        if (sent is Map) _add(to, Json.from(sent));
        _seenList = '';
        if (_strangers.containsKey(c.id)) {
          await refresh(again: true);
          await _read(to);
          _strangers.remove(c.id);
        } else {
          unawaited(refresh(again: true));
        }
      });
    } finally {
      done.complete();
      line.remove(out);
      _tell();
    }
  }

  @override
  Future<void> seen(Role role, String id) async {
    final c = chat(role, id);
    if (c == null || c.unread == 0 || !_chats.containsKey(c.id)) return;
    _chats[c.id] = c.seen();
    _tell();
    await _markRead(c.id);
  }

  Future<void> _markRead(String id) async {
    try {
      await _store.api.post('/conversations/$id/read');
      // The badge on the home page counts these.
      _store.changed();
    } on ApiException {
      // Stays unread on the server, so it shows again.
    } on OfflineException {
      // Stays unread on the server, so it shows again.
    }
  }

  /// Compares with what is known and sends only the edited or removed ones.
  @override
  Future<void> update(Role role, String id, List<ChatMessage> messages) =>
      _store.attempt(() async {
        final c = chat(role, id);
        if (c == null) return;
        int count(List<ChatMessage> all, String id) =>
            all.where((m) => m.id == id).length;
        final path = '/conversations/${c.id}/messages';
        for (final old in c.messages) {
          if (old.id.isEmpty || !old.mine) continue;
          if (count(messages, old.id) < count(c.messages, old.id)) {
            await _store.api.delete('$path/${old.id}');
            break;
          }
          final now = messages
              .where((m) => m.id == old.id && m.edited && m.text != old.text)
              .firstOrNull;
          if (now != null && old.file == null && old.photo == null) {
            await _store.api.patch('$path/${old.id}', {'body': now.text});
            break;
          }
        }
        await _read(c.id);
        _seenList = '';
        await refresh();
      });
}

/// A message that is not confirmed by the server yet.
class _Outgoing {
  _Outgoing(this.message, this._after);

  final ChatMessage message;

  /// When the newest message before it was sent, by the server's clock.
  final String? _after;

  /// Whether [row] is this message, seen before the server's answer came.
  bool isIn(Json row) {
    if (row.str('sent_at').compareTo(_after ?? '') <= 0) return false;
    final file = message.file ?? message.photo;
    return file == null
        ? row.str('body') == message.text.trim()
        : row
              .rows('attachments')
              .any((f) => f.str('file_name') == attachmentName(file));
  }
}
