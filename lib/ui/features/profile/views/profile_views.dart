import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/post_link.dart';
import '../../../core/kit.dart';
import '../../brand/views/work_review_views.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../earn/views/earn_creator_views.dart';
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
                  : const Gap(Room.round),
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
            dots(
              {
                person.isBrand ? person.name : person.handle,
                if (person.isBrand) person.handle,
                person.city,
                person.about.split(' · ').first,
              }.toList(),
            ),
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
                  iconSize: 22,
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
                      child: _WorkTile(work[j]),
                    ),
            ),
        ],
      ),
  ]);
}

class _WorkTile extends StatelessWidget {
  const _WorkTile(this.work, {this.height = 210});

  final Work work;
  final double height;

  @override
  Widget build(BuildContext context) {
    // Only a link is known, so the play button stands on black.
    final bare = work.photo.isEmpty && !Skeleton.of(context);
    final on = bare ? PostLink.of(work.link)?.platform.icon : null;
    final pill = work.likes.isNotEmpty
        ? [
            const KIcon(KIcons.heartFill, size: 14, color: Colors.white),
            KText(work.likes, b(12), color: Colors.white),
          ]
        : [if (on != null) KIcon(on, size: 16, color: Colors.white)];
    final over = Stack(
      children: [
        if (bare)
          Center(
            child: KIcon(
              playsHere(work.link) ? KIcons.playFill : KIcons.link,
              size: 32,
              color: Brand.green,
            ),
          ),
        if (isPublicVideo(work.photo))
          const Center(
            child: KIcon(KIcons.playFill, size: 32, color: Colors.white),
          ),
        if (pill.isNotEmpty)
          Align(
            alignment: Alignment.bottomLeft,
            child: Glass.photo(
              lens: false,
              radius: 30,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: pill,
              ),
            ),
          ),
      ],
    );
    if (!bare) {
      return Photo(
        work.photo,
        height: height,
        radius: 28,
        padding: const EdgeInsets.all(12),
        child: over,
      );
    }
    return Container(
      height: height,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(28),
      ),
      child: over,
    );
  }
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

typedef _Mine = ({Person me, List<AccountPosts>? posts});

class MyProfileView extends StatefulWidget {
  const MyProfileView({super.key});

  @override
  State<MyProfileView> createState() => _MyProfileViewState();
}

class _MyProfileViewState extends State<MyProfileView> {
  int _tab = 0;
  Platform? _platform;

