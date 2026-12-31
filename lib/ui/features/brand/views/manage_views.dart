import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_brand.dart';
import '../../../../domain/models/brand.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/repositories/earn_repository.dart';
import '../../../../domain/repositories/mobile_money.dart';
import '../../../core/kit.dart';
import '../../creator_home/views/creator_home_view.dart';
import '../../earn/views/earn_create_views.dart';
import '../../earn/views/earn_review_views.dart';
import '../../earn/widgets/earn_parts.dart';
import '../../money/views/pay_from.dart';
import '../../money/views/payment_wait_view.dart';
import 'post_views.dart';

(String, Tone) stageBadge(CampaignStage s) => switch (s) {
  CampaignStage.open => ('Open', Tone.good),
  CampaignStage.progress => ('In progress', Tone.info),
  CampaignStage.review => ('In review', Tone.wait),
  CampaignStage.changes => ('Changes needed', Tone.wait),
  CampaignStage.draft => ('Draft', Tone.quiet),
  CampaignStage.closed => ('Closed', Tone.quiet),
};

class BrandHomeView extends StatelessWidget {
  const BrandHomeView({super.key});

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.brand,
    index: 1,
    child: LoadPage(
      keep: true,
      load: context.read<BrandRepository>().brandHome,
      placeholder: SampleBrand.home,
      builder: (context, d, loader) => KPage(
        glow: true,
        bottomSpace: Room.bar,
        top: const HomeBar(Role.brand),
        onRefresh: loader.load,
        children: [
          VStack(10, [
            KText('Your Creators', b(14)),
            Stories([
              for (final p in d.creators) Story(p),
            ], discover: '/b/discover'),
          ]),
          if (d.next.isNotEmpty) NextForYou(d.next),
          for (final c in d.campaigns)
            CampaignCard(
              c.campaign,
              onTap: () => context.push('/b/campaigns/${c.id}'),
              onMore: () => campaignActions(context, c),
            ),
          if (d.campaigns.isEmpty)
            EmptyState(
              photos: const [Photos.limeCase, Photos.fourPhones, Photos.alice],
              title: 'Post your first brief',
              sub: 'Creators apply once it is live. You choose who to hire.',
              action: 'Post a campaign',
              onAction: () => startCampaign(context),
            ),
        ],
      ),
    ),
  );
}

/// A hire campaign or one from Create and earn, in the same list.
typedef _Listed = ({
  List<(BrandCampaign, int)> hire,
  List<(EarnCampaign, int)> earn,
});

class BrandCampaignsView extends StatefulWidget {
  const BrandCampaignsView({super.key, this.earn = false});

  /// Opens on Create and earn.
  final bool earn;

  @override
  State<BrandCampaignsView> createState() => _BrandCampaignsViewState();
}

class _BrandCampaignsViewState extends State<BrandCampaignsView> {
  late String _show = widget.earn ? 'Create and earn' : 'All';

