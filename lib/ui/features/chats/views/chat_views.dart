import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../setup/views/pickers.dart';
import '../../work/views/work_views.dart';
import '../view_models/chat_view_model.dart';

String _home(Role role) => switch (role) {
  Role.creator => '/c',
  Role.brand => '/b',
  Role.admin => '/a',
};

class _ChatList extends StatelessWidget {
  const _ChatList(this.role, this.builder);

  final Role role;
  final Widget Function(BuildContext, List<Chat>) builder;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<ChatRepository>();
    return StreamBuilder<void>(
      stream: repo.changes,
      builder: (context, _) => builder(context, repo.chats(role)),
    );
  }
}

class ChatsView extends StatefulWidget {
  const ChatsView(this.role, {super.key});

  final Role role;

  @override
  State<ChatsView> createState() => _ChatsViewState();
}

class _ChatsViewState extends State<ChatsView> {
  String _show = 'All', _query = '';

  @override
  Widget build(BuildContext context) {
    final home = _home(widget.role);
    return TabPage(
      role: widget.role,
      index: 0,
      child: _ChatList(widget.role, (context, all) {
        final list = all
            .where((c) => _show == 'All' || c.unread > 0)
            .where(
              (c) => '${c.person.name} ${c.topicTitle}'.toLowerCase().contains(
                _query.toLowerCase(),
              ),
            )
            .toList();
        return KPage(
          glow: true,
          bottomSpace: Room.bar,
          top: HomeBar(widget.role),
          onRefresh: () async =>
              context.read<ChatRepository>().chats(widget.role),
          children: [
            KText('Chats', h(32)),
            SearchField(
              'Search conversations',
              onChanged: (v) => setState(() => _query = v),
              button: KIcons.edit2,
              buttonLabel: 'New message',
              onButton: () => context.push('$home/new-message'),
            ),
            ChipRow(
              items: const ['All', 'Unread'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (all.isEmpty && !context.read<ChatRepository>().loaded)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Spinner(),
                ),
              )
            else if (all.isEmpty)
              const EmptyState(
                photos: [Photos.alice, Photos.jack, Photos.joyce],
                title: 'Say hello',
                sub: 'Every good project starts with a hello.',
              )
            else if (list.isEmpty)
              KCard(padding: const EdgeInsets.symmetric(vertical: 44), [
                Center(
                  child: KText(
                    _query.isEmpty
                        ? 'You’re up to date'
                        : 'No chat with that name',
                    b(16),
                  ),
                ),
              ])
            else
              KCard(gap: 18, padding: const EdgeInsets.all(18), [
                MoreList(gap: 18, [
                  for (final c in list) _row(context, c, '$home/chats/${c.id}'),
                ]),
              ]),
          ],
        );
      }),
    );
  }

  Widget _row(BuildContext context, Chat c, String route) => Tap(
    label: [c.person.name, if (c.online) 'active now', c.last].join(', '),
    onTap: () => context.push(route),
    child: Row(
      spacing: 12,
      children: [
        FacePhoto(c.person.photo, 56, online: c.online),
        Expanded(
          child: VStack(2, align: CrossAxisAlignment.start, [
            Row(
              spacing: 4,
              children: [
                Flexible(child: KText(c.person.name, b(16), max: 1)),
                if (c.person.verified)
                  const KIcon(
                    KIcons.verifiedFill,
                    size: 18,
                    color: Brand.green,
                  ),
              ],
            ),
            if (c.topicTitle.isNotEmpty)
              KText(c.topicTitle, m(12), color: context.k.tintText, max: 1),
            KText(
              c.last,
              c.unread > 0 ? m(14) : r(14),
              color: c.unread > 0 ? null : context.k.muted,
              max: 1,
            ),
          ]),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 6,
          children: [
            KText(c.when, r(12), color: context.k.muted),
            if (c.unread > 0 && !Skeleton.of(context))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Brand.green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: KText('${c.unread}', b(12), color: Colors.black),
              ),
          ],
        ),
      ],
    ),
  );
}