  static Future<_Mine> Function() _load(ProfileRepository r) => () async {
    final me = r.me(Role.creator);
    // The profile still opens when the platforms can't be read.
    final posts = r.topPosts().then<List<AccountPosts>?>(
      (v) => v,
      onError: (_) => null,
    );
    return (me: await me, posts: await posts);
  };

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.creator,
    index: 2,
    child: LoadPage<_Mine>(
      keep: true,
      load: _load(context.read()),
      placeholder: (
        me: Sample.jovination,
        posts: [
          (platform: Platform.instagram, posts: Sample.jovination.portfolio),
          (platform: Platform.tiktok, posts: Sample.otherPosts),
        ],
      ),
      builder: (context, v, loader) =>
          _page(context, v.me, v.posts, loader.load),
    ),
  );

  Widget _page(
    BuildContext context,
    Person me,
    List<AccountPosts>? posts,
    Future<void> Function() refresh,
  ) => CoverPage(onRefresh: refresh, [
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
      0 => _posts(context, me, posts),
      1 when me.portfolio.isEmpty => _Start(
        'Show your best work',
        'Brands see it with your proposal.',
        'Add work',
        () => context.push('/c/portfolio/add'),
      ),
      1 => WorkGrid(me.portfolio, (w) => _item(context, me, w)),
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
            sub: switch (me.stats.where((s) => s.$2 == 'Rating').firstOrNull) {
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
  ]);

  /// The best posts of one account at a time.
  Widget _posts(BuildContext context, Person me, List<AccountPosts>? all) {
    if (all == null) {
      return _Start(
        'We couldn’t load your posts',
        'Pull down to try again.',
        'Social accounts',
        () => context.push('/c/socials'),
      );
    }
    if (all.isEmpty) {
      return _Start(
        'Show your posts',
        'Connect an account and your best posts show here.',
        'Connect an account',
        () => context.push('/c/socials'),
      );
    }
    final on = all.firstWhere(
      (a) => a.platform == _platform,
      orElse: () =>
          all.firstWhere((a) => a.posts.isNotEmpty, orElse: () => all.first),
    );
    return VStack(14, [
      ChipRow(
        items: [for (final a in all) a.platform],
        value: on.platform,
        label: (p) => p.label,
        icon: (p) => p.icon,
        onChanged: (p) => setState(() => _platform = p),
      ),
      if (on.posts.isEmpty)
        _Start(
          'No posts yet',
          'Your ${on.platform.label} posts show here after the next update.',
          'Social accounts',
          () => context.push('/c/socials'),
        )
      else
        WorkGrid(
          on.posts,
          (w) => w.link.isNotEmpty
              ? openPost(context, w.link, photo: w.photo, title: w.title)
              : context.push(
                  '/c/work-full',
                  extra: WorkSelection(w, author: me, platform: on.platform),
                ),
        ),
    ]);
  }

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

/// Says what belongs here and opens the page that starts it.
class _Start extends StatelessWidget {
  const _Start(this.title, this.sub, this.action, this.onAction);

  final String title, sub, action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => KCard(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 30),
    gap: 8,
    [
      Center(child: KText(title, b(18), align: TextAlign.center)),
      Center(
        child: KText(
          sub,
          r(14),
          color: context.k.muted,
          align: TextAlign.center,
        ),
      ),
      const Gap(4),
      Center(child: SmallBtn(action, onAction, kind: BtnKind.primary)),
    ],
  );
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
    quick: true,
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
      if (role == Role.creator &&
          !p.isBrand &&
          p.id !=
              context.read<ProfileRepository>().ownerProfile(Role.creator).id) {
        // Creators don't see each other until collabs.
        return KPage(
          title: 'Profile',
          children: [
            EmptyState(
              photos: const [Photos.joyce, Photos.ben, Photos.jack],
              title: 'Only brands can open this',
              sub: 'Look for brands and their campaigns instead.',
              action: 'Discover brands',
              onAction: () => context.go('/c/discover'),
            ),
          ],
        );
      }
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
          onMore: () => personOptions(context, p),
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
                shortSite(p.website!),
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
            0 => _PublicWork(profile),
            1 => _PublicStats(profile),
            _ =>
              profile.reviews.isEmpty
                  ? KCard([KText('No public reviews available', r(14))])
                  : VStack(14, [
                      _RatingCard(profile),
                      for (final x in profile.reviews)
                        ReviewCard(x, small: true),
                    ]),
          }),
        ],
      ]);
    },
  );
}

/// What a creator made: the work they chose, then the best posts of each
/// account.
class _PublicWork extends StatefulWidget {
  const _PublicWork(this.profile);

  final PublicProfile profile;

  @override
  State<_PublicWork> createState() => _PublicWorkState();
}

class _PublicWorkState extends State<_PublicWork> {
  Platform? _on;

  void _open(Work w) {
    if (w.link.isNotEmpty && (_on != null || w.photo.isEmpty)) {
      openPost(context, w.link, photo: w.photo, title: w.title);
      return;
    }
    final home = context.read<Session>().home;
    context.push(
      '${home == '/welcome' ? '/guest' : home}/work-full',
      extra: WorkSelection(w, author: widget.profile.person, platform: _on),
    );
  }

  @override
  Widget build(BuildContext context) {
    final best = widget.profile.person.portfolio;
    final posts = widget.profile.posts;
    if (best.isEmpty && posts.isEmpty) {
      return KCard([KText('No public portfolio available', r(14))]);
    }
    final shown = [
      if (best.isNotEmpty) null,
      for (final a in posts) a.platform,
    ];
    if (!shown.contains(_on)) _on = shown.first;
    return VStack(14, [
      if (posts.isNotEmpty)
        ChipRow<Platform?>(
          items: shown,
          value: _on,
          label: (p) => p?.label ?? 'Best work',
          icon: (p) => p?.icon,
          onChanged: (p) => setState(() => _on = p),
        ),
      WorkGrid(
        _on == null ? best : posts.firstWhere((a) => a.platform == _on).posts,
        _open,
      ),
    ]);
  }
}

/// The numbers a brand needs before it invites a creator.
class _PublicStats extends StatelessWidget {
  const _PublicStats(this.profile);