  Future<_Listed> Function() _load(BrandRepository repo, EarnRepository earn) =>
      () async => (
        hire: [
          for (final c in await repo.brandCampaigns())
            (c, (await repo.proposals(c.id)).where((p) => p.hired).length),
        ],
        earn: [
          for (final c in await earn.earnCampaigns())
            if (c.stage != EarnStage.closed)
              (
                c,
                (await earn.earnVideos(campaignId: c.id))
                    .where((v) => canDecide(Role.brand, v, c))
                    .length,
              ),
        ],
      );

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.brand,
    index: 1,
    child: LoadPage<_Listed>(
      keep: true,
      load: _load(context.read(), context.read()),
      placeholder: (
        hire: [for (final c in SampleBrand.campaigns) (c, 1)],
        earn: const [],
      ),
      builder: (context, listed, loader) {
        final all = listed.hire;
        final onlyEarn = _show == 'Create and earn';
        final earn = listed.earn
            .where(
              (x) => switch (_show) {
                'Open' => x.$1.stage == EarnStage.open,
                'In progress' => false,
                'Drafts' => x.$1.stage == EarnStage.draft,
                _ => true,
              },
            )
            .toList();
        final list = all
            .where((_) => !onlyEarn)
            .where(
              (x) => switch (_show) {
                'Open' => x.$1.stage == CampaignStage.open,
                'In progress' => x.$1.stage == CampaignStage.progress,
                'Drafts' => x.$1.stage == CampaignStage.draft,
                _ => true,
              },
            )
            .toList();
        return KPage(
          title: 'My campaigns',
          bottomSpace: Room.bar,
          onBack: () => goBack(context, '/b'),
          onRefresh: loader.load,
          action: RoundBtn(
            KIcons.plus,
            () => onlyEarn ? startEarn(context) : startCampaign(context),
            label: onlyEarn ? 'New Create and earn' : 'Post a campaign',
            glass: true,
          ),
          children: [
            ChipRow(
              items: const [
                'All',
                'Create and earn',
                'Open',
                'In progress',
                'Drafts',
              ],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (list.isEmpty && earn.isEmpty && !onlyEarn)
              EmptyState(
                photos: const [
                  Photos.limeCase,
                  Photos.fourPhones,
                  Photos.alice,
                ],
                title: all.isEmpty ? 'Post your first brief' : 'Nothing here',
                sub: 'Creators apply once it is live. You choose who to hire.',
                action: 'Post a campaign',
                onAction: () => startCampaign(context),
              ),
            MoreList([
              for (final (i, (c, hired)) in list.indexed) ...[
                if (i == 1) ..._earnCards(earn),
                SideCard(
                  photo: c.campaign.photo,
                  badge: StatusBadge(
                    stageBadge(c.stage).$1,
                    stageBadge(c.stage).$2,
                  ),
                  top: [KText(c.campaign.title, b(16), max: 1)],
                  mark: c.stage == CampaignStage.draft
                      ? DeleteMark(
                          () => deleteDraft(
                            context,
                            title: c.campaign.title,
                            delete: () => context
                                .read<BrandRepository>()
                                .deleteCampaign(c.id),
                          ),
                        )
                      : null,
                  bottom: _places(
                    hired,
                    c.places,
                    'hired',
                    c.stage == CampaignStage.open
                        ? '${c.applications} applications'
                        : c.note,
                  ),
                  onTap: () => context.push(
                    c.stage == CampaignStage.draft
                        ? '/b/post?from=${c.id}'
                        : '/b/campaigns/${c.id}',
                  ),
                ),
              ],
            ]),
            if (list.length < 2) ..._earnCards(earn),
            if (onlyEarn) Btn('New Create and earn', () => startEarn(context)),
          ],
        );
      },
    ),
  );

  List<Widget> _places(int taken, int places, String word, String note) => [
    PlacesBar(taken, places),
    const Gap(6),
    KText('$taken of $places $word', b(14), max: 1),
    if (note.isNotEmpty) KText(note, r(13), color: context.k.muted, max: 1),
  ];

  List<Widget> _earnCards(List<(EarnCampaign, int)> earn) => [
    for (final (c, n) in earn)
      SideCard(
        photo: c.photo,
        badge: StatusBadge(
          c.stage == EarnStage.open ? 'Create and earn' : earnStage(c.stage).$1,
          earnStage(c.stage).$2,
        ),
        top: [KText(c.title, b(16), max: 1)],
        mark: c.stage == EarnStage.draft
            ? DeleteMark(
                () => deleteDraft(
                  context,
                  title: c.title,
                  delete: () => context.read<EarnRepository>().deleteEarn(c.id),
                ),
              )
            : null,
        bottom: _places(c.joined, c.creators, 'joined', switch (c.stage) {
          EarnStage.open when n > 0 =>
            n == 1 ? '1 video to review' : '$n videos to review',
          EarnStage.open => '${groupDigits(c.counted)} views',
          EarnStage.draft => 'Not paid yet',
          _ => 'Create and earn',
        }),
        onTap: () => context.push(
          c.stage == EarnStage.draft
              ? '/b/earn/new?from=${c.id}'
              : '/b/earn/${c.id}',
        ),
      ),
  ];
}

typedef _Managed = ({BrandCampaign? campaign, List<Proposal> people});

/// Overview, people and funding of one campaign.
class ManageCampaignView extends StatefulWidget {
  const ManageCampaignView(this.id, {super.key});

