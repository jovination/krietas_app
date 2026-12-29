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
      if (type != 'presence.updated') return;
      final id = payload.str('user_id');
      if (payload.flag('online') ? _online.add(id) : _online.remove(id)) {
        _tell();
      }
    },
    onChange: () {
      _lookedAt = null;
      if (_changed.hasListener) unawaited(_whoIsOnline());
    },
  );

  /// Ids of the people who have Krietas open right now.
  final _online = <String>{};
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
    var found = <String>{};
    try {
      final answer = await _store.api.map('/presence', {'user_ids': ids});
      found = answer.strings('online_user_ids').toSet();
    } on ApiException {
      _lookedAt = null;
    } on OfflineException {
      _lookedAt = null;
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

  final ApiStore _store;
  late final StreamController<void> _changed;
  Timer? _tick, _openTick;

  final _chats = <String, Chat>{};
  final _messages = <String, List<ChatMessage>>{};

  /// The campaign of a conversation, by conversation.
  final _campaignIds = <String, String>{};
  final _campaigns = <String, Campaign>{};

  /// People without a conversation yet, by their own id.
  final _strangers = <String, Chat>{};

  /// Messages on their way, by conversation or person.
  final _sending = <String, List<ChatMessage>>{};
  String? _open;
  String _seenList = '';
  DateTime? _asked;
  Future<void>? _loading;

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
    messages: [...?_messages[c.id], ...?_sending[c.id]],
    campaign: _campaigns[_campaignIds[c.id]],
    online: _online.contains(c.person.id),
  );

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
  Future<void> refresh() => _loading ??= () async {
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
    }
  }();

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
    _openTick = Timer.periodic(_everyOpen, (_) => unawaited(_follow(id)));
  }

  Future<void> _follow(String id) async {
    try {
      if (chat(Role.creator, id) == null) {
        await refresh();
        if (chat(Role.creator, id) == null) await _meet(id);
      }
      final c = chat(Role.creator, id);
      if (c == null || _strangers.containsKey(c.id)) return;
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
    final body = await _store.api.map('/conversations/$id/messages', {
      'limit': 100,
    });
    final me = await _store.myId;
    final rows = body.rows('items')
      ..sort((a, b) => a.str('sent_at').compareTo(b.str('sent_at')));
    final before = _messages[id];
    final now = [for (final m in rows) ..._bubbles(m, me)];
    _messages[id] = now;
    if (before == null || !_same(before, now)) _tell();
    if (_chats[id]?.unread case final n? when n > 0 && _open != null) {
      await seen(Role.creator, id);
    }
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
    line.add(message);
    _tell();
    try {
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
        await _store.api.write(
          'POST',
          '/conversations/$to/messages',
          headers: {'Idempotency-Key': uuid()},
          body: {
            'body': file == null ? message.text : '',
            if (attachment != null) 'attachments': [attachment],
          },
        );
        await _read(to);
        _seenList = '';
        await refresh();
        _strangers.remove(c.id);
      });
    } finally {
      line.remove(message);
      _tell();
    }
  }

  @override
  Future<void> seen(Role role, String id) async {
    final c = chat(role, id);
    if (c == null || c.unread == 0 || !_chats.containsKey(c.id)) return;
    _chats[c.id] = c.seen();
    _tell();
    try {
      await _store.api.post('/conversations/${c.id}/read');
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
