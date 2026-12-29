import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../earn/views/earn_creator_views.dart';
import '../../brand/views/work_review_views.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../setup/views/pickers.dart';
import '../../socials/views/social_cards.dart';

/// Tall photo with name, handle and two buttons.
class ProfileCover extends StatelessWidget implements KeepsStill {
  const ProfileCover(
    this.person, {
    super.key,
    required this.photo,
    required this.buttons,
    required this.onMore,
    this.onShare,
    this.shareBeside = false,
    this.back = true,
  });

  /// Shown as an icon when the two buttons are used for something else.
  final VoidCallback? onShare;

  /// Puts the share icon beside the buttons instead of at the top.
  final bool shareBeside;

  final Person person;
  final String photo;
  final List<Widget> buttons;
  final VoidCallback onMore;
  final bool back;

  @override
  Widget build(BuildContext context) => ZoomCover(
    height: 470,
    radius: 44,
    child: Photo(
      photo,
      pull: true,
      height: 470,
      radius: 44,
      shade: Shades.cover,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              back
                  ? RoundBtn(
                      KIcons.chevronLeft,
                      () => goBack(context, context.read<Session>().home),
                      label: 'Back',
                      onPhoto: true,
                    )
                  : const Gap(44),
              const Spacer(),
              if (onShare != null && !shareBeside) ...[
                RoundBtn(KIcons.share, onShare, label: 'Share', onPhoto: true),
                const Gap(8),
              ],
              RoundBtn(KIcons.moreH, onMore, label: 'More', onPhoto: true),
            ],
          ),
          const Spacer(),
          Row(
            spacing: 8,
            children: [
              Flexible(
                child: KText(
                  person.isBrand ? person.name.split(' ').first : person.name,
                  h(40),
                  color: Colors.white,
                  max: 1,
                ),
              ),
              if (person.verified)
                const KIcon(KIcons.verifiedFill, size: 26, color: Brand.green),
            ],
          ),
          const Gap(4),
          KText(
            dots([
              person.isBrand ? person.name : person.handle,
              if (person.isBrand) person.handle,
              person.city,
              person.about.split(' · ').first,
            ]),
            r(16),
            color: Colors.white,
          ),
          const Gap(14),
          Row(
            spacing: 10,
            children: [
              for (final x in buttons) Expanded(child: x),
              if (onShare != null && shareBeside)
                RoundBtn(
                  KIcons.share,
                  onShare,
                  label: 'Share',
                  size: 50,
                  onPhoto: true,
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Two columns of work with likes.
class WorkGrid extends StatelessWidget {
  const WorkGrid(this.work, this.onTap, {super.key});

  final List<Work> work;
  final ValueChanged<Work>? onTap;

  @override
  Widget build(BuildContext context) => VStack(10, [
    for (var i = 0; i < work.length; i += 2)
      Row(
        spacing: 10,
        children: [
          for (var j = i; j < i + 2; j++)
            Expanded(
              child: j >= work.length
                  ? const SizedBox()
                  : Tap(
                      label: work[j].title.isEmpty
                          ? 'Work ${j + 1}'
                          : work[j].title,
                      onTap: onTap == null ? null : () => onTap!(work[j]),
                      child: Photo(
                        work[j].photo,
                        height: 210,
                        radius: 28,
                        padding: const EdgeInsets.all(12),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Glass.photo(
                            radius: 30,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 5,
                              children: [
                                const KIcon(
                                  KIcons.heartFill,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                KText(
                                  work[j].likes,
                                  b(12),
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
        ],
      ),
  ]);
}

/// The photo starts below the status bar, so the camera never covers it.
double _coverTop(BuildContext context) =>
    max(20, MediaQuery.viewPaddingOf(context).top);

EdgeInsets _coverPage(BuildContext context) => EdgeInsets.fromLTRB(
  20,
  _coverTop(context),
  20,
  // Only my own profile has the bar over it.
  bottomInset(context) +
      (context.findAncestorWidgetOfExactType<TabPage>() == null ? 0 : Room.bar),
);

/// Page that starts with a tall cover.
class CoverPage extends StatelessWidget {
  const CoverPage(this.children, {super.key, this.onRefresh});

  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.k.page,
    body: Stack(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kContentWidth),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: TopBounce()),
              slivers: [
                if (onRefresh != null)
                  PullRefresh(onRefresh!, top: _coverTop(context)),
                SliverPadding(
                  padding: _coverPage(context),
                  sliver: SliverList.separated(
                    itemCount: children.length,
                    separatorBuilder: (_, _) => const Gap(14),
                    itemBuilder: (_, i) => Reveal(index: i, child: children[i]),
                  ),
                ),
              ],
            ),
          ),
        ),
        // The page colour stays behind the time and battery, so the photo and
        // its buttons never mix with them while scrolling.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: MediaQuery.viewPaddingOf(context).top,
          child: IgnorePointer(
            child: ColoredBox(
              key: const ValueKey('cover-status-bar'),
              color: context.k.page,
            ),
          ),
        ),
      ],
    ),
  );
}

class MyProfileView extends StatefulWidget {
  const MyProfileView({super.key});

  @override
  State<MyProfileView> createState() => _MyProfileViewState();
}

class _MyProfileViewState extends State<MyProfileView> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.creator,
    index: 2,
    child: LoadPage(
      keep: true,
      load: () => context.read<ProfileRepository>().me(Role.creator),
      placeholder: Sample.jovination,
      builder: (context, me, loader) => CoverPage(onRefresh: loader.load, [
        ProfileCover(
          me,
          photo: isSample(context) ? Photos.reach : me.photo,
          buttons: [
            Btn('Edit profile', () => context.push('/c/profile/edit')),
            Btn('Share', () => _share(context, me), kind: BtnKind.glass),
          ],
          onMore: () => showActions(context, '', [
            (KIcons.send, 'Share profile', null, () => _share(context, me)),
            (
              KIcons.link,
              'Copy link',
              personLink(context, me),
              () => copyText(
                context,
                'https://${personLink(context, me)}',
                'Link copied',
              ),
            ),
            (KIcons.gear, 'Settings', null, () => context.push('/c/settings')),
          ]),
        ),
        StatRow(me.stats),
        GlassTabs(
          const ['Posts', 'Portfolio', 'About'],
          _tab,
          (i) => setState(() => _tab = i),
        ),
        Arrive(_tab, switch (_tab) {
          0 => WorkGrid(
            me.portfolio,
            (w) => context.push(
              '/c/work-full',
              extra: WorkSelection(w, author: me),
            ),
          ),
          1 => WorkGrid(
            me.portfolio.reversed.toList(),
            (w) => _item(context, me, w),
          ),
          _ => VStack(14, [
            KCard(title: 'About', [
              KText(me.bio, r(14)),
              const HairLine(),
              Fact('Location', me.city),
              Fact('Makes', me.about),
              Fact('Price range', creatorPriceLabel(me)),
            ]),
            RowsCard([
              LinkRow(
                'Reviews',
                sub: switch (me.stats
                    .where((s) => s.$2 == 'Rating')
                    .firstOrNull) {
                  _ when isSample(context) => '4.9 from 11 campaigns',
                  (final rating, _) => '$rating out of 5',
                  null => 'No reviews yet',
                },
                icon: KIcons.star,
                onTap: () => context.push('/c/reviews'),
              ),
              LinkRow(
                'Social accounts',
                sub: isSample(context)
                    ? 'Instagram and TikTok'
                    : 'Instagram, TikTok and YouTube',
                icon: KIcons.link,
                onTap: () => context.push('/c/socials'),
              ),
            ]),
          ]),
        }),
      ]),
    ),
  );

  void _share(BuildContext context, Person me) =>
      sharePerson(context, me, sub: 'Your public profile');

  void _item(
    BuildContext context,
    Person owner,
    Work w,
  ) => showActions(context, w.title, [
    (
      KIcons.eye,
      'Open',
      null,
      () =>
          context.push('/c/work-full', extra: WorkSelection(w, author: owner)),
    ),
    (KIcons.share, 'Share', null, () => _share(context, owner)),
    (
      KIcons.trash2,
      'Remove from portfolio',
      'It leaves your profile',
      () async {
        final yes = await confirm(
          context,
          title: 'Remove this work?',
          sub: 'Brands will no longer see it on your profile.',
          action: 'Remove',
          quiet: true,
        );
        if (!yes || !context.mounted) return;
        final done = await worked(
          context.read<ProfileRepository>().editOwner(
            Role.creator,
            (current) => current.edited(
              portfolio: [
                for (final item in current.portfolio)
                  if ((item.photo, item.title, item.link) !=
                      (w.photo, w.title, w.link))
                    item,
              ],
            ),
          ),
        );
        if (done && context.mounted) toast(context, 'Removed from portfolio');
      },
    ),
  ]);
}

/// Public page of a creator or a brand.
class PersonView extends StatefulWidget {
  const PersonView(this.id, {super.key});