  final String id;

  @override
  State<ManageCampaignView> createState() => _ManageCampaignViewState();
}

class _ManageCampaignViewState extends State<ManageCampaignView> {
  int _tab = 0;

  Future<_Managed> Function() _load(BrandRepository repo) =>
      () async => (
        campaign: await repo.brandCampaign(widget.id),
        people: await repo.proposals(widget.id),
      );

  @override
  Widget build(BuildContext context) => LoadPage<_Managed>(
    load: _load(context.read()),
    placeholder: (
      campaign: SampleBrand.campaigns.first,
      people: SampleBrand.proposals.take(3).toList(),
    ),
    builder: (context, v, loader) {
      final c = v.campaign;
      if (c == null) return const NoCampaign();
      final (label, tone) = stageBadge(c.stage);
      final live =
          c.stage == CampaignStage.open || c.stage == CampaignStage.progress;
      final tabs = GlassTabs(
        const ['Overview', 'People', 'Funding'],
        _tab,
        (i) => setState(() => _tab = i),
      );
      return KPage(
        title: live ? 'Campaign' : 'Campaign review',
        onRefresh: loader.load,
        action: live
            ? RoundBtn(
                KIcons.moreH,
                () => campaignActions(context, c),
                label: 'More',
                glass: true,
              )
            : null,
        footer: [
          if (c.stage == CampaignStage.changes) ...[
            Btn(
              'Edit and submit again',
              () => context.push('/b/campaigns/${c.id}/edit'),
            ),
          ] else if (c.stage == CampaignStage.review)
            Btn(
              'Edit campaign',
              () => context.push('/b/campaigns/${c.id}/edit'),
              kind: BtnKind.light,
            )
          else if (live && _tab == 0)
            Btn(
              'See ${c.applications} applications',
              () => context.push('/b/campaigns/${c.id}/applications'),
            ),
        ],
        children: [
          if (c.stage == CampaignStage.changes)
            KCard(color: context.k.amber, gap: 8, [
              KText('One thing to change', b(16), color: context.k.amberText),
              KText(c.note, r(14), color: context.k.amberText),
            ]),
          if (live && _tab > 0) tabs,
          if (_tab == 0 || !live) CampaignCover(c.campaign, label, tone: tone),
          if (live && _tab == 0) tabs,
          if (!live)
            ..._waiting(context, c)
          else
            Arrive(
              _tab,
              VStack(16, switch (_tab) {
                0 => _overview(context, c, v.people),
                1 => _people(context, c, v.people),
                _ => _funding(context, c, v.people),
              }),
            ),
        ],
      );
    },
  );

  List<Widget> _waiting(BuildContext context, BrandCampaign c) => [
    KCard([
      Fact('Budget', 'TSH ${short(c.campaign.min)} – ${short(c.campaign.max)}'),
      Fact('Deadline', c.campaign.lastDay),
      Fact('Creators needed', '${c.places}'),
    ]),
    if (c.stage == CampaignStage.review)
      const Note('We’ll tell you when it is live.', icon: KIcons.clock),
  ];

  List<Widget> _overview(
    BuildContext context,
    BrandCampaign c,
    List<Proposal> people,
  ) {
    final funded = people
        .where((p) => p.stage == ProposalStage.funded)
        .toList();
    final hired = people.where((p) => p.hired).length;
    final all = hired >= c.places;
    final paid = hired > 0 && funded.length == hired;
    return [
      StatRow([
        ('${c.applications}', 'Applications'),
        ('$hired of ${c.places}', 'Hired'),
        (c.campaign.deadline.isEmpty ? '–' : '${c.daysLeft}', 'Days left'),
      ]),
      KCard([
        Fact(
          'Budget range',
          'TSH ${short(c.campaign.min)} – ${short(c.campaign.max)}',
        ),
        Fact('Project funds held', tsh(funded.fold(0, (a, p) => a + p.price))),
        Fact('Deadline', c.campaign.lastDay),
      ]),
      Timeline([
        (Stage.done, 'Campaign live', 'Approved ${c.approved}'),
        (
          all ? Stage.done : Stage.now,
          'Choose creators',
          '$hired of ${c.places} hired',
        ),
        (
          hired == 0
              ? Stage.later
              : paid
              ? Stage.done
              : Stage.now,
          'Add project funds',
          hired == 0
              ? 'After you accept a proposal'
              : '${funded.length} of $hired creators funded',
        ),
        (
          funded.isNotEmpty ? Stage.now : Stage.later,
          'Review the work',
          'Approve or ask for a revision',
        ),
        (Stage.later, 'Release payout', 'Funds go to the creator'),
      ]),
    ];
  }

