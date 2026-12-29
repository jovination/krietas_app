import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../data/services/sample_earn.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/earn_repository.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../guest/views/guest_views.dart';
import 'home_sections.dart';

typedef _Home = ({
  CreatorHomeData data,
  List<EarnCampaign> earn,
  Set<String> sent,
  List<GrowthTip> tips,
  Invites? invites,
});

class CreatorHomeView extends StatelessWidget {
  const CreatorHomeView({super.key});

  static Future<_Home> Function() _load(
    FeedRepository feed,
    EarnRepository earn,
    AccountRepository account,
  ) => () async {
    // Asked for together, because this page opens first.
    final data = feed.creatorHome(), tips = feed.tips();
    final invites = account
        .invites(Role.creator)
        .then<Invites?>((v) => v, onError: (_) => null);
    await Future.wait([data, tips, invites]);
    final sent = {for (final v in await earn.myEarnVideos()) v.campaignId};
    // Campaigns that can still be joined come first.
    final open = [
      for (final c in await earn.earnCampaigns())
        if (c.stage == EarnStage.open && (!c.full || sent.contains(c.id))) c,
    ];
    return (
      data: await data,
      earn: [
        ...open.where((c) => !sent.contains(c.id)),
        ...open.where((c) => sent.contains(c.id)),
      ],
      sent: sent,
      tips: await tips,
      invites: await invites,
    );
  };

  /// Leaves out sections that have nothing in them.
  static bool Function(FeedItem) _filled(_Home home) =>
      (item) => switch (item) {
        SectionItem(:final section) => switch (section) {
          HomeSection.earn => home.earn.isNotEmpty,
          HomeSection.tips => home.tips.isNotEmpty,
          HomeSection.newBrands => home.data.newBrands.isNotEmpty,
          HomeSection.share =>
            (home.invites?.open ?? false) && home.invites!.link.isNotEmpty,
        },
        _ => true,
      };

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.creator,
    index: 1,
    child: LoadPage<_Home>(
      keep: true,
      load: _load(context.read(), context.read(), context.read()),
      placeholder: (
        data: Sample.creatorHome,
        earn: SampleEarn.campaigns.take(2).toList(),
        sent: const {},
        tips: SampleEarn.tips,
        invites: SampleEarn.creatorInvites,
      ),
      builder: (context, home, loader) => KPage(
        glow: true,
        bottomSpace: Room.bar,
        top: const HomeBar(Role.creator),
        onRefresh: loader.load,
        children: [
          Stories(home.data.stories),
          GlassTabs(const ['For you', 'Campaigns', 'My work'], 0, (i) {
            if (i == 1) context.push('/c/campaigns');
            if (i == 2) context.push('/c/applications');
          }),
          if (home.data.next.isNotEmpty) NextForYou(home.data.next),
          for (final item in home.data.feed.where(_filled(home)))
            switch (item) {
              PostItem() => PostCard(
                item,
                onTap: () => context.push(
                  '/c/work-full',
                  extra: WorkSelection(
                    Work(
                      item.photo,
                      item.likes,
                      title: item.caption,
                      comments: item.comments,
                    ),
                    author: item.author,
                    platform: item.platform,
                  ),
                ),
                onAuthor: () => context.push('/people/${item.author.id}'),
                onMore: () => postOptions(context, item.author),
              ),
              CampaignItem(:final campaign) => CampaignCard(
                campaign,
                onTap: () => context.push('/c/campaigns/${campaign.id}'),
                onMore: () => campaignOptions(context, campaign),
              ),
              SectionItem(:final section) => switch (section) {
                HomeSection.earn => EarnCarousel(home.earn, home.sent),
                HomeSection.tips => TipsCard(home.tips),
                HomeSection.newBrands => NewBrandsCard(home.data.newBrands),
                HomeSection.share => ShareEarnCard(home.invites!),
              },
              PhotoSetItem() => PhotoSetCard(
                item,
                onAuthor: () => context.push('/people/${item.author.id}'),
                onPhoto: (photo) => context.push(
                  '/c/work-full',
                  extra: WorkSelection(
                    Work(photo, '', title: item.caption),
                    author: item.author,
                  ),
                ),
              ),
            },
        ],
      ),
    ),
  );
}

/// Discover button and the brands with news.
class Stories extends StatelessWidget {
  const Stories(
    this.stories, {
    super.key,
    this.guest = false,
    this.discover = '/c/discover',
  });

  final String discover;

  final bool guest;

  final List<Story> stories;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 86 + MediaQuery.textScalerOf(context).scale(16),
    child: ListView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: Tap(
            label: 'Discover',
            onTap: () => context.push(guest ? '/guest/campaigns' : discover),
            child: Glass(
              lens: true,
              color: Theme.of(context).brightness == Brightness.light
                  ? const Color(0xB3FFFFFF)
                  : context.k.glass,
              line: Colors.transparent,
              radius: 25,
              width: 75,
              height: 80,
              child: const Center(child: KIcon(KIcons.compass2Fill, size: 24)),
            ),
          ),
        ),
        for (final s in stories) ...[
          const Gap(10),
          Tap(
            label: s.person.name,
            onTap: () => guest
                ? joinSheet(context)
                : context.push(
                    s.campaignId == null
                        ? '/people/${s.person.id}'
                        : '/c/campaigns/${s.campaignId}/story',
                  ),
            child: SizedBox(
              width: 75,
              child: Column(
                spacing: 4,
                children: [
                  Photo(
                    s.person.photo,
                    width: 75,
                    height: 80,
                    radius: 25,
                    border: Skeleton.of(context)
                        ? null
                        : s.fresh
                        ? Border.all(color: Brand.green, width: 3)
                        : Border.all(color: context.k.line),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 3,
                    children: [
                      Flexible(
                        child: KText(
                          s.shortName ?? s.person.name,
                          b(12),
                          max: 1,
                        ),
                      ),
                      if (s.person.verified)
                        const KIcon(
                          KIcons.verifiedFill,
                          size: 14,
                          color: Brand.green,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class NextForYou extends StatelessWidget {
  const NextForYou(this.steps, {super.key});

  final List<NextStep> steps;

  @override
  Widget build(BuildContext context) => KCard(title: 'Next for you', gap: 16, [
    for (final s in steps)
      Tap(
        label: '${s.title}, ${s.sub}',
        onTap: () => context.push(s.route),
        child: Row(
          spacing: 12,
          children: [
            s.photo == null
                ? const IconDot(KIcons.wallet, size: 44, iconSize: 18)
                : Photo(s.photo!, width: 44, height: 44, radius: 14),
            Expanded(child: TitleSub(s.title, s.sub, subSize: 13)),
            IconDot(
              switch (s.icon) {
                NextIcon.wallet => KIcons.moneySend,
                NextIcon.pay => KIcons.wallet,
                NextIcon.edit => KIcons.edit2,
                NextIcon.eye => KIcons.eye,
                NextIcon.plus => KIcons.plus,
                NextIcon.check => KIcons.check,
              },
              size: 44,
              iconSize: 20,
              bg: Brand.green,
              fg: Colors.black,
            ),
          ],
        ),
      ),
  ]);
}