  final String id;

  @override
  State<PersonView> createState() => _PersonViewState();
}

class _PersonViewState extends State<PersonView> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => LoadPage<PublicProfile>(
    key: ValueKey(widget.id),
    load: () => context.read<ProfileRepository>().publicProfile(widget.id),
    placeholder: PublicProfile(
      Sample.people.firstWhere(
        (p) => p.id == widget.id,
        orElse: () => Sample.alice,
      ),
    ),
    builder: (context, profile, loader) {
      final p = profile.person;
      final role = context.read<Session>().role;
      final home = context.read<Session>().home;
      final hires = role == Role.brand && !p.isBrand;
      final preview = role == Role.admin;
      final creatorPreview = preview && !p.isBrand;
      void share() => sharePerson(context, p);
      return CoverPage(onRefresh: loader.load, [
        if (preview)
          Semantics(
            header: true,
            child: KText('Public profile preview', b(18)),
          ),
        ProfileCover(
          p,
          photo: p.cover ?? p.photo,
          onMore: () => reportSheet(context, p.id),
          onShare: hires || creatorPreview ? share : null,
          shareBeside: creatorPreview,
          buttons: [
            if (hires) Btn('Invite', () => inviteSheet(context, p)),
            if (preview || (role != null && p.isBrand != (role == Role.brand)))
              Btn(
                'Message',
                () => context.push('$home/chats/${p.id}'),
                kind: hires ? BtnKind.glass : BtnKind.primary,
              ),
            if (!hires && !creatorPreview)
              Btn('Share', share, kind: BtnKind.glass),
          ],
        ),
        StatRow(profile.metrics),
        if (p.isBrand) ...[
          KCard(title: 'About', [
            KText(p.bio, r(14)),
            if (p.website != null)
              LinkRow(
                p.website!,
                sub: 'Website',
                icon: KIcons.globe,
                onTap: () => openPublicWebsite(context, p.website!),
              ),
            LinkRow(
              'Reviews',
              icon: KIcons.star,
              sub: switch (profile.metric('Rating')) {
                'New' => 'No reviews yet',
                final rating? => '$rating out of 5',
                null => 'Rating unavailable',
              },
            ),
          ]),
          if (profile.openCampaigns.isNotEmpty)
            KText('Open campaigns', b(18))
          else
            KText('No open campaigns yet', r(15), color: context.k.muted),
          MoreList([
            for (final c in profile.openCampaigns)
              CampaignCard(
                c,
                onTap: () => context.push(
                  role == null
                      ? '/guest/campaigns/${c.id}'
                      : role == Role.creator
                      ? '/c/campaigns/${c.id}'
                      : '$home/public/${c.id}',
                ),
                onMore: () => campaignOptions(context, c),
              ),
          ]),
        ] else ...[
          GlassTabs(
            const ['Portfolio', 'Stats', 'Reviews'],
            _tab,
            (i) => setState(() => _tab = i),
          ),
          Arrive(_tab, switch (_tab) {
            0 when creatorPreview && p.portfolio.isEmpty => KCard([
              KText('No public portfolio available', r(14)),
            ]),
            0 => WorkGrid(
              p.portfolio,
              (w) => context.push(
                '${home == '/welcome' ? '/guest' : home}/work-full',
                extra: WorkSelection(w, author: p),
              ),
            ),
            1 => KCard(title: 'Audience', [
              Fact('Followers', profile.metric('Followers') ?? 'Unavailable'),
              Fact('Engagement rate', profile.metric('ER') ?? 'Unavailable'),
            ]),
            _ =>
              profile.reviews.isEmpty
                  ? KCard([KText('No public reviews available', r(14))])
                  : VStack(14, [
                      for (final x in profile.reviews) ReviewCard(x),
                    ]),
          }),
        ],
      ]);
    },
  );
}