  List<Widget> _people(
    BuildContext context,
    BrandCampaign c,
    List<Proposal> people,
  ) {
    final hired = people.where((p) => p.hired).toList();
    final waiting = people
        .where((p) => p.stage == ProposalStage.pending)
        .toList();
    Widget head(String t, String n) => Row(
      children: [
        Expanded(child: KText(t, b(18))),
        KText(n, m(14), color: context.k.muted),
      ],
    );
    return [
      head('Hired', '${hired.length} of ${c.places}'),
      for (final p in hired)
        SideCard(
          person: true,
          photo: p.creator.photo,
          badge: p.stage == ProposalStage.accepted
              ? const StatusBadge('Add funds', Tone.wait)
              : const StatusBadge('In progress', Tone.quiet),
          top: [
            KText(p.creator.name, b(16), max: 2),
            const Gap(2),
            KText(tsh(p.price), r(14), color: context.k.muted, max: 1),
            KText(
              'Due ${c.campaign.closes}',
              r(14),
              color: context.k.muted,
              max: 1,
            ),
          ],
          onTap: () => p.stage == ProposalStage.accepted
              ? context.push('/b/campaigns/${c.id}/fund/${p.creator.id}')
              : context.push('/people/${p.creator.id}'),
        ),
      head('Waiting for you', '${waiting.length}'),
      for (final p in waiting)
        SideCard(
          person: true,
          photo: p.creator.photo,
          badge: const StatusBadge('Pending', Tone.wait),
          top: [
            KText(p.creator.name, b(16), max: 2),
            const Gap(2),
            KText(tsh(p.price), r(14), color: context.k.muted, max: 1),
            if (p.creator.stats.firstOrNull case final s?)
              KText('${s.$1} followers', r(14), color: context.k.muted, max: 1),
          ],
          onTap: () => proposalSheet(context, p),
        ),
      if (waiting.isEmpty)
        KText(
          'You’re up to date. New proposals show here.',
          r(14),
          color: context.k.muted,
        ),
    ];
  }

  List<Widget> _funding(
    BuildContext context,
    BrandCampaign c,
    List<Proposal> people,
  ) {
    final chosen = people.where((p) => p.hired).toList();
    if (chosen.isEmpty) {
      return [
        EmptyState(
          photos: const [Photos.joyce, Photos.ben, Photos.jack],
          title: 'No funds needed yet',
          sub: 'Accept a proposal first.',
          action: 'See proposals',
          onAction: () => context.push('/b/campaigns/${c.id}/applications'),
        ),
      ];
    }
    final funded = chosen
        .where((p) => p.stage == ProposalStage.funded)
        .toList();
    final left = chosen.length - funded.length;
    return [
      KCard(gradient: Brand.money, [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: VStack(6, align: CrossAxisAlignment.start, [
                KText(
                  'Project funds held',
                  r(14),
                  color: const Color(0xB3FFFFFF),
                ),
                MoneyText(funded.fold(0, (a, p) => a + p.price), size: 40),
              ]),
            ),
            const IconDot(
              KIcons.shieldTick,
              size: 44,
              iconSize: 22,
              bg: Brand.green,
              fg: Colors.black,
            ),
          ],
        ),
        Track(
          funded.length / chosen.length,
          height: 6,
          bg: const Color(0x33FFFFFF),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            KText(
              '${funded.length} of ${chosen.length} creators funded',
              r(12),
              color: Colors.white,
            ),
            if (left > 0) KText('$left to go', b(12), color: Brand.green),
          ],
        ),
      ]),
      RowsCard(title: 'By creator', [
        for (final p in chosen)
          LinkRow(
            p.creator.name,
            sub: p.stage == ProposalStage.funded
                ? 'Held until you approve'
                : 'Not funded yet',
            photo: p.creator.photo,
            trailing: p.stage == ProposalStage.funded
                ? KText(groupDigits(p.price), b(14))
                : SmallBtn(
                    'Add funds',
                    () => context.push(
                      '/b/campaigns/${c.id}/fund/${p.creator.id}',
                    ),
                    kind: BtnKind.primary,
                  ),
          ),
      ]),
    ];
  }
}

