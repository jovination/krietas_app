import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';

class DiscoverView extends StatefulWidget {
  const DiscoverView({super.key});

  @override
  State<DiscoverView> createState() => _DiscoverViewState();
}

class _DiscoverViewState extends State<DiscoverView> {
  static const _topics = <String, List<String>>{
    'Trending': [
      Photos.alice,
      Photos.skincare,
      Photos.neema,
      Photos.hero,
      Photos.limeCase,
      Photos.handbags,
    ],
    'Food': [Photos.coffee, Photos.redPhone, Photos.friends, Photos.reach],
    'Tech': [
      Photos.laptop,
      Photos.funkyPhone,
      Photos.fourPhones,
      Photos.limeCase,
    ],
    'Beauty': [Photos.skincare, Photos.joyce, Photos.alice, Photos.neema],
    'Travel': [Photos.goldenHour, Photos.hero, Photos.tote, Photos.friends],
  };
  String _topic = 'Trending';

  Future<_Found> Function() _load(
    FeedRepository feed,
    CampaignRepository campaigns,
  ) =>
      () async =>
          (people: await feed.people(), campaigns: await campaigns.open());

  /// Real campaigns and creators. Each opens its own page.
  List<(String, String, String)> _real(_Found found) {
    final topic = _topic == 'Trending' ? '' : _topic.toLowerCase();
    final briefs = [
      for (final c in found.campaigns)
        if (c.photo.isNotEmpty && c.category.toLowerCase().contains(topic))
          (c.photo, c.title, '/c/campaigns/${c.id}'),
    ];
    final people = [
      for (final p in found.people)
        if ((p.cover ?? p.photo).isNotEmpty &&
            !p.isBrand &&
            '${p.about} ${p.makes.join(' ')}'.toLowerCase().contains(topic))
          (p.cover ?? p.photo, p.name, '/people/${p.id}'),
    ];
    return [
      for (var i = 0; i < briefs.length || i < people.length; i++) ...[
        if (i < briefs.length) briefs[i],
        if (i < people.length) people[i],
      ],
    ].take(40).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (!isSample(context)) {
      return LoadPage<_Found>(
        keep: true,
        load: _load(context.read(), context.read()),
        placeholder: (people: Sample.people, campaigns: Sample.campaigns),
        builder: (context, found, loader) =>
            _page(context, _real(found), loader.load),
      );
    }
    final home = context.read<Session>().home;
    return _page(context, [
      for (final (i, p) in _topics[_topic]!.indexed)
        (p, 'work ${i + 1}', '$home/work-full'),
    ], null);
  }

  Widget _page(
    BuildContext context,
    List<(String, String, String)> tiles,
    Future<void> Function()? refresh,
  ) {
    final home = context.read<Session>().home;
    Widget column(int from) => VStack(8, [
      for (var i = from; i < tiles.length; i += 2)
        Tap(
          label: 'Open ${tiles[i].$2}',
          onTap: () => context.push(
            tiles[i].$3,
            extra: refresh == null
                ? WorkSelection(Work(tiles[i].$1, ''))
                : null,
          ),
          child: Photo(
            tiles[i].$1,
            height: [240.0, 180.0, 200.0, 260.0, 220.0, 180.0][i % 6],
            radius: 30,
          ),
        ),
    ]);
    return TabPage(
      role: Role.creator,
      index: 1,
      child: KPage(
        title: 'Discover',
        glow: true,
        onRefresh: refresh,
        bottomSpace: Room.bar,
        children: [
          SearchField(
            'Search creators, brands, campaigns',
            onTap: () => context.push('$home/search'),
            button: KIcons.filter,
            buttonLabel: 'Filter campaigns',
            onButton: () => context.push('$home/campaigns'),
          ),
          ChipRow(
            items: _topics.keys.toList(),
            value: _topic,
            label: (s) => s,
            onChanged: (s) => setState(() => _topic = s),
          ),
          if (tiles.isEmpty)
            const EmptyState(
              photos: [Photos.goldenHour, Photos.fourPhones, Photos.funkyPhone],
              title: 'Nothing here yet',
              sub: 'New campaigns and creators show here.',
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(child: column(0)),
              Expanded(child: column(1)),
            ],
          ),
        ],
      ),
    );
  }
}