class ReviewCard extends StatelessWidget {
  const ReviewCard(this.review, {super.key});

  final Review review;

  @override
  Widget build(BuildContext context) =>
      KCard(padding: const EdgeInsets.all(6), gap: 0, [
        Photo(
          review.photo,
          height: 170,
          radius: 28,
          shade: Shades.tile,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassBadge(review.stars.toStringAsFixed(1)),
              const Spacer(),
              KText(review.title, b(17), color: Colors.white),
              KText(review.person, m(12), color: const Color(0xCCFFFFFF)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: VStack(10, align: CrossAxisAlignment.start, [
            Stars(review.stars),
            KText(review.text, r(15)),
          ]),
        ),
      ]);
}

class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 16});

  final double value, size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$value of 5 stars',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        for (var i = 0; i < 5; i++)
          KIcon(
            KIcons.starFill,
            size: size,
            color: i < value.round() ? Brand.green : context.k.quiet,
          ),
      ],
    ),
  );
}

class MyReviewsView extends StatelessWidget {
  const MyReviewsView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<FeedRepository>().reviews,
    placeholder: Sample.reviews,
    builder: (context, list, loader) => list.isEmpty
        ? KPage(
            title: 'Reviews',
            onRefresh: loader.load,
            children: const [
              EmptyState(
                photos: [Photos.joyce, Photos.ben, Photos.jack],
                title: 'No reviews yet',
                sub: 'Brands can review you after they approve your work.',
              ),
            ],
          )
        : _page(context, list, loader),
  );

  /// How many campaigns got each number of stars, and the average. The design
  /// counts more campaigns than it shows reviews for.
  static ({String average, List<(int, int)> stars, int count}) _sum(
    BuildContext context,
    List<Review> list,
  ) => isSample(context)
      ? (
          average: '4.9',
          stars: const [(5, 10), (4, 1), (3, 0), (2, 0), (1, 0)],
          count: 11,
        )
      : (
          average: (list.fold(0.0, (a, r) => a + r.stars) / list.length)
              .toStringAsFixed(1),
          stars: [
            for (var n = 5; n > 0; n--)
              (n, list.where((r) => r.stars.round() == n).length),
          ],
          count: list.length,
        );

  Widget _page(
    BuildContext context,
    List<Review> list,
    Loader<List<Review>> loader,
  ) {
    final sum = _sum(context, list);
    return KPage(
      title: 'Reviews',
      onRefresh: loader.load,
      children: [
        KCard([
          Row(
            spacing: 24,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  KText(sum.average, amount(46)),
                  Stars(double.parse(sum.average), size: 14),
                  KText(
                    sum.count == 1 ? '1 campaign' : '${sum.count} campaigns',
                    r(12),
                    color: context.k.muted,
                  ),
                ],
              ),
              Expanded(
                child: VStack(8, [
                  for (final (n, c) in sum.stars)
                    Row(
                      spacing: 8,
                      children: [
                        SizedBox(width: 10, child: KText('$n', b(12))),
                        Expanded(
                          child: Track(
                            c / sum.count,
                            height: 8,
                            bg: context.k.quiet,
                          ),
                        ),
                        SizedBox(
                          width: 16,
                          child: KText(
                            '$c',
                            r(12),
                            color: context.k.muted,
                            align: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                ]),
              ),
            ],
          ),
        ]),
        MoreList([for (final x in list) ReviewCard(x)]),
      ],
    );
  }
}