void campaignActions(
  BuildContext context,
  BrandCampaign c,
) => showActions(context, c.campaign.title, [
  (
    KIcons.refresh,
    'Post it again',
    'Same brief, new dates',
    () => context.push('/b/post?from=${c.id}&again=1'),
  ),
  (
    KIcons.edit2,
    'Edit campaign',
    null,
    () => context.push('/b/campaigns/${c.id}/edit'),
  ),
  (KIcons.userAdd, 'Creator invitations', null, () => _invitations(context, c)),
  (KIcons.send, 'Share in a chat', null, () => context.push('/b/new-message')),
  (
    KIcons.closeCircle,
    'Close campaign',
    'Stop accepting new applications',
    () async {
      final yes = await confirm(
        context,
        title: 'Close campaign?',
        sub: 'No new creators can apply. Funded projects continue.',
        action: 'Close campaign',
        quiet: true,
      );
      if (!yes || !context.mounted) return;
      final done = await worked(
        context.read<BrandRepository>().saveCampaign(
          c.copyWith(stage: CampaignStage.closed),
        ),
      );
      if (!done || !context.mounted) return;
      toast(context, 'Campaign closed');
      context.go('/b/campaigns');
    },
  ),
]);

Future<void> _invitations(BuildContext context, BrandCampaign c) async {
  final brand = context.read<BrandRepository>();
  InvitePlan? now;
  await worked(() async {
    now = await brand.invitePlan(c);
  }());
  if (now == null || !context.mounted) return;
  final on = now!.limit > 0;
  var limit = '${on ? now!.limit : 10}';
  var location = now!.location, language = now!.language;

  Future<void> save(BuildContext sheet, int limit, String message) async {
    Navigator.pop(sheet);
    final done = await worked(
      brand.saveInvitePlan(c, (
        limit: limit,
        location: location,
        language: language,
      )),
    );
    if (done && context.mounted) toast(context, message);
  }

  await showSheet(
    context,
    'Let Krietas invite creators',
    (sheet) => StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        KText(
          'We invite people who match your brief.',
          r(14),
          color: sheet.k.muted,
        ),
        Field(
          'Invite up to',
          value: limit,
          keyboard: TextInputType.number,
          onChanged: (v) => set(() => limit = v),
        ),
        Field(
          'Location',
          value: location,
          hint: 'Anywhere',
          onChanged: (v) => location = v,
        ),
        Field(
          'Language',
          value: language,
          hint: 'Any language',
          onChanged: (v) => language = v,
        ),
        Btn(
          on ? 'Save' : 'Start inviting',
          () => save(sheet, int.parse(limit), 'Invitations saved'),
          enabled: switch (int.tryParse(limit)) {
            final n? => n > 0 && n <= 100,
            _ => false,
          },
        ),
        if (on)
          Btn(
            'Stop inviting',
            () => save(sheet, 0, 'Invitations stopped'),
            kind: BtnKind.danger,
          ),
      ]),
    ),
  );
}

class ApplicationsForBrandView extends StatefulWidget {
  const ApplicationsForBrandView(this.id, {super.key});

  final String id;

  @override
  State<ApplicationsForBrandView> createState() =>
      _ApplicationsForBrandViewState();
}

class _ApplicationsForBrandViewState extends State<ApplicationsForBrandView> {
  static const _sorts = ['Verified first', 'Newest', 'Lowest price', 'Rating'];
  String _sort = _sorts.first;