  final PublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile.person;
    final sample = isSample(context) && profile.accounts.isNotEmpty;
    final facts = [
      if (p.priceRange != null) (creatorPriceLabel(p), 'Price range'),
      if (profile.averageViews case final views?) (views, 'Average views'),
    ];
    return VStack(14, [
      if (facts.isNotEmpty) StatRow(facts),
      if (sample || profile.history.length > 1)
        FollowersCard(
          profile.metric('Followers') ?? '—',
          profile.history,
          designed: sample,
        ),
      if (profile.accounts.isEmpty)
        KCard(title: 'Audience', [
          Fact('Followers', profile.metric('Followers') ?? 'Unavailable'),
          Fact('Engagement rate', profile.metric('ER') ?? 'Unavailable'),
        ])
      else
        RowsCard(title: 'Audience', gap: 14, [
          for (final a in profile.accounts)
            LinkRow(
              a.platform.label,
              sub: '${a.handle} · ER ${a.er}',
              icon: a.platform.icon,
              onTap: a.link == null
                  ? null
                  : () => openPublicWebsite(context, a.link!),
              trailing: KText(a.followers!, b(16)),
            ),
        ]),
      if (profile.top.isNotEmpty) ...[
        KText('Top posts', b(18)),
        TopPosts(profile.top, author: p),
      ],
      if (p.bio.isNotEmpty || p.makes.isNotEmpty)
        KCard(title: 'About', [
          if (p.bio.isNotEmpty) KText(p.bio, r(14)),
          if (p.makes.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in p.makes)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: context.k.quietStrong),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: KText(m, b(14)),
                  ),
              ],
            ),
        ]),
    ]);
  }
}

class _RatingCard extends StatelessWidget {
  const _RatingCard(this.profile);

  final PublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final n = profile.reviews.length;
    return KCard([
      Row(
        spacing: 16,
        children: [
          KText(profile.metrics[2].$1, h(40)),
          Expanded(
            child: KText(
              'From $n ${n == 1 ? 'review' : 'reviews'}',
              r(15),
              color: context.k.muted,
              align: TextAlign.end,
            ),
          ),
        ],
      ),
    ]);
  }
}

class ReviewCard extends StatelessWidget {
  const ReviewCard(this.review, {super.key, this.small = false});

  final Review review;

  /// A row with a round picture instead of the large photo.
  final bool small;