/// Three steps: names, about, what you make.
class EditProfileView extends StatefulWidget {
  const EditProfileView({super.key});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  int _step = 1;
  bool _busy = false;
  late final _owner = context.read<ProfileRepository>().ownerProfile(
    Role.creator,
  );
  late String _photo = _owner.photo, _name = _owner.name;
  late String _user = _owner.handle.replaceFirst(RegExp(r'^@'), '');
  late String _bio = _owner.bio, _city = _owner.city;
  late final Set<String> _makes = {..._owner.makes};

  /// The ones that are on offer, then any other the profile already has.
  late final _kinds = [
    for (final (p, n) in const [
      (Photos.coffee, 'Food'),
      (Photos.skincare, 'Beauty'),
      (Photos.laptop, 'Tech'),
      (Photos.goldenHour, 'Travel'),
      (Photos.handbags, 'Fashion'),
      (Photos.friends, 'Lifestyle'),
    ])
      (p, n),
    for (final n in _owner.makes)
      if (!const {
        'Food',
        'Beauty',
        'Tech',
        'Travel',
        'Fashion',
        'Lifestyle',
      }.contains(n))
        (Photos.reach, n),
  ];

  void _to(int s) => setState(() => _step = s);

  @override
  Widget build(BuildContext context) => StepBack(
    step: _step,
    onStep: _to,
    child: switch (_step) {
      1 => StepPage(
        key: const ValueKey(1),
        step: 1,
        of: 3,
        title: 'How brands see you',
        sub: 'Your photo and names.',
        next: 'Continue',
        enabled: _name.trim().isNotEmpty && _user.trim().length > 2,
        onNext: () => _to(2),
        children: [
          Column(
            spacing: 14,
            children: [
              Photo(_photo, width: 132, height: 132, radius: 44),
              SmallBtn('Change photo', () async {
                final p = await choosePhoto(context);
                if (mounted && p != null) setState(() => _photo = p);
              }, kind: BtnKind.outline),
            ],
          ),
          Field(
            'Display name',
            icon: KIcons.profile,
            value: _name,
            onChanged: (v) => setState(() => _name = v),
          ),
          Field(
            'Username',
            icon: KIcons.profile,
            value: _user,
            onChanged: (v) => setState(() => _user = v),
          ),
        ],
      ),
      2 => StepPage(
        key: const ValueKey(2),
        step: 2,
        of: 3,
        title: 'A little about you',
        sub: 'Two lines are enough.',
        next: 'Continue',
        onNext: () => _to(3),
        onBack: () => _to(1),
        children: [
          Field(
            'Location',
            icon: KIcons.location,
            value: _city,
            onTap: () async {
              final c = await pickLocation(context, _city);
              if (c != null) setState(() => _city = c);
            },
          ),
          Field('Bio', value: _bio, lines: 4, onChanged: (v) => _bio = v),
        ],
      ),
      _ => StepPage(
        key: const ValueKey(3),
        step: 3,
        of: 3,
        title: 'What do you make?',
        sub: 'Campaigns you see first come from these.',
        next: 'Save changes',
        enabled: _makes.isNotEmpty,
        busy: _busy,
        onBack: () => _to(2),
        onNext: () async {
          setState(() => _busy = true);
          final done = await worked(
            context.read<ProfileRepository>().editOwner(
              Role.creator,
              (p) => p.edited(
                photo: _photo,
                name: _name,
                handle: '@${_user.trim().replaceFirst(RegExp(r'^@'), '')}',
                city: _city,
                bio: _bio,
                makes: _makes.toList(),
              ),
            ),
          );
          if (!mounted) return;
          setState(() => _busy = false);
          if (!done || !context.mounted) return;
          toast(context, 'Profile saved');
          goBack(context, '/c/profile');
        },
        children: [
          TileRow([
            for (final (p, n) in _kinds)
              PhotoTile(
                p,
                n,
                _makes.contains(n),
                height: 132,
                () => setState(
                  () => _makes.contains(n) ? _makes.remove(n) : _makes.add(n),
                ),
              ),
          ]),
        ],
      ),
    },
  );
}