class NewMessageView extends StatefulWidget {
  const NewMessageView(this.role, {super.key});

  final Role role;

  @override
  State<NewMessageView> createState() => _NewMessageViewState();
}

class _NewMessageViewState extends State<NewMessageView> {
  String _query = '';

  /// People this account never wrote to.
  List<Person> _people = const [];

  @override
  void initState() {
    super.initState();
    _meet();
  }

  Future<void> _meet() async {
    try {
      final people = await context.read<FeedRepository>().people();
      if (mounted) setState(() => _people = people);
    } on Exception {
      // The chats themselves still show.
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = _home(widget.role);
    final sample = isSample(context);
    return _ChatList(widget.role, (context, recent) {
      void open(Chat c) => context.push('$home/chats/${c.id}');
      final known = {for (final c in recent) c.person.id};
      final all = [
        ...recent,
        if (!sample)
          for (final p in _people)
            if (known.add(p.id))
              Chat(
                id: p.id,
                person: p,
                last: '',
                when: '',
                about: p.isBrand ? p.handle : p.about,
                messages: const [],
              ),
      ];
      final list = all
          .where(
            (c) => c.person.name.toLowerCase().contains(_query.toLowerCase()),
          )
          .toList();
      return KPage(
        title: 'New message',
        children: [
          SearchField(
            'Search people',
            onChanged: (v) => setState(() => _query = v),
          ),
          if (_query.isEmpty && recent.isNotEmpty) ...[
            KText('Recent', b(16)),
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: recent.length,
                separatorBuilder: (_, _) => const Gap(14),
                itemBuilder: (context, i) => Tap(
                  label: 'Message ${recent[i].person.name}',
                  onTap: () => open(recent[i]),
                  child: SizedBox(
                    width: 74,
                    child: Column(
                      spacing: 6,
                      children: [
                        FacePhoto(
                          recent[i].person.photo,
                          74,
                          online: recent[i].online,
                          edge: context.k.page,
                        ),
                        KText(
                          recent[i].person.name.split(' ').first,
                          b(12),
                          max: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (list.isEmpty)
            KText('No one with that name yet.', r(14), color: context.k.muted)
          else
            RowsCard(lines: false, [
              for (final c in list.take(40))
                LinkRow(
                  c.person.name,
                  sub: c.about,
                  photo: c.person.photo,
                  verified: c.person.verified,
                  online: c.online,
                  size: 50,
                  onTap: () => open(c),
                  trailing: const IconDot(
                    KIcons.chatRoundDots,
                    size: 44,
                    iconSize: 22,
                  ),
                ),
            ]),
        ],
      );
    });
  }
}

class ChatView extends StatelessWidget {
  const ChatView(this.role, this.id, {super.key});

  final Role role;
  final String id;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    key: ValueKey((role, id)),
    create: (context) => ChatViewModel(context.read(), role, id),
    child: const _Conversation(),
  );
}

class _Conversation extends StatefulWidget {
  const _Conversation();

  @override
  State<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<_Conversation> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _muted = false;

  /// The creator's own projects, to say how far this one is.
  List<Job> _jobs = const [];

  @override
  void initState() {
    super.initState();
    if (context.read<ChatViewModel>().role == Role.creator) _loadJobs();
  }

  Future<void> _loadJobs() async {
    try {
      final jobs = await context.read<WorkRepository>().jobs();
      if (mounted) setState(() => _jobs = jobs);
    } on Exception {
      // The campaign itself still shows.
    }
  }

  /// Messages that were there when the chat opened. Newer ones move in.
  int? _old;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(ChatViewModel vm, ChatMessage message) async {
    Feel.light();
    unawaited(_deliver(vm, message));
    if (!_scroll.hasClients || _scroll.offset == 0) return;
    if (Motion.still(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: Motion.move, curve: Motion.smooth);
    }
  }

  /// What was typed comes back when it could not be sent.
  Future<void> _deliver(ChatViewModel vm, ChatMessage message) async {
    final sent = await worked(vm.send(message));
    if (sent || !mounted || message.file != null || message.photo != null) {
      return;
    }
    if (_text.text.isEmpty) _text.text = message.text;
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ChatViewModel>();
    final chat = vm.chat;
    if (vm.loading) {
      return const KPage(
        title: '',
        children: [
          Padding(
            padding: EdgeInsets.symmetric(vertical: 120),
            child: Center(child: Spinner()),
          ),
        ],
      );
    }
    if (chat == null) {
      return KPage(
        title: 'Chat unavailable',
        children: [KText('This conversation could not be found.', r(16))],
      );
    }
    final p = chat.person;
    final k = context.k;
    final messages = vm.messages;
    // The first messages are there already, only later ones move in.
    if (messages.isNotEmpty) _old ??= messages.length;
    return Scaffold(
      backgroundColor: k.page,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ListView(
                    controller: _scroll,
                    reverse: true,
                    shrinkWrap: true,
                    padding: EdgeInsets.fromLTRB(
                      20,
                      topInset(context) + (_pinned(chat) == null ? 74 : 142),
                      20,
                      bottomInset(context) + 100,
                    ),
                    children: [
                      for (final (i, x)
                          in messages.indexed.toList().reversed) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: i < (_old ?? messages.length)
                              ? _bubble(context, vm, i, x)
                              : Arrive(
                                  i,
                                  _bubble(context, vm, i, x),
                                  rise: 40,
                                  scale: .9,
                                ),
                        ),
                        if (i == 0 || messages[i - 1].day != x.day)
                          Padding(
                            padding: EdgeInsets.only(top: i == 0 ? 0 : 18),
                            child: Center(
                              child: KText(x.day, m(12), color: k.muted),
                            ),
                          ),
                      ],
                      if (messages.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 30),
                          child: EmptyState(
                            photos: [p.photo],
                            title: 'Say hello',
                            sub:
                                'This is the start of your chat with ${p.name}.',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: _header(context, chat),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 15,
                child: chat.blocked
                    ? _blocked(chat.person)
                    : _composer(context, vm),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Talking to the Krietas team is never about one campaign.
  Campaign? _pinned(Chat chat) =>
      context.read<ChatViewModel>().role == Role.admin ? null : chat.topic;

  Widget _header(BuildContext context, Chat chat) => Glass(
    radius: 0,
    line: Colors.transparent,
    color: context.k.page.withValues(alpha: .86),
    padding: EdgeInsets.fromLTRB(20, topInset(context), 20, 12),
    child: VStack(12, [
      _who(context, chat.person, online: chat.online, blocked: chat.blocked),
      if (_pinned(chat) case final c?) _campaign(context, c),
    ]),
  );

  Job? _jobOf(Campaign c) =>
      _jobs.where((j) => j.campaign.id == c.id).firstOrNull;

  /// Everyone gets to the campaign as they know it.
  void _open(Campaign c) =>
      context.push(switch (context.read<ChatViewModel>().role) {
        Role.creator => jobRoute(c.id, _jobOf(c)?.status),
        Role.brand => '/b/campaigns/${c.id}',
        Role.admin => '/a/public/${c.id}',
      });

  /// The campaign this chat is about, one tap away.
  Widget _campaign(BuildContext context, Campaign c) {
    final job = _jobOf(c);
    final sub = job != null
        ? '${jobBadge(job.status).$1} · ${tsh(job.price)}'
        : dots([if (c.max > 0) _range(c), c.dueText]);
    return Tap(
      label: 'Open campaign ${c.title}',
      onTap: () => _open(c),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
        decoration: BoxDecoration(
          color: context.k.card,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          spacing: 10,
          children: [
            Photo(
              _pictureOf(c, context.read<ChatViewModel>().chat),
              width: 40,
              height: 40,
              radius: 14,
            ),
            Expanded(
              child: VStack(2, align: CrossAxisAlignment.start, [
                KText(c.title, b(14), max: 1),
                KText(sub, r(12), color: context.k.muted, max: 1),
              ]),
            ),
            const KIcon(KIcons.chevronRight, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _who(
    BuildContext context,
    Person p, {
    required bool online,
    bool blocked = false,
  }) => Row(
    spacing: 10,
    children: [
      RoundBtn(
        KIcons.chevronLeft,
        () => goBack(context),
        label: 'Back',
        glass: true,
      ),
      Expanded(
        child: Tap(
          label: 'Open ${p.name}${online ? ', active now' : ''}',
          onTap: () => context.push('/people/${p.id}'),
          child: Row(
            spacing: 10,
            children: [
              // The ring and the dot only stand for someone who is there.
              FacePhoto(
                p.photo,
                46,
                online: online,
                ring: true,
                edge: context.k.page,
              ),
              Expanded(
                child: TitleSub(
                  p.name,
                  online
                      ? 'Active now'
                      : p.isBrand
                      ? p.handle
                      : p.about,
                  subSize: 12,
                  subColor: online ? context.k.tintText : null,
                  verified: p.verified,
                ),
              ),
            ],
          ),
        ),
      ),
      RoundBtn(
        KIcons.moreH,
        () => showActions(context, '', [
          // Only the phone of the design can mute one chat.
          if (isSample(context))
            (
              KIcons.bell,
              _muted ? 'Unmute chat' : 'Mute chat',
              _muted
                  ? 'Get alerts from this chat again'
                  : 'Stop alerts from this chat',
              () {
                setState(() => _muted = !_muted);
                toast(
                  context,
                  _muted ? 'Muted' : 'Alerts are on',
                  icon: KIcons.bell,
                );
              },
            ),
          (KIcons.flag, 'Report', null, () => reportSheet(context, p.id)),
          if (canBlock(context) && p.photo != Photos.krietasMark)
            blocked
                ? (
                    KIcons.closeCircle,
                    'Unblock',
                    null,
                    () => unblockPerson(context, p.id, p.name),
                  )
                : (
                    KIcons.closeCircle,
                    'Block',
                    null,
                    () => blockPerson(context, p.id, p.name),
                  ),
        ]),
        label: 'More',
        glass: true,
      ),
    ],
  );

  /// Takes the place of the message field.
  Widget _blocked(Person p) => Glass(
    radius: 36,
    blur: 18,
    color: context.k.glassBar,
    padding: const EdgeInsets.fromLTRB(20, 9, 9, 9),
    child: Row(
      spacing: 10,
      children: [
        Expanded(child: KText('You blocked ${p.name}', r(16))),
        SmallBtn('Unblock', () => unblockPerson(context, p.id, p.name)),
      ],
    ),
  );

  Widget _composer(BuildContext context, ChatViewModel vm) {
    final k = context.k;
    void send() {
      final t = _text.text.trim();
      if (t.isEmpty) return;
      _text.clear();
      _send(vm, ChatMessage(t, mine: true));
    }

    return Glass(
      radius: 36,
      blur: 18,
      color: k.glassBar,
      padding: const EdgeInsets.all(9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 10,
        children: [
          RoundBtn(
            KIcons.plus,
            () => showActions(context, 'Add to message', [
              (
                KIcons.gallery,
                'Photo or video',
                null,
                () async {
                  final p = await choosePhoto(
                    context,
                    title: 'Choose a photo or video',
                    use: FileUse.media,
                    done: 'Send',
                  );
                  if (mounted && p != null) {
                    _send(vm, ChatMessage('', photo: p, mine: true));
                  }
                },
              ),
              (
                KIcons.document,
                'File',
                null,
                () async {
                  final file = await chooseAttachment(
                    context,
                    FileUse.any,
                    done: 'Send',
                  );
                  if (mounted && file != null) {
                    _send(
                      vm,
                      ChatMessage(attachmentName(file), file: file, mine: true),
                    );
                  }
                },
              ),
            ]),
            label: 'Add to message',
            size: 54,
            bg: k.inkFill,
            fg: k.onInk,
            iconSize: 22,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => send(),
                style: r(16).copyWith(color: k.ink),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Message',
                  hintStyle: r(16).copyWith(color: k.muted),
                ),
              ),
            ),
          ),
          RoundBtn(
            KIcons.sendFill,
            send,
            label: 'Send',
            size: 54,
            bg: Brand.green,
            fg: Colors.black,
            iconSize: 22,
          ),
        ],
      ),
    );
  }

  Widget _bubble(BuildContext context, ChatViewModel vm, int i, ChatMessage x) {
    final k = context.k;
    final c = x.campaign;
    final sample = isSample(context);
    if (x.removed) {
      return Align(
        alignment: x.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: KText(x.text, r(14), color: k.muted),
      );
    }
    final Widget body;
    if (c != null) {
      body = _CampaignMessage(
        x.campaignLabel,
        c,
        _pictureOf(c, vm.chat),
        () => _open(c),
        mine: x.mine,
      );
    } else if (x.file ?? x.photo case final file?) {
      body = _FileMessage(x, file);
    } else {
      body = Container(
        constraints: const BoxConstraints(maxWidth: 290),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: x.mine ? k.inkFill : k.card,
          borderRadius: BorderRadius.circular(24),
        ),
        child: KText(x.text, r(16), color: x.mine ? k.onInk : null),
      );
    }
    return Column(
      crossAxisAlignment: x.mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      spacing: 6,
      children: [
        GestureDetector(
          onLongPress: () {
            Feel.firm();
            _options(context, vm, i, x);
          },
          onSecondaryTap: () => _options(context, vm, i, x),
          onDoubleTap: sample
              ? () {
                  Feel.light();
                  vm.like(i);
                }
              : null,
          onTap: x.mine && x.photo == null
              ? () => _options(context, vm, i, x)
              : null,
          child: body,
        ),
        if (x.edited) KText('Edited', r(12), color: k.muted),
        if (!sample && x.mine && x.id.isEmpty)
          KText('Sending…', r(12), color: k.muted),
        if (x.liked)
          Pop(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: k.card,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  KIcon(KIcons.heartFill, size: 14, color: k.ink),
                  KText('1', b(12)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _options(BuildContext context, ChatViewModel vm, int i, ChatMessage x) =>
      showSheet(context, null, (sheet) {
        void leave(VoidCallback f) {
          Navigator.pop(sheet);
          f();
        }

        return VStack(18, [
          if (isSample(context))
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (icon, name) in const [
                  (KIcons.heart, 'Love'),
                  (KIcons.star, 'Star'),
                  (KIcons.check, 'Done'),
                  (KIcons.flag, 'Flag'),
                  (KIcons.plus, 'More reactions'),
                ])
                  RoundBtn(
                    icon,
                    () => leave(() => vm.like(i)),
                    label: name,
                    size: 56,
                    bg: sheet.k.card,
                    iconSize: 22,
                  ),
              ],
            ),
          RowsCard([
            if (x.mine && x.text.isNotEmpty && x.file == null)
              LinkRow(
                'Edit',
                sub: 'Shows as edited',
                icon: KIcons.edit2,
                onTap: () => leave(() => _edit(context, vm, i, x)),
              ),
            if (x.mine)
              LinkRow(
                'Unsend',
                sub: 'The other person sees it was removed',
                icon: KIcons.trash2,
                onTap: () => leave(() async {
                  final yes = await confirm(
                    context,
                    title: 'Unsend this message?',
                    sub: 'The other person sees it was removed.',
                    action: 'Unsend',
                    quiet: true,
                  );
                  if (!yes || !context.mounted) return;
                  final done = await worked(vm.unsend(i));
                  if (done && context.mounted) {
                    toast(context, 'Message removed');
                  }
                }),
              ),
            if (!x.mine)
              LinkRow(
                'Report',
                icon: KIcons.flag,
                onTap: () => leave(() {
                  final person = vm.chat?.person;
                  if (person != null) reportSheet(context, person.id);
                }),
              ),
          ]),
        ]);
      });

  void _edit(BuildContext context, ChatViewModel vm, int i, ChatMessage x) {
    var text = x.text;
    showSheet(
      context,
      'Edit message',
      (sheet) => VStack(18, [
        Field('Message', value: text, lines: 4, onChanged: (v) => text = v),
        Btn('Save', () async {
          Navigator.pop(sheet);
          if (text.trim().isEmpty) return;
          final done = await worked(vm.edit(i, text.trim()));
          if (done && context.mounted) toast(context, 'Message edited');
        }),
      ]),
    );
  }
}

class NoticesView extends StatefulWidget {
  const NoticesView(this.role, {super.key});

  final Role role;

  @override
  State<NoticesView> createState() => _NoticesViewState();
}

class _NoticesViewState extends State<NoticesView> {
  String _show = 'All';
  final _opened = ValueNotifier<Object?>(null);

  @override
  void dispose() {
    _opened.dispose();
    super.dispose();
  }

  /// Works after the page was left too.
  Future<bool> Function() _clear(Notice n) {
    final feed = _feed;
    return () async {
      final done = await worked(feed.clearNotice(widget.role, n));
      if (done && mounted) toast(context, 'Notification cleared');
      return done;
    };
  }

  @override
  Widget build(BuildContext context) => LoadPage(
    quick: true,
    load: () => context.read<FeedRepository>().notices(widget.role),
    placeholder: Sample.creatorNotices,
    builder: (context, all, loader) {
      final list = all
          .where(
            (n) => switch (_show) {
              'Unread' => n.unread,
              'Needs action' => n.needsAction,
              _ => true,
            },
          )
          .toList();
      final today = list.where((n) => n.today).toList();
      final earlier = list.where((n) => !n.today).toList();
      return KPage(
        title: 'Notifications',
        onRefresh: loader.load,
        action: all.isEmpty
            ? null
            : RoundBtn(KIcons.moreH, _options, label: 'More', glass: true),
        children: [
          ChipRow(
            items: const ['All', 'Unread', 'Needs action'],
            value: _show,
            label: (s) => s,
            onChanged: (s) => setState(() => _show = s),
          ),
          if (list.isEmpty)
            const EmptyState(
              photos: [Photos.goldenHour, Photos.reach, Photos.limeCase],
              title: 'You’re up to date',
              sub: 'Nothing needs you right now. Go make something.',
            ),
          for (final (title, part) in [('Today', today), ('Earlier', earlier)])
            if (part.isNotEmpty) ...[
              KText(title, b(14), color: context.k.muted),
              // Swiped rows leave at the edge of the card.
              ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: KCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 11,
                  ),
                  [
                    MoreList(gap: 0, edge: 9, [
                      for (final n in part)
                        SwipeToClear(
                          key: n.id.isEmpty ? ObjectKey(n) : ValueKey(n.id),
                          opened: _opened,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          onClear: _clear(n),
                          child: _row(context, n),
                        ),
                    ]),
                  ],
                ),
              ),
            ],
        ],
      );
    },
  );

  FeedRepository get _feed => context.read<FeedRepository>();

  void _options() => showActions(context, '', [
    (
      KIcons.checklist,
      'Mark all as read',
      null,
      () async {
        final done = await worked(_feed.readNotices(widget.role));
        if (done && mounted) toast(context, 'Marked as read');
      },
    ),
    (
      KIcons.trash2,
      'Clear all',
      null,
      () async {
        final yes = await confirm(
          context,
          title: 'Clear all notifications?',
          sub: 'This can’t be undone.',
          action: 'Clear all',
          quiet: true,
        );
        if (!yes || !mounted) return;
        final done = await worked(_feed.clearNotices(widget.role));
        if (done && mounted) toast(context, 'Notifications cleared');
      },
    ),
  ]);

  void _open(Notice n) {
    unawaited(worked(_feed.readNotice(widget.role, n)));
    context.push(n.route);
  }

  /// All of its words, with what to do about it.
  void _read(Notice n) {
    unawaited(worked(_feed.readNotice(widget.role, n)));
    final (text, time) = _parts(n);
    showSheet<void>(
      context,
      null,
      (sheet) => VStack(18, [
        Row(
          spacing: 14,
          children: [
            _face(n),
            Expanded(
              child: VStack(2, [
                Semantics(header: true, child: KText(n.title, b(18))),
                if (time.isNotEmpty)
                  KText(
                    RegExp(r'^\d+ (min|h|d)$').hasMatch(time)
                        ? '$time ago'
                        : time,
                    r(13),
                    color: sheet.k.muted,
                  ),
              ]),
            ),
          ],
        ),
        if (text.isNotEmpty) KCard([KText(text, r(16))]),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Btn('Clear', () {
                Navigator.pop(sheet);
                unawaited(_clear(n)());
              }, kind: BtnKind.outline),
            ),
            Expanded(
              child: Btn(n.action, () {
                Navigator.pop(sheet);
                context.push(n.route);
              }),
            ),
          ],
        ),
      ]),
    );
  }

  Widget _face(Notice n) => n.photo.isEmpty
      ? IconDot(switch (n.kind) {
          NoticeKind.revision => KIcons.folder,
          NoticeKind.review => KIcons.users,
          NoticeKind.message => KIcons.chatRoundDots,
          NoticeKind.money => KIcons.wallet,
          NoticeKind.secured => KIcons.shieldTick,
          NoticeKind.accepted => KIcons.check,
          NoticeKind.alert => KIcons.bell,
        }, size: 50)
      : SizedBox(
          width: 54,
          height: 54,
          child: Stack(
            children: [
              Photo.round(n.photo, 50),
              Positioned(
                right: 0,
                bottom: 0,
                child: IconDot(
                  switch (n.kind) {
                    NoticeKind.accepted => KIcons.checkFill,
                    NoticeKind.secured => KIcons.shieldTickFill,
                    NoticeKind.message => KIcons.chatRoundDotsFill,
                    NoticeKind.money => KIcons.walletFill,
                    NoticeKind.revision => KIcons.refreshFill,
                    NoticeKind.review => KIcons.starFill,
                    NoticeKind.alert => KIcons.bell,
                  },
                  size: 24,
                  iconSize: 14,
                  bg: Brand.green,
                  fg: Colors.black,
                ),
              ),
            ],
          ),
        );

  Widget _row(BuildContext context, Notice n) {
    final muted = context.k.muted;
    final (text, time) = _parts(n);
    return Tap(
      label: '${n.title}, ${n.sub}',
      onTap: () => _read(n),
      child: Row(
        spacing: 12,
        children: [
          _face(n),
          Expanded(
            child: VStack(2, [
              KText(n.title, b(14), max: 1),
              LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    if (text.isNotEmpty)
                      Flexible(child: KText(text, r(12), color: muted, max: 1)),
                    if (time.isNotEmpty)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: box.maxWidth * .8,
                        ),
                        child: KText(
                          text.isEmpty ? time : ' · $time',
                          r(12),
                          color: muted,
                          max: 1,
                        ),
                      ),
                  ],
                ),
              ),
            ]),
          ),
          SmallBtn(
            n.action,
            () => _open(n),
            kind: n.needsAction ? BtnKind.primary : BtnKind.light,
          ),
        ],
      ),
    );
  }
}

/// What a notification says, and when it came.
(String, String) _parts(Notice n) {
  final cut = n.sub.lastIndexOf(' · ');
  final end = cut < 0 ? n.sub : n.sub.substring(cut + 3);
  final dated = RegExp(
    r'^(\d+ (min|h|d)|\d+:\d\d|now|today|yesterday|\d+ [a-z]{3}.*)$',
    caseSensitive: false,
  ).hasMatch(end);
  if (!dated) return (n.sub, '');
  return (cut < 0 ? '' : n.sub.substring(0, cut), end);
}

/// A campaign without a picture shows the logo of its brand.
String _pictureOf(Campaign c, Chat? chat) => c.photo.isNotEmpty
    ? c.photo
    : c.brand.photo.isEmpty && chat != null && chat.person.isBrand
    ? chat.person.photo
    : c.brand.photo;

/// "TSH 200K – 600K", or one amount when the price is fixed.
String _range(Campaign c) => c.min == 0
    ? 'Up to TSH ${short(c.max)}'
    : c.min == c.max
    ? 'TSH ${short(c.max)}'
    : 'TSH ${short(c.min)} – ${short(c.max)}';

/// A campaign someone shared, looking like the preview of a link.
/// A file in a chat. It looks the same before and after it was sent, and for
/// both people: pictures and videos as a square, other files as one line.
class _FileMessage extends StatelessWidget {
  const _FileMessage(this.message, this.file);