  @override
  Widget build(BuildContext context) => small
      ? KCard(gap: 12, [
          Row(
            spacing: 12,
            children: [
              Photo.round(review.photo, 44),
              Expanded(
                child: TitleSub(
                  review.title,
                  review.person.isEmpty ? null : review.person,
                ),
              ),
              Stars(review.stars),
            ],
          ),
          if (review.text.isNotEmpty) KText(review.text, r(15)),
        ])
      : KCard(padding: const EdgeInsets.all(6), gap: 0, [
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
    quick: true,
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
  (final low, final high) => 'TZS ${short(low)} – ${short(high)}',
  null => 'Unavailable',
};

class PriceRangeView extends StatelessWidget {
  const PriceRangeView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<Person>(
    load: () => context.read<ProfileRepository>().me(Role.creator),
    placeholder: Sample.jovination,
    builder: (context, me, _) =>
        _PriceRangeForm(me, key: ValueKey(Skeleton.of(context))),
  );
}

class _PriceRangeForm extends StatefulWidget {
  const _PriceRangeForm(this.me, {super.key});

  final Person me;

  @override
  State<_PriceRangeForm> createState() => _PriceRangeFormState();
}

class _PriceRangeFormState extends State<_PriceRangeForm> {
  late final _owner = context.read<ProfileRepository>();
  late final _initial = widget.me.priceRange ?? (50000, 2000000);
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
          ? 'Enter an ordered range from TZS 50,000 to 2,000,000.'
          : low % 50000 != 0 || high % 50000 != 0
          ? 'Use increments of TZS 50,000.'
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
            'Brands see this on Discover.',
            r(16),
            color: context.k.tintText,
          ),
        ]),
        KCard(gap: 4, padding: const EdgeInsets.all(26), [
          Center(child: KText('${short(from)} – ${short(to)}', h(40))),
          Center(
            child: KText('TZS per campaign', r(14), color: context.k.muted),
          ),
        ]),
        VStack(12, [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              KText('Range', b(14)),
              KText(
                'TZS ${short(from)} – ${short(to)}',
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
typedef _Growth = ({String change, List<(String, double)> points});

/// The green card with followers over time.
class FollowersCard extends StatefulWidget {
  const FollowersCard(
    this.followers,
    this.history, {
    super.key,
    this.designed = false,
  });

  final String followers;
  final List<(DateTime, int)> history;

  /// Shows the figures of the design instead of [history].
  final bool designed;

  @override
  State<FollowersCard> createState() => _FollowersCardState();
}

class _FollowersCardState extends State<FollowersCard> {
  String _period = '6 months';

  static const _Growth _designed = (
    change: '+12% since July',
    points: [
      ('Jul', .1),
      ('Aug', .19),
      ('Sep', .3),
      ('Oct', .42),
      ('Nov', .66),
      ('Dec', .95),
    ],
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
      return (change: 'Growth shows after a few days', points: const []);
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
    final counts = shown.map((x) => x.$2);
    final low = counts.reduce(min), high = counts.reduce(max);
    String change(int a, int b) {
      if (a == 0) return '';
      final c = ((b - a) * 100 / a).round();
      return '${c > 0 ? '+' : ''}$c%';
    }

    final whole = change(days.first.$2, days.last.$2);
    return (
      change: switch (whole) {
        '' => '',
        '0%' => 'No change since ${shortDay(days.first.$1)}',
        _ => '$whole since ${shortDay(days.first.$1)}',
      },
      // The line fills the card between the fewest and the most followers.
      points: [
        for (final (l, n) in shown)
          (l, high == low ? .5 : .1 + .85 * (n - low) / (high - low)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final growth = widget.designed ? _designed : _growth(widget.history);
    return KCard(color: Brand.green, [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: VStack(2, align: CrossAxisAlignment.start, [
              KText('Followers', b(14), color: Colors.black),
              KText(widget.followers, h(32), color: Colors.black),
              KText(growth.change, r(12), color: Brand.forest),
            ]),
          ),
          PeriodPill(_period, () async {
            final p = await pickOne(
              context,
              'Show results for',
              const ['7 days', '30 days', '90 days', '6 months', 'This year'],
              (s) => s,
              _period,
            );
            if (mounted && p != null) setState(() => _period = p);
          }),
        ],
      ),
      if (growth.points.length > 1)
        CurveChart(growth.points, widget.followers, height: 120),
    ]);
  }
}

class InsightsView extends StatelessWidget {
  const InsightsView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<CreatorInsights>(
    quick: true,
    load: context.read<ProfileRepository>().insights,
    placeholder: const CreatorInsights(
      accounts: Sample.accounts,
      followers: '34.2K',
      er: '6.8%',
    ),
    builder: (context, v, loader) {
      final sample = isSample(context) || Skeleton.of(context);
      final on = v.accounts.where((a) => a.connected).toList();
      if (on.isEmpty) {
        return KPage(
          title: 'Insights',
          children: [
            EmptyState(
              photos: const [Photos.joyce, Photos.ben, Photos.jack],
              title: 'Show your numbers',
              sub: 'Connect an account to see your numbers.',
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
          FollowersCard(v.followers, v.history, designed: sample),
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
          TopPosts(v.top),
        ],
      );
    },
  );
}

/// Posts two by two, each opening where it was posted.
class TopPosts extends StatelessWidget {
  const TopPosts(this.posts, {super.key, this.author});

  /// Whose posts these are, when they are not from the signed-in creator.
  final Person? author;

  final List<Work> posts;

  @override
  Widget build(BuildContext context) => VStack(10, [
    for (var i = 0; i < posts.length; i += 2)
      Row(
        spacing: 10,
        children: [
          for (final w in posts.skip(i).take(2))
            Expanded(
              child: Tap(
                label: '${w.title}, ${w.likes} likes · ${w.comments} comments',
                onTap: () => w.link.isNotEmpty
                    ? openPost(context, w.link, photo: w.photo, title: w.title)
                    : context.push(
                        context.read<Session>().home == '/welcome'
                            ? '/guest/work-full'
                            : '${context.read<Session>().home}/work-full',
                        extra: WorkSelection(
                          w,
                          author:
                              author ??
                              context.read<ProfileRepository>().ownerProfile(
                                Role.creator,
                              ),
                        ),
                      ),
                child: _WorkTile(w, height: 190),
              ),
            ),
        ],
      ),
  ]);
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
          'Brands see these numbers. Use public accounts.',
          r(14),
          color: context.k.muted,
        ),
        const SocialCards(),
      ],
    ),
  );
}