  @override
  Widget build(BuildContext context) => LoadPage(
    load: () => context.read<BrandRepository>().proposals(widget.id),
    placeholder: SampleBrand.proposals.take(3).toList(),
    builder: (context, all, loader) {
      final list = [...all]
        ..sort(
          (a, b) => switch (_sort) {
            'Newest' => a.age.compareTo(b.age),
            'Lowest price' => a.price.compareTo(b.price),
            'Rating' => b.rating.compareTo(a.rating),
            _ => (b.creator.verified ? 1 : 0).compareTo(
              a.creator.verified ? 1 : 0,
            ),
          },
        );
      return KPage(
        title: 'Applications',
        onRefresh: loader.load,
        action: RoundBtn(
          KIcons.sort,
          () async {
            final s = await pickOne(
              context,
              'Sort by',
              _sorts,
              (s) => s == 'Rating' ? 'Highest rating' : s,
              _sort,
            );
            if (s != null) setState(() => _sort = s);
          },
          label: 'Sort',
          glass: true,
        ),
        children: [
          ChipRow(
            items: _sorts,
            value: _sort,
            label: (s) => s,
            onChanged: (s) => setState(() => _sort = s),
          ),
          if (list.isEmpty)
            EmptyState(
              photos: const [Photos.alice, Photos.jack, Photos.joyce],
              title: 'No proposals yet',
              sub: 'Invite creators who fit your brief.',
              action: 'Find creators',
              onAction: () => context.push('/b/discover'),
            ),
          MoreList([
            for (final p in list)
              KCard(padding: const EdgeInsets.all(18), [
                Row(
                  spacing: 12,
                  children: [
                    Photo.round(p.creator.photo, 56),
                    Expanded(
                      child: TitleSub(
                        p.creator.name,
                        dots([
                          p.creator.stats.firstOrNull?.$1,
                          ratingText(p.rating),
                        ]),
                        verified: p.creator.verified,
                      ),
                    ),
                    KText(tsh(p.price), b(16)),
                  ],
                ),
                KText(p.short, r(14)),
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: Btn(
                        'Message',
                        () => context.push('/b/chats/${p.creator.id}'),
                        kind: BtnKind.light,
                      ),
                    ),
                    Expanded(
                      child: Btn(
                        'View',
                        () => proposalSheet(context, p),
                        kind: BtnKind.dark,
                      ),
                    ),
                  ],
                ),
              ]),
          ]),
        ],
      );
    },
  );
}

void proposalSheet(BuildContext context, Proposal p) =>
    showSheet(context, null, (sheet) {
      void leave(VoidCallback f) {
        Navigator.pop(sheet);
        f();
      }

      final repo = context.read<BrandRepository>();
      return VStack(18, [
        Row(
          spacing: 14,
          children: [
            Photo.round(p.creator.photo, 72),
            Expanded(
              child: TitleSub(
                p.creator.name,
                p.creator.reach,
                size: 18,
                verified: p.creator.verified,
              ),
            ),
          ],
        ),
        KText(p.idea, r(16)),
        KCard(color: sheet.k.tint, padding: const EdgeInsets.all(18), [
          Row(
            children: [
              Expanded(
                child: KText('Proposed price', r(14), color: sheet.k.tintText),
              ),
              KText(tsh(p.price), b(20), color: sheet.k.tintText),
            ],
          ),
        ]),
        RowsCard([
          LinkRow(
            'View full profile',
            icon: KIcons.profile,
            onTap: () => leave(() => context.push('/people/${p.creator.id}')),
          ),
          LinkRow(
            'Message creator',
            icon: KIcons.chatRoundDots,
            onTap: () => leave(() => context.push('/b/chats/${p.creator.id}')),
          ),
          LinkRow(
            'Report application',
            icon: KIcons.flag,
            onTap: () => leave(() => reportSheet(context, p.creator.id)),
          ),
        ]),
        switch (p.stage) {
          ProposalStage.pending => Row(
            spacing: 10,
            children: [
              Expanded(
                child: Btn(
                  'Reject',
                  () => leave(() async {
                    final yes = await confirm(
                      context,
                      title: 'Reject this proposal?',
                      sub: 'You can still message ${p.creator.name}.',
                      action: 'Reject',
                      quiet: true,
                    );
                    if (!yes || !context.mounted) return;
                    final done = await worked(
                      repo.setProposal(p, ProposalStage.rejected),
                    );
                    if (done && context.mounted) {
                      toast(context, 'Proposal rejected');
                    }
                  }),
                  kind: BtnKind.danger,
                ),
              ),
              Expanded(
                child: Btn(
                  'Accept',
                  () => leave(() async {
                    final done = await worked(
                      repo.setProposal(p, ProposalStage.accepted),
                    );
                    if (!done || !context.mounted) return;
                    final now = await confirm(
                      context,
                      title: '${p.creator.name} is hired',
                      sub: 'Work starts once you add ${tsh(p.cost.total)}.',
                      action: 'Add funds',
                      cancel: 'Later',
                    );
                    if (now && context.mounted) {
                      context.push(
                        '/b/campaigns/${p.campaignId}/fund/${p.creator.id}',
                      );
                    }
                  }),
                ),
              ),
            ],
          ),
          ProposalStage.accepted => Btn(
            'Add project funds',
            () => leave(
              () => context.push(
                '/b/campaigns/${p.campaignId}/fund/${p.creator.id}',
              ),
            ),
          ),
          _ => const Note('Project funds are held. The work can start.'),
        },
      ]);
    });

