import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/both.dart';
import '../../../core/kit.dart';
import '../../earn/widgets/earn_parts.dart';
import '../view_models/people_search.dart';

class DiscoverView extends StatefulWidget {
  const DiscoverView({super.key});

  @override
  State<DiscoverView> createState() => _DiscoverViewState();
}

class _DiscoverViewState extends State<DiscoverView> {
  static const _all = 'Trending';
  String _topic = _all;

  /// Brands a creator can get to know. Creators don't see each other.
  @override
  Widget build(BuildContext context) {
    final home = context.read<Session>().home;
    return LoadPage<_Found>(
      keep: true,
      load: _load(context.read(), context.read()),
      placeholder: const (people: Sample.brands, campaigns: Sample.campaigns),
      builder: (context, found, loader) {
        final brands = found.people.where((p) => p.isBrand).toList();
        final topics = {
          for (final p in brands)
            if (_topicOf(p).isNotEmpty) _topicOf(p),
        }.toList()..sort();
        final topic = topics.contains(_topic) ? _topic : _all;
        final shown = [
          for (final p in brands)
            if (topic == _all || _topicOf(p) == topic) p,
        ];
        return TabPage(
          role: Role.creator,
          index: 1,
          child: KPage(
            title: 'Discover',
            glow: true,
            onRefresh: loader.load,
            bottomSpace: Room.bar,
            children: [
              SearchField(
                'Search brands and campaigns',
                onTap: () => context.push('$home/search'),
                button: KIcons.filter,
                buttonLabel: 'Filter campaigns',
                onButton: () => context.push('$home/campaigns'),
              ),
              if (topics.length > 1)
                ChipRow(
                  items: [_all, ...topics],
                  value: topic,
                  label: (s) => s,
                  onChanged: (s) => setState(() => _topic = s),
                ),
              if (shown.isEmpty)
                const EmptyState(
                  photos: [
                    Photos.goldenHour,
                    Photos.fourPhones,
                    Photos.funkyPhone,
                  ],
                  title: 'Nothing here yet',
                  sub: 'New brands show here.',
                ),
              CoverGrid(
                key: ValueKey(topic),
                shown.length,
                (i, height) => _brand(
                  context,
                  shown[i],
                  found.campaigns
                      .where((c) => c.brand.id == shown[i].id)
                      .length,
                  height,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _topicOf(Person p) =>
      p.handle.startsWith('@') ? p.about.split(' · ').first : p.handle;

  Widget _brand(BuildContext context, Person p, int open, double height) {
    final sub = switch (open) {
      0 => _topicOf(p),
      1 => '1 open campaign',
      _ => '$open open campaigns',
    };
    return Tap(
      label: dots([p.name, if (p.verified) 'Verified', sub]),
      onTap: () => context.push('/people/${p.id}'),
      child: Photo(
        p.cover ?? p.photo,
        height: height,
        radius: 30,
        shade: Shades.tile,
        padding: const EdgeInsets.all(14),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: TitleSub(
            p.name,
            sub,
            subSize: 12,
            verified: p.verified,
            color: Colors.white,
            subColor: const Color(0xCCFFFFFF),
          ),
        ),
      ),
    );
  }
}

/// Brands and campaigns, asked for together.
Future<_Found> Function() _load(
  FeedRepository feed,
  CampaignRepository campaigns,
) => () async {
  final (people, open) = await both(feed.people(), campaigns.open());
  return (people: people, campaigns: open);
};

typedef _Found = ({List<Person> people, List<Campaign> campaigns});

class SearchView extends StatefulWidget {
  const SearchView({super.key});

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final _text = TextEditingController();
  late final _creator = context.read<Session>().role == Role.creator;
  late String _show = _creator ? 'Brands' : 'Creators';
  late final PeopleSearch _others;

  @override
  void initState() {
    super.initState();
    _others = PeopleSearch(context.read())..addListener(() => setState(() {}));
  }

  void _type(String text) => setState(() => _others.look(text));

  @override
  void dispose() {
    _others.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = context.read<Session>().role;
    final home = context.read<Session>().home;
    return LoadPage<_Found>(
      quick: true,
      load: _load(context.read(), context.read()),
      placeholder: (people: Sample.people, campaigns: Sample.campaigns),
      builder: (context, v, _) {
        final q = _text.text.toLowerCase();
        final people = _others
            .matches(v.people, q)
            .where((p) => p.isBrand == (_show == 'Brands'))
            .toList();
        final campaigns = v.campaigns
            .where((c) => c.title.toLowerCase().contains(q))
            .toList();
        final n = _show == 'Campaigns' ? campaigns.length : people.length;
        final what = n == 1
            ? _show.toLowerCase().replaceFirst(RegExp(r's$'), '')
            : _show.toLowerCase();
        return KPage(
          title: 'Search',
          children: [
            SearchField(
              _creator
                  ? 'Search brands and campaigns'
                  : 'Search creators, brands, campaigns',
              controller: _text,
              onChanged: _type,
              button: KIcons.x,
              buttonLabel: 'Clear',
              onButton: () =>
                  q.isEmpty ? goBack(context, home) : setState(_text.clear),
            ),
            ChipRow(
              items: [if (!_creator) 'Creators', 'Brands', 'Campaigns'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (n == 0)
              const EmptyState(
                photos: [
                  Photos.goldenHour,
                  Photos.fourPhones,
                  Photos.funkyPhone,
                ],
                title: 'No matches',
                sub: 'Try another word.',
              )
            else ...[
              RowsCard(lines: false, [
                if (_show == 'Campaigns')
                  for (final c in campaigns)
                    LinkRow(
                      c.title,
                      sub: '${c.brand.name} · ${budget(c)}',
                      photo: c.photo,
                      size: 54,
                      onTap: () => context.push(
                        role == Role.creator
                            ? '/c/campaigns/${c.id}'
                            : '$home/public/${c.id}',
                      ),
                    )
                else
                  for (final p in people)
                    LinkRow(
                      p.name,
                      sub: p.isBrand
                          ? p.handle
                          : dots([
                              p.stats.firstOrNull?.$1 ?? p.handle,
                              p.about,
                            ]),
                      photo: p.photo,
                      size: 54,
                      verified: p.verified,
                      onTap: () => context.push('/people/${p.id}'),
                    ),
              ]),
              KText(
                // The API sends the first ones only, so there may be more.
                _show != 'Campaigns' && n >= PeopleSearch.most
                    ? 'The first $n $what. Search a name to find others.'
                    : '$n $what',
                r(14),
                color: context.k.muted,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// One piece of work, full screen.
class WorkFullView extends StatefulWidget {
  const WorkFullView({super.key, this.selection});
  final WorkSelection? selection;

  @override
  State<WorkFullView> createState() => _WorkFullViewState();
}

class _WorkFullViewState extends State<WorkFullView> {
  bool _liked = true, _justLiked = false;
  int _fileIndex = 0;

  /// The post or the file behind the work, if there is one.
  String? _address(Work work) {
    if (work.link.isNotEmpty) return work.link;
    final file = work.files.isEmpty ? work.photo : work.files[_fileIndex];
    return isWebFile(file) ? file : null;
  }

  /// What the play button plays. Null when there is only a photo.
  String? _plays(Work? work) {
    if (isSample(context)) {
      return work == null || work.files.isEmpty ? '' : null;
    }
    final address = work == null ? null : _address(work);
    return address != null && playsHere(address) ? address : null;
  }

  void _original(Work? work) {
    final address = work == null ? null : _address(work);
    if (address == null) return;
    openPost(
      context,
      address,
      photo: isWebFile(work!.photo) ? '' : work.photo,
      title: work.title,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selection = widget.selection;
    final author = selection == null && isSample(context)
        ? Sample.alice
        : selection?.author;
    final work = selection?.work;
    Widget stat(
      KIcons icon,
      String text,
      String label,
      VoidCallback run, {
      Color? color,
    }) => Tap(
      label: label,
      onTap: run,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4,
          children: [
            // Only a fresh like bursts, not one that was already there.
            Burst(
              key: ValueKey(icon),
              on: icon == KIcons.heartFill && _justLiked,
              child: KIcon(icon, size: 26, color: color ?? Colors.white),
            ),
            KText(text, b(12), color: Colors.white),
          ],
        ),
      ),
    );
    return LightStatusBar(
      scrim: true,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Photo(
          work != null && work.files.isNotEmpty
              ? work.files[_fileIndex]
              : work?.photo ?? '',
          shade: Shades.post,
          padding: EdgeInsets.fromLTRB(
            20,
            topInset(context),
            20,
            bottomInset(context) + 20,
          ),
          child: SizedBox.expand(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RoundBtn(
                      KIcons.chevronLeft,
                      () => goBack(context),
                      label: 'Back',
                      onPhoto: true,
                    ),
                    if (author != null)
                      RoundBtn(
                        KIcons.moreH,
                        () => postOptions(context, author),
                        label: 'More',
                        onPhoto: true,
                      ),
                  ],
                ),
                Expanded(
                  child: _plays(work) == null
                      ? const SizedBox.shrink()
                      : Align(
                          alignment: const Alignment(0, .8),
                          child: PlayDot(
                            size: 80,
                            onTap: () => isSample(context)
                                ? VideoPreview.open(
                                    context,
                                    work?.photo ?? '',
                                    title: work?.title ?? '',
                                  )
                                : _original(work),
                          ),
                        ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Glass.panel(
                    radius: 40,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 18,
                    ),
                    child: Column(
                      spacing: 18,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Likes and comments live on the platform, so they
                        // are only shown when they are known.
                        if (isSample(context) ||
                            (work?.likes.isNotEmpty ?? false))
                          stat(
                            _liked ? KIcons.heartFill : KIcons.heart,
                            work == null
                                ? (_liked ? '2.4K' : '2,399')
                                : (work.likes.isEmpty ? 'Like' : work.likes),
                            'Like',
                            () => isSample(context)
                                ? setState(() => _justLiked = _liked = !_liked)
                                : _original(work),
                            color: _liked ? Brand.green : null,
                          ),
                        if (isSample(context) ||
                            (work?.comments.isNotEmpty ?? false))
                          stat(
                            KIcons.chatRoundDots,
                            work == null
                                ? '132'
                                : (work.comments.isEmpty
                                      ? 'Comments'
                                      : work.comments),
                            'Comments',
                            () => isSample(context)
                                ? toast(
                                    context,
                                    selection == null
                                        ? 'Comments open on Instagram'
                                        : 'Comments unavailable',
                                    icon: KIcons.instagram,
                                  )
                                : _original(work),
                          ),
                        if (author != null)
                          stat(
                            KIcons.send,
                            'Share',
                            'Share',
                            () => sharePerson(context, author),
                          )
                        else if (isSample(context))
                          stat(
                            KIcons.send,
                            'Share',
                            'Share',
                            () => sharePerson(context, Sample.jovination),
                          ),
                      ],
                    ),
                  ),
                ),
                const Gap(14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: VStack(12, align: CrossAxisAlignment.start, [
                      if (author != null)
                        Tap(
                          label: 'Open ${author.name}',
                          onTap: () => context.push('/people/${author.id}'),
                          child: Row(
                            spacing: 10,
                            children: [
                              Photo.round(author.photo, 44),
                              Flexible(
                                child: TitleSub(
                                  author.name,
                                  [
                                    author.about,
                                    author.city,
                                  ].where((s) => s.isNotEmpty).join(' · '),
                                  subSize: 12,
                                  color: Colors.white,
                                  subColor: Colors.white,
                                  verified: author.verified,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (work != null && work.files.length > 1)
                        SmallBtn(
                          'File ${_fileIndex + 1} of ${work.files.length}',
                          () => showSheet<void>(
                            context,
                            'Portfolio files',
                            (sheet) => VStack(10, [
                              for (final (i, ref) in work.files.indexed)
                                LinkRow(
                                  isLocalAttachment(ref)
                                      ? shortFile(ref)
                                      : 'Item ${i + 1}',
                                  icon: KIcons.document,
                                  onTap: () {
                                    Navigator.pop(sheet);
                                    setState(() => _fileIndex = i);
                                  },
                                ),
                            ]),
                          ),
                          kind: BtnKind.glass,
                        ),
                      if (work == null || work.title.isNotEmpty)
                        KText(
                          work?.title ?? 'I swapped my camera for this phone for one week. Here is what broke.',
                          m(16),
                          color: Colors.white,
                        ),
                      if (work != null &&
                          _address(work) != null &&
                          _plays(work) == null)
                        SmallBtn(
                          work.link.isEmpty ? 'Open file' : 'See the post',
                          () => _original(work),
                          kind: BtnKind.glass,
                        ),
                      if (selection?.platform != null ||
                          (selection == null && isSample(context)))
                        Row(
                          spacing: 6,
                          children: [
                            KIcon(
                              selection?.platform?.icon ?? KIcons.instagram,
                              size: 16,
                              color: Colors.white,
                            ),
                            KText(
                              'Numbers come from ${selection?.platform?.label ?? 'Instagram'}',
                              r(12),
                              color: Colors.white,
                            ),
                          ],
                        ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What the green plus button offers a creator.
class CreatorCreateSheet extends StatefulWidget {
  const CreatorCreateSheet({super.key});

  @override
  State<CreatorCreateSheet> createState() => _CreatorCreateSheetState();
}

class _CreatorCreateSheetState extends State<CreatorCreateSheet> {
  String _due = 'Due 12 Jan', _work = '/c/work/ramadan/submit';
  String _open = '14 match your profile';
  String _title = 'Submit work';

  @override
  void initState() {
    super.initState();
    if (isSample(context)) return;
    _due = 'Everything you’re working on';
    _title = 'My work';
    _work = '/c/work';
    _open = 'See what is open now';
    _load();
  }

  Future<void> _load() async {
    final work = context.read<WorkRepository>();
    final campaigns = context.read<CampaignRepository>();
    try {
      final job = (await work.jobs())
          .where(
            (j) =>
                j.status == JobStatus.accepted ||
                j.status == JobStatus.revision,
          )
          .firstOrNull;
      final open = (await campaigns.open()).length;
      if (!mounted) return;
      setState(() {
        if (job != null) {
          _title = 'Submit work';
          _due = job.campaign.title;
          _work = '/c/work/${job.campaign.id}/submit';
        }
        if (open > 0) _open = open == 1 ? '1 is open' : '$open are open';
      });
    } on Exception {
      // The tiles still open the right pages.
    }
  }

  @override
  Widget build(BuildContext context) => KSheet(
    title: 'Create',
    child: VStack(10, [
      Row(
        spacing: 10,
        children: [
          Expanded(child: CreateTile(KIcons.upload, _title, _due, _work)),
          const Expanded(
            child: CreateTile(
              KIcons.imagePlus,
              'Add to portfolio',
              'Photo or video',
              '/c/portfolio/add',
            ),
          ),
        ],
      ),
      CreateTile(
        KIcons.search,
        'Find a campaign',
        _open,
        '/c/campaigns',
        wide: true,
      ),
    ]),
  );
}

/// One thing to make: an icon, what it is and a few words about it.
class CreateTile extends StatelessWidget {
  const CreateTile(
    this.icon,
    this.title,
    this.sub,
    this.route, {
    super.key,
    this.wide = false,
    this.onTap,
  });

  final VoidCallback? onTap;

  final KIcons icon;
  final String title, sub, route;

  /// A full row, with the words beside the icon.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final mark = IconDot(
      icon,
      size: 48,
      iconSize: 22,
      bg: Brand.green,
      fg: Colors.black,
    );
    final words = VStack(2, [
      KText(title, b(18), max: 1),
      KText(sub, r(12), color: context.k.muted, max: 1),
    ]);
    return Tap(
      label: title,
      onTap: onTap ?? () => context.pushReplacement(route),
      child: Container(
        padding: const EdgeInsets.all(16),
        constraints: BoxConstraints(minHeight: wide ? 88 : 148),
        decoration: BoxDecoration(
          color: context.k.card,
          borderRadius: BorderRadius.circular(34),
        ),
        child: wide
            ? Row(
                spacing: 14,
                children: [
                  mark,
                  Expanded(child: words),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 24,
                children: [mark, words],
              ),
      ),
    );
  }
}
