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

  @override
  Widget build(BuildContext context) {
    final home = context.read<Session>().home;
    final photos = _topics[_topic]!;
    Widget column(int from) => VStack(8, [
      for (var i = from; i < photos.length; i += 2)
        Tap(
          label: 'Open work ${i + 1}',
          onTap: () => context.push(
            '$home/work-full',
            extra: WorkSelection(Work(photos[i], '')),
          ),
          child: Photo(
            photos[i],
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
                          : '${p.stats.isEmpty ? p.handle : p.stats.first.$1} · ${p.about}',
                      photo: p.photo,
                      size: 54,
                      verified: p.verified,
                      onTap: () => p.id == 'jovination' && role == Role.creator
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

  @override
  Widget build(BuildContext context) {
    final selection = widget.selection;
    final author = selection == null ? Sample.alice : selection.author;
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
                        () => postOptions(
                          context,
                          profile: '/people/${author.id}',
                        ),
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
                        stat(
                          _liked ? KIcons.heartFill : KIcons.heart,
                          work == null
                              ? (_liked ? '2.4K' : '2,399')
                              : (work.likes.isEmpty ? 'Like' : work.likes),
                          'Like',
                          () => setState(() => _justLiked = _liked = !_liked),
                          color: _liked ? Brand.green : null,
                        ),
                        stat(
                          KIcons.chatRoundDots,
                          work == null
                              ? '132'
                              : (work.comments.isEmpty
                                    ? 'Comments'
                                    : work.comments),
                          'Comments',
                          () => toast(
                            context,
                            selection == null
                                ? 'Comments open on Instagram'
                                : 'Comments unavailable',
                            icon: KIcons.instagram,
                          ),
                        ),
                        stat(
                          KIcons.send,
                          'Share',
                          'Share',
                          () => shareSheet(context),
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
                      if (selection == null || selection.platform != null)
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
class CreatorCreateSheet extends StatelessWidget {
  const CreatorCreateSheet({super.key});

  @override
  Widget build(BuildContext context) => KSheet(
    title: 'Create',
    child: VStack(10, [
      const Row(
        spacing: 10,
        children: [
          Expanded(
            child: CreateTile(
              Photos.reach,
              'Submit campaign work',
              'Due 12 Jan',
              '/c/work/ramadan/submit',
            ),
          ),
          Expanded(
            child: CreateTile(
              Photos.limeCase,
              'Add to portfolio',
              'Photo or video',
              '/c/portfolio/add',
            ),
          ),
        ],
      ),
      const CreateTile(
        Photos.funkyPhone,
        'Find a campaign',
        '14 match your profile',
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