/// Loads a proposal, or says that it is gone.
class _WithProposal extends StatelessWidget {
  const _WithProposal(this.campaignId, this.creatorId, this.builder);

  final String campaignId, creatorId;
  final Widget Function(BuildContext, Proposal, BrandWallet) builder;

  Future<(Proposal?, BrandWallet)> Function() _load(BrandRepository repo) =>
      () async => (
        await repo.proposal(campaignId, creatorId),
        await repo.brandWallet(),
      );

  @override
  Widget build(BuildContext context) => LoadPage<(Proposal?, BrandWallet)>(
    load: _load(context.read()),
    placeholder: (SampleBrand.proposals[1], SampleBrand.wallet),
    builder: (context, v, _) =>
        v.$1 == null ? const NoCampaign() : builder(context, v.$1!, v.$2),
  );
}

class FundProjectView extends StatefulWidget {
  const FundProjectView(this.campaignId, this.creatorId, {super.key});

  final String campaignId, creatorId;

  @override
  State<FundProjectView> createState() => _FundProjectViewState();
}

class _FundProjectViewState extends State<FundProjectView> {
  PayFrom? _from;

  @override
  Widget build(
    BuildContext context,
  ) => _WithProposal(widget.campaignId, widget.creatorId, (context, p, w) {
    if (!p.hired) {
      return KPage(
        title: 'Add project funds',
        children: [
          EmptyState(
            photos: const [Photos.joyce, Photos.ben, Photos.jack],
            title: 'No funds needed yet',
            sub: p.stage == ProposalStage.rejected
                ? 'You rejected this proposal, so there is nothing to pay.'
                : 'Accept ${p.creator.name}’s proposal first.',
            action: 'See proposals',
            onAction: () =>
                context.push('/b/campaigns/${p.campaignId}/applications'),
          ),
        ],
      );
    }
    final t = p.cost;
    final from =
        _from ?? PayFrom.best(w.network, w.phone, w.unused, t.fromWallet);
    final total = from.wallet ? t.fromWallet : t.total;
    return MoneyPage(
      title: 'Add project funds',
      wallet: [
        FromTo(
          from: payParty(
            context,
            Role.brand,
            from,
            available: w.unused,
            total: t.fromWallet,
            onChange: (f) => setState(() => _from = f),
          ),
          to: Party(
            KIcons.shieldTick,
            'Held by Krietas for',
            p.creator.name,
            trailing: Photo.round(p.creator.photo, 42),
          ),
        ),
        Column(
          spacing: 6,
          children: [
            MoneyText(total),
            KText(
              'Released only when you approve the work',
              r(13),
              color: const Color(0xA6FFFFFF),
            ),
          ],
        ),
      ],
      sheet: [
        KCard([
          KText('What you pay', b(18)),
          Fact('Creator’s price', tsh(p.price)),
          Fact(
            'Project funding fee (${plainPercent(t.rate)})',
            tsh(t.fundingFee),
          ),
          Fact('Checkout fee', tsh(from.wallet ? 0 : t.checkoutFee)),
          const HairLine(),
          Fact('Total', tsh(total), big: true),
        ]),
      ],
      footer: [
        if (isSample(context) && !from.wallet)
          KText(
            demoCheckoutNotice,
            r(13),
            color: context.k.muted,
            align: TextAlign.center,
          ),
        if (from.wallet)
          KText(
            'Paid right away, with no checkout fee.',
            r(13),
            color: context.k.muted,
            align: TextAlign.center,
          ),
        Btn(
          'Pay ${tsh(total)}',
          () => startPayment(
            context,
            from,
            (code) => context.read<MobileMoney>().funding(
              p,
              from.network,
              from.phone,
              walletCode: code,
            ),
            (id) =>
                '/b/campaigns/${widget.campaignId}/fund/${widget.creatorId}/confirm?attempt=$id',
          ),
          enabled: p.stage == ProposalStage.accepted,
        ),
      ],
    );
  });
}