String creatorPriceLabel(Person person) => switch (person.priceRange) {
  (final low, final high) => 'TSH ${short(low)} – ${short(high)}',
  null => 'Unavailable',
};

class PriceRangeView extends StatefulWidget {
  const PriceRangeView({super.key});

  @override
  State<PriceRangeView> createState() => _PriceRangeViewState();
}

class _PriceRangeViewState extends State<PriceRangeView> {
  late final _owner = context.read<ProfileRepository>();
  late final _initial =
      _owner.ownerProfile(Role.creator).priceRange ?? (50000, 2000000);
  late RangeValues _v = RangeValues(
    _initial.$1.toDouble(),
    _initial.$2.toDouble(),
  );
  late final _from = TextEditingController(text: MoneyText.group(_initial.$1));
  late final _to = TextEditingController(text: MoneyText.group(_initial.$2));
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _input(String _) {
    final low = int.tryParse(_from.text.replaceAll(',', ''));
    final high = int.tryParse(_to.text.replaceAll(',', ''));
    setState(() {
      _error =
          low == null ||
              high == null ||
              low < 50000 ||
              high > 2000000 ||
              low > high
          ? 'Enter an ordered range from TSH 50,000 to 2,000,000.'
          : low % 50000 != 0 || high % 50000 != 0
          ? 'Use increments of TSH 50,000.'
          : null;
      if (_error == null) _v = RangeValues(low!.toDouble(), high!.toDouble());
    });
  }