typedef _Found = ({List<Person> people, List<Campaign> campaigns});

class SearchView extends StatefulWidget {
  const SearchView({super.key});

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final _text = TextEditingController();
  String _show = 'Creators';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<_Found> Function() _load(
    FeedRepository feed,
    CampaignRepository campaigns,
  ) =>
      () async =>
          (people: await feed.people(), campaigns: await campaigns.open());

  @override
  Widget build(BuildContext context) {
    final role = context.read<Session>().role;
    final home = context.read<Session>().home;
    final me = role == Role.creator
        ? context.read<ProfileRepository>().ownerProfile(Role.creator).id
        : null;
    return LoadPage<_Found>(
      load: _load(context.read(), context.read()),
      placeholder: (people: Sample.people, campaigns: Sample.campaigns),
      builder: (context, v, _) {
        final q = _text.text.toLowerCase();
        final people = v.people
            .where((p) => p.isBrand == (_show == 'Brands'))
            .where((p) => p.name.toLowerCase().contains(q))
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
              'Search creators, brands, campaigns',
              controller: _text,
              onChanged: (_) => setState(() {}),
              button: KIcons.x,
              buttonLabel: 'Clear',
              onButton: () =>
                  q.isEmpty ? goBack(context, home) : setState(_text.clear),
            ),
            ChipRow(
              items: const ['Creators', 'Brands', 'Campaigns'],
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
                sub: 'We looked everywhere. Try another word.',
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
                      onTap: () => role == Role.creator && p.id == me
                          ? context.go('/c/profile')
                          : context.push('/people/${p.id}'),
                    ),
              ]),
              KText('$n $what', r(14), color: context.k.muted),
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

  /// Where the work can be seen outside the app, if anywhere.
  String? _address(Work work) => work.link.isNotEmpty
      ? work.link
      : isWebFile(work.photo)
      ? work.photo
      : null;

  void _original(Work? work) {
    final address = work == null ? null : _address(work);
    if (address != null) openPublicWebsite(context, address);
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
              : work?.photo ?? Photos.alice,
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
                const Spacer(),
                Align(
                  alignment: Alignment.centerRight,
                  child: Glass.photo(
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
                      if (work != null &&
                          work.files.isNotEmpty &&
                          isLocalAttachment(work.files[_fileIndex]) &&
                          !isImageAttachment(work.files[_fileIndex]))
                        KText(
                          attachmentName(work.files[_fileIndex]),
                          b(16),
                          color: Colors.white,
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
                                      ? attachmentName(ref)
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
                      if (work != null && _address(work) != null)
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
  String _open = '14 match your profile', _photo = Photos.reach;
  String _title = 'Submit campaign work';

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
          _title = 'Submit campaign work';
          _due = job.campaign.title;
          _work = '/c/work/${job.campaign.id}/submit';
          if (job.campaign.photo.isNotEmpty) _photo = job.campaign.photo;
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
          Expanded(child: CreateTile(_photo, _title, _due, _work)),
          const Expanded(
            child: CreateTile(
              Photos.limeCase,
              'Add to portfolio',
              'Photo or video',
              '/c/portfolio/add',
            ),
          ),
        ],
      ),
      CreateTile(
        Photos.funkyPhone,
        'Find a campaign',
        _open,
        '/c/campaigns',
        height: 130,
      ),
    ]),
  );
}

class CreateTile extends StatelessWidget {
  const CreateTile(
    this.photo,
    this.title,
    this.sub,
    this.route, {
    super.key,
    this.height = 190,
    this.onTap,
  });

  final VoidCallback? onTap;

  final String photo, title, sub, route;
  final double height;

  @override
  Widget build(BuildContext context) => Tap(
    label: title,
    onTap: onTap ?? () => context.pushReplacement(route),
    child: Photo(
      photo,
      height: height,
      radius: 34,
      shade: Shades.tile,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: 2,
        children: [
          KText(title, b(18), color: Colors.white),
          KText(sub, r(12), color: Colors.white),
        ],
      ),
    ),
  );
}