class FundConfirmView extends StatefulWidget {
  const FundConfirmView(
    this.campaignId,
    this.creatorId,
    this.attempt, {
    super.key,
  });

  final String campaignId, creatorId;
  final String? attempt;

  @override
  State<FundConfirmView> createState() => _FundConfirmViewState();
}

class _FundConfirmViewState extends State<FundConfirmView> {
  String title = 'Your campaign';

  @override
  void initState() {
    super.initState();
    _name();
  }

  Future<void> _name() async {
    try {
      final c = await context.read<BrandRepository>().brandCampaign(
        widget.campaignId,
      );
      if (mounted && c != null) setState(() => title = c.campaign.title);
    } on Exception {
      // The payment matters more than its name.
    }
  }

  @override
  Widget build(BuildContext context) =>
      _WithProposal(widget.campaignId, widget.creatorId, (context, p, _) {
        final FundConfirmView(:campaignId, :creatorId, :attempt) = widget;
        final base = '/b/campaigns/$campaignId/fund/$creatorId';
        final payment = context.read<MobileMoney>().find(base, attempt);
        return PaymentWaitView(
          payment: payment,
          checkout: base,
          confirmed: (_) => _FundedReceipt(p, payment!.network, payment.amount),
          rows: [
            ('For', title),
            ('Creator', p.creator.name),
            ('Pay with', payment?.network ?? ''),
          ],
        );
      });
}

class FundDoneView extends StatelessWidget {
  const FundDoneView(
    this.campaignId,
    this.creatorId,
    this.network, {
    super.key,
  });

  final String campaignId, creatorId, network;

  @override
  Widget build(BuildContext context) =>
      _WithProposal(campaignId, creatorId, (context, p, _) {
        if (Skeleton.of(context)) return const PaymentStatusLoading();
        if (p.stage != ProposalStage.funded) {
          return FundProjectView(campaignId, creatorId);
        }
        return _FundedReceipt(p, network);
      });
}

class _FundedReceipt extends StatelessWidget {
  const _FundedReceipt(this.proposal, this.network, [this.paid]);
  final Proposal proposal;
  final String network;
  final int? paid;

  @override
  Widget build(BuildContext context) {
    final first = proposal.creator.name;
    return MoneyResult(
      onClose: () => context.go('/b/campaigns/${proposal.campaignId}'),
      title: 'Project funded',
      sub: 'Krietas holds the money. $first can start now.',
      ticketLabel: 'Held safely',
      ticketTitle: tsh(proposal.price),
      rows: [
        ('You paid', tsh(paid ?? proposal.cost.total)),
        ('Paid with', network),
        if (isSample(context)) ...[
          ('Date', '27 Dec 2026, 14:02'),
          ('Reference', 'KRT-000412'),
        ],
      ],
      buttons: [
        Btn(
          'Message $first',
          () => context.pushReplacement('/b/chats/${proposal.creator.id}'),
        ),
        Btn(
          'See receipt',
          () => context.push('/b/payments'),
          kind: BtnKind.onDark,
        ),
      ],
    );
  }
}