  void _drag(RangeValues values) {
    setState(() {
      _error = null;
      _v = values;
      _from.text = MoneyText.group(values.start.round());
      _to.text = MoneyText.group(values.end.round());
    });
  }

  Future<void> _save() async {
    if (_saving || _error != null) return;
    setState(() => _saving = true);
    try {
      await _owner.editOwner(
        Role.creator,
        (p) => p.edited(priceRange: (_v.start.round(), _v.end.round())),
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        // The app said why already when the API refused.
        if (e is! ApiException && e is! OfflineException) {
          toast(context, 'Could not save your price range. Try again.');
        }
      }
      return;
    }
    if (!mounted) return;
    toast(context, 'Saved');
    goBack(context, '/c/settings');
  }

  @override
  Widget build(BuildContext context) {
    final from = _v.start.round(), to = _v.end.round();
    return KPage(
      title: 'Price range',
      gap: 20,
      footer: [
        Btn(
          'Save price range',
          _save,
          enabled: _error == null && !_saving,
          busy: _saving,
        ),
      ],
      children: [
        VStack(8, [
          KText('What do you charge?', h(32)),
          KText(
            'Shown on Discover, so brands with the right budget find you.',
            r(16),
            color: context.k.tintText,
          ),
        ]),
        KCard(gap: 4, padding: const EdgeInsets.all(26), [
          Center(child: KText('${short(from)} – ${short(to)}', h(40))),
          Center(
            child: KText('TSH per campaign', r(14), color: context.k.muted),
          ),
        ]),
        VStack(12, [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              KText('Range', b(14)),
              KText(
                'TSH ${short(from)} – ${short(to)}',
                b(14),
                color: context.k.tintText,
              ),
            ],
          ),
          PriceRange(_v, 50000, 2000000, _drag, label: 'price', step: 50000),
        ]),
        FromTo(
          from: AmountParty(
            'From',
            'Lowest price',
            controller: _from,
            onChanged: _input,
          ),
          to: AmountParty(
            'To',
            'Highest price',
            controller: _to,
            onChanged: _input,
          ),
        ),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: KText(_error!, r(13), color: context.k.amberText),
          ),
      ],
    );
  }
}

class AddWorkView extends StatefulWidget {
  const AddWorkView({super.key});

  @override
  State<AddWorkView> createState() => _AddWorkViewState();
}

class _AddWorkViewState extends State<AddWorkView> {
  final List<String> _photos = [];
  String _title = '', _link = '';
  bool _saving = false;

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Add work',
    gap: 20,
    footer: [
      Btn(
        'Add to portfolio',
        () async {
          if (_saving) return;
          setState(() => _saving = true);
          final done = await worked(
            context.read<ProfileRepository>().editOwner(
              Role.creator,
              (person) => person.edited(
                portfolio: [
                  Work(
                    _photos.first,
                    '',
                    title: _title.trim(),
                    files: List.unmodifiable(_photos),
                    link: _link.trim(),
                  ),
                  ...person.portfolio,
                ],
              ),
            ),
          );
          if (!context.mounted) return;
          if (!done) return setState(() => _saving = false);
          toast(context, 'Added to portfolio');
          context.go('/c/profile');
        },
        enabled: _title.trim().isNotEmpty && _photos.isNotEmpty,
        busy: _saving,
      ),
    ],
    children: [
      for (final (index, photo) in _photos.indexed)
        Row(
          spacing: 8,
          children: [
            Expanded(child: Photo(photo, height: 140, radius: 28)),
            RoundBtn(
              KIcons.x,
              () => setState(() => _photos.removeAt(index)),
              label: 'Remove item ${index + 1}',
            ),
          ],
        ),
      UploadBox('Add', 'Photo or video', icon: KIcons.galleryAdd, () async {
        final result = await choosePhoto(
          context,
          title: 'Add to portfolio',
          use: FileUse.media,
        );
        if (mounted && result != null) setState(() => _photos.add(result));
      }),
      Field(
        'Title',
        icon: KIcons.edit2,
        hint: 'Breakfast at my mum’s house',
        onChanged: (v) => setState(() => _title = v),
      ),
      Field(
        'Link (optional)',
        onChanged: (v) => _link = v,
        icon: KIcons.link,
        hint: 'instagram.com/reel/…',
      ),
      KText(
        'Brands see your portfolio when they read a proposal.',
        r(14),
        color: context.k.muted,
      ),
    ],
  );
}