  final ChatMessage message;
  final String file;

  static const _side = 180.0, _radius = 24.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final name = message.text.isEmpty ? attachmentName(file) : message.text;
    final sent = !isLocalAttachment(file);
    // A sent picture has a signed address that doesn't always end in its type.
    final look = message.photo != null && sent
        ? FileLook.photo
        : fileLook(name.contains('.') ? name : file);
    if (look == FileLook.photo && sent) {
      return Tap(
        label: 'Open photo',
        onTap: () => PhotoPreview.open(context, file),
        child: Photo(file, width: _side, height: _side, radius: _radius),
      );
    }
    if (look != FileLook.page) {
      return FilePreview(file, width: _side, height: _side, radius: _radius);
    }
    final ink = message.mine ? k.onInk : k.ink;
    final dot = name.lastIndexOf('.');
    return Tap(
      label: 'Open $name',
      onTap: () => openFile(context, file),
      child: Container(
        width: 260,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: message.mine ? k.inkFill : k.card,
          borderRadius: BorderRadius.circular(_radius),
        ),
        child: Row(
          spacing: 12,
          children: [
            const IconDot(
              KIcons.document,
              size: 44,
              iconSize: 20,
              bg: Brand.green,
              fg: Colors.black,
            ),
            Expanded(
              child: VStack(2, [
                KText(shortFile(name), b(14), color: ink, max: 1),
                KText(
                  dot > 0 ? name.substring(dot + 1).toUpperCase() : 'File',
                  r(12),
                  color: message.mine ? ink.withValues(alpha: .6) : k.muted,
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _CampaignMessage extends StatelessWidget {
  const _CampaignMessage(
    this.label,
    this.campaign,
    this.photo,
    this.onTap, {
    required this.mine,
  });

  static const _side = 246.0;

  final String label, photo;
  final Campaign campaign;
  final VoidCallback onTap;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final k = context.k, c = campaign;
    final muted = mine ? k.onInk.withValues(alpha: .7) : k.muted;
    return Tap(
      label: '$label, ${c.title}. Open campaign',
      onTap: onTap,
      child: Container(
        width: _side,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: mine ? k.inkFill : k.card,
          borderRadius: BorderRadius.circular(24),
        ),
        child: VStack(0, [
          Photo(photo, width: _side, height: _side),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: VStack(3, [
              KText(c.title, b(16), color: mine ? k.onInk : null, max: 2),
              KText(
                dots([
                  if (c.max > 0) _range(c),
                  if (c.closes.isNotEmpty)
                    c.closes == 'finished' ? c.closes : 'closes ${c.closes}',
                ]),
                r(13),
                color: muted,
                max: 2,
              ),
              const Gap(1),
              Row(
                spacing: 4,
                children: [
                  KIcon(KIcons.link, size: 14, color: muted),
                  KText('krietas.com', m(12), color: muted),
                ],
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