/// Followers over time, accounts, audience and best posts.
class InsightsView extends StatefulWidget {
  const InsightsView({super.key});

  @override
  State<InsightsView> createState() => _InsightsViewState();
}

typedef _Growth = ({
  String change,
  List<(String, double)> bars,
  List<String> notes,
});

class _InsightsViewState extends State<InsightsView> {
  String _period = '6 months';

  static const _Growth _designed = (
    change: '+12% since July',
    bars: [
      ('Jul', .44),
      ('Aug', .5),
      ('Sep', .57),
      ('Oct', .65),
      ('Nov', .81),
      ('Dec', 1),
    ],
    notes: ['', '+3%', '+4%', '+5%', '+9%'],
  );

  /// Up to six moments of the chosen time, each with its last count.
  _Growth _growth(List<(DateTime, int)> all) {
    final now = DateTime.now();
    final from = switch (_period) {
      '7 days' => now.subtract(const Duration(days: 7)),
      '30 days' => now.subtract(const Duration(days: 30)),
      '90 days' => now.subtract(const Duration(days: 90)),
      '6 months' => DateTime(now.year, now.month - 5),
      _ => DateTime(now.year),
    };
    final days = all.where((d) => !d.$1.isBefore(from)).toList();
    if (days.length < 2) {
      return (
        change: 'Growth shows after a few days',
        bars: const [],
        notes: const [],
      );
    }
    final months = _period == '6 months' || _period == 'This year';
    final Iterable<(String, int)> picked;
    if (months) {
      picked = {for (final (d, n) in days) shortDay(d).split(' ').last: n}
          .entries
          .map((e) => (e.key, e.value));
    } else {
      final step = max(1, (days.length / 6).ceil());
      picked = [
        for (var i = days.length - 1; i >= 0; i -= step)
          (shortDay(days[i].$1), days[i].$2),
      ].reversed;
    }
    final list = picked.toList();
    final shown = list.sublist(max(0, list.length - 6));
    final top = shown.map((x) => x.$2).reduce(max);
    String change(int a, int b) {
      if (a == 0) return '';
      final c = ((b - a) * 100 / a).round();
      return '${c > 0 ? '+' : ''}$c%';
    }

    final whole = change(days.first.$2, days.last.$2);
    return (
      change: whole.isEmpty ? '' : '$whole since ${shortDay(days.first.$1)}',
      bars: [for (final (l, n) in shown) (l, top == 0 ? 0 : n / top)],
      notes: [
        '',
        for (var i = 1; i < shown.length - 1; i++)
          change(shown[i - 1].$2, shown[i].$2),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LoadPage<CreatorInsights>(
    load: context.read<ProfileRepository>().insights,
    placeholder: const CreatorInsights(
      accounts: Sample.accounts,
      followers: '34.2K',
      er: '6.8%',
    ),
    builder: (context, v, loader) {
      final sample = isSample(context) || Skeleton.of(context);
      final growth = sample ? _designed : _growth(v.history);
      final on = v.accounts.where((a) => a.connected).toList();
      if (on.isEmpty) {
        return KPage(
          title: 'Insights',
          children: [
            EmptyState(
              photos: const [Photos.joyce, Photos.ben, Photos.jack],
              title: 'Show your numbers',
              sub: 'Connect at least one account and your followers and engagement show here.',
              action: 'Connect an account',
              onAction: () => context.push('/c/socials'),
            ),
          ],
        );
      }
      return KPage(
        title: 'Insights',
        onRefresh: loader.load,
        action: RoundBtn(
          KIcons.refresh,
          () async {
            await loader.load();
            if (!context.mounted || loader.failed) return;
            toast(context, 'Numbers updated', icon: KIcons.refresh);
          },
          label: 'Update numbers',
          glass: true,
        ),
        children: [
          StatRow([(v.followers, 'Total followers'), (v.er, 'Avg ER')]),
          KCard(color: Brand.green, [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: VStack(2, align: CrossAxisAlignment.start, [
                    KText('Followers', b(14), color: Colors.black),
                    KText(v.followers, h(32), color: Colors.black),
                    KText(growth.change, r(12), color: Brand.forest),
                  ]),
                ),
                PeriodPill(_period, () async {
                  final p = await pickOne(
                    context,
                    'Show results for',
                    const [
                      '7 days',
                      '30 days',
                      '90 days',
                      '6 months',
                      'This year',
                    ],
                    (s) => s,
                    _period,
                  );
                  if (mounted && p != null) setState(() => _period = p);
                }),
              ],
            ),
            if (growth.bars.length > 1)
              BarsChart(
                growth.bars,
                v.followers,
                height: 200,
                notes: growth.notes,
              ),
          ]),
          const MyVideosCard(),
          RowsCard(title: 'By account', gap: 14, [
            for (final a in on)
              LinkRow(
                a.platform.label,
                sub: 'ER ${a.er}',
                icon: a.platform.icon,
                onTap: () => context.push('/c/socials'),
                trailing: KText(a.followers!, b(16)),
              ),
            LinkRow(
              'Manage accounts',
              icon: KIcons.plus,
              onTap: () => context.push('/c/socials'),
            ),
          ]),
          // The platforms don't say where followers live.
          if (sample) ...[
            KText('Where your audience is', b(18)),
            const AudienceStack([
              ('Dar es Salaam', '62%'),
              ('Arusha', '24%'),
              ('Mwanza', '14%'),
            ]),
          ],
          if (v.top.isNotEmpty) KText('Top posts', b(18)),
          for (var i = 0; i < v.top.length; i += 2)
            Row(
              spacing: 10,
              children: [
                for (final w in v.top.skip(i).take(2))
                  Expanded(
                    child: Tap(
                      label:
                          '${w.title}, ${w.likes} likes · ${w.comments} comments',
                      onTap: () => w.link.isNotEmpty
                          ? openPublicWebsite(context, w.link)
                          : context.push(
                              '/c/work-full',
                              extra: WorkSelection(
                                w,
                                author: context
                                    .read<ProfileRepository>()
                                    .ownerProfile(Role.creator),
                              ),
                            ),
                      child: PhotoCaption(
                        w.photo,
                        w.title,
                        '${w.likes} likes · ${w.comments} comments',
                        height: 190,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
    },
  );
}

/// Photo with a title and a line at the bottom.
class PhotoCaption extends StatelessWidget {
  const PhotoCaption(
    this.photo,
    this.title,
    this.sub, {
    super.key,
    this.height = 170,
    this.radius = 28,
    this.badge,
  });

  final String photo, title, sub;
  final double height, radius;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => Photo(
    photo,
    height: height,
    radius: radius,
    shade: Shades.tile,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        ?badge,
        const Spacer(),
        KText(title, b(17), color: Colors.white, max: 2),
        KText(sub, m(12), color: const Color(0xCCFFFFFF), max: 1),
      ],
    ),
  );
}

/// Overlapping coloured cards with a share each.
class AudienceStack extends StatelessWidget {
  const AudienceStack(this.parts, {super.key});

  final List<(String, String)> parts;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SizedBox(
      height: 80.0 * parts.length + 4,
      child: Stack(
        children: [
          for (final (i, (name, share)) in parts.indexed)
            Positioned(
              top: 80.0 * i,
              left: 0,
              right: 0,
              child: Container(
                height: i == parts.length - 1 ? 84 : 106,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
                alignment: Alignment.topCenter,
                decoration: BoxDecoration(
                  color: Skeleton.of(context)
                      ? k.card
                      : [Brand.green, k.quietStrong, k.inkFill][i % 3],
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    KText(
                      share,
                      h(32),
                      color: [Colors.black, k.ink, k.onInk][i % 3],
                    ),
                    KText(
                      name,
                      b(14),
                      color: [Colors.black, k.ink, k.onInk][i % 3],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Followers and ER brands see.
class SocialAccountsView extends StatelessWidget {
  const SocialAccountsView({super.key});

  @override
  Widget build(BuildContext context) => SocialsScope(
    child: KPage(
      title: 'Social accounts',
      children: [
        KText(
          'Brands see these followers and ER on your profile. Use public accounts.',
          r(14),
          color: context.k.muted,
        ),
        const SocialCards(),
      ],
    ),
  );
}
