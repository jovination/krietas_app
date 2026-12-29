import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_earn.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/earn_repository.dart';
import '../../../core/kit.dart';
import '../../admin/views/admin_kit.dart';
import '../widgets/earn_parts.dart';
import 'earn_review_views.dart';

/// Overview, videos and money of one campaign, for its owner. The Krietas
/// team also checks brand campaigns here.
class EarnCampaignView extends StatefulWidget {
  const EarnCampaignView(this.id, this.role, {super.key, this.tab = 0});

  final String id;
  final Role role;
  final int tab;

  @override
  State<EarnCampaignView> createState() => _EarnCampaignViewState();
}

class _EarnCampaignViewState extends State<EarnCampaignView> {
  late int _tab = widget.tab;

  String get _base => earnBase(widget.role);

  @override
  Widget build(BuildContext context) => WithEarn(widget.id, widget.role, (
    context,
    c,
    videos,
    loader,
  ) {
    final (label, tone) = earnStage(c.stage);
    final live = c.stage == EarnStage.open || c.stage == EarnStage.closed;
    final mine = widget.role == Role.brand || c.byKrietas;
    final waiting = [
      for (final v in videos)
        if (canDecide(widget.role, v, c)) v,
    ];
    final cover = EarnCover(
      photo: c.photo,
      title: c.title,
      person: c.brand,
      status: label,
      tone: tone,
    );
    final tabs = GlassTabs(
      const ['Overview', 'Videos', 'Money'],
      _tab,
      (i) => setState(() => _tab = i),
    );
    return KPage(
      title: live ? 'Campaign' : 'Campaign review',
      onRefresh: loader.load,
      onBack: () => goBack(
        context,
        widget.role == Role.admin ? '/a/earn' : '/b/campaigns?show=earn',
      ),
      action: mine && c.stage == EarnStage.open
          ? RoundBtn(
              KIcons.moreH,
              () => earnActions(context, widget.role, c),
              label: 'More',
              glass: true,
            )
          : null,
      footer: [
        if (widget.role == Role.admin && c.stage == EarnStage.review)
          ..._check(context, c)
        else if (mine && c.stage == EarnStage.draft) ...[
          Btn(
            'Continue to payment',
            () => context.push('$_base/earn/${c.id}/pay'),
          ),
          Btn(
            'Edit campaign',
            () => context.push('$_base/earn/new?from=${c.id}'),
            kind: BtnKind.light,
          ),
        ] else if (widget.role == Role.brand && c.stage == EarnStage.changes)
          Btn(
            'Edit and submit again',
            () => context.push('/b/earn/new?from=${c.id}'),
          )
        else if (widget.role == Role.brand && c.stage == EarnStage.review)
          Btn(
            'Edit campaign',
            () => context.push('/b/earn/new?from=${c.id}'),
            kind: BtnKind.light,
          )
        else if (live && _tab == 0 && waiting.isNotEmpty)
          Btn(
            waiting.length == 1
                ? 'Review 1 video'
                : 'Review ${waiting.length} videos',
            () => setState(() => _tab = 1),
          ),
      ],
      children: [
        if (c.stage == EarnStage.changes)
          KCard(color: context.k.amber, gap: 8, [
            KText('One thing to change', b(16), color: context.k.amberText),
            KText(c.note, r(14), color: context.k.amberText),
          ]),
        if (!live) ...[
          cover,
          KCard([
            ...earnFacts(c),
            Fact('Creators paid', '${c.payAfter} days after approval'),
            if (c.stage == EarnStage.draft)
              const Fact('Payment', 'Not paid yet')
            else
              Fact('Money held', tsh(c.held ?? c.budget)),
          ]),
          KCard([KText('The brief', b(16)), LongText(c.brief, r(14))]),
          if (widget.role == Role.brand && c.stage == EarnStage.review)
            const Note('We’ll tell you when it is live.', icon: KIcons.clock),
        ] else if (!mine) ...[
          cover,
          ..._overview(context, c, videos, waiting.length),
          if (videos.isEmpty)
            KCard([KText('The brief', b(16)), LongText(c.brief, r(14))]),
        ] else ...[
          if (_tab == 0) ...[cover, tabs] else tabs,
          Arrive(
            _tab,
            VStack(16, switch (_tab) {
              0 => _overview(context, c, videos, waiting.length),
              1 => _videos(context, c, videos),
              _ => _money(context, c, videos),
            }),
          ),
        ],
      ],
    );
  });

  List<Widget> _overview(
    BuildContext context,
    EarnCampaign c,
    List<EarnVideo> videos,
    int waiting,
  ) {
    final brand = widget.role == Role.admin && !c.byKrietas;
    final closed = c.stage == EarnStage.closed;
    return [
      StatRow([
        (groupDigits(c.counted), 'Views'),
        ('${c.joined} of ${c.creators}', 'Creators'),
        (closed ? '0' : '${daysLeftOf(c)}', 'Days left'),
      ]),
      KCard([
        Fact('Each creator', '${groupDigits(c.each)} views'),
        Fact('Who can join', whoCanJoin(c)),
        Fact('Closes', longDay(c.closes)),
      ]),
      Timeline([
        (
          Stage.done,
          closed ? 'Campaign closed' : 'Campaign live',
          closed
              ? 'No new creators can join'
              : c.full
              ? 'All ${c.creators} creators joined'
              : 'Creators can join',
        ),
        (
          Stage.now,
          'Review videos',
          brand
              ? '${c.brand.name} reviews them'
              : waiting == 0
              ? 'New videos show here'
              : c.byKrietas
              ? '$waiting ${waiting == 1 ? 'is' : 'are'} waiting for you'
              : '$waiting ${waiting == 1 ? 'is' : 'are'} waiting. You have 3 days for each',
        ),
        (
          Stage.later,
          'Views are counting',
          '${groupDigits(c.counted)} of ${groupDigits(c.views)}',
        ),
        (
          Stage.later,
          'Creators get paid',
          '${c.payAfter} days after ${brand ? '${c.brand.name} approves' : 'you approve each video'}',
        ),
      ]),
    ];
  }

  Widget _head(String t, int n) => Row(
    children: [
      Expanded(child: KText(t, b(18))),
      KText('$n', m(14), color: context.k.muted),
    ],
  );

  List<Widget> _videos(
    BuildContext context,
    EarnCampaign c,
    List<EarnVideo> videos,
  ) {
    List<EarnVideo> at(bool Function(EarnVideo) test) =>
        videos.where(test).toList();
    final groups = [
      ('To review', at((v) => v.status == EarnStatus.review)),
      ('Approved', at((v) => v.accepted)),
      ('Waiting for a fix', at((v) => v.status == EarnStatus.fix)),
      ('Not accepted', at((v) => v.status == EarnStatus.rejected)),
    ];
    return [
      if (videos.isEmpty)
        EmptyState(
          photos: [c.photo, Photos.reach, Photos.ben],
          title: 'No videos yet',
          sub: 'Videos show here as soon as creators send them.',
        ),
      for (final (name, list) in groups)
        if (list.isNotEmpty) ...[
          _head(name, list.length),
          MoreList([
            for (final v in list)
              SideCard(
                person: true,
                photo: v.creator.photo,
                badge: StatusBadge(
                  v.late ? 'Krietas reviews it' : earnStatus(v).$1,
                  earnStatus(v).$2,
                ),
                top: [
                  KText(v.creator.name, b(16), max: 2),
                  const Gap(2),
                  KText(
                    v.platform.label,
                    r(14),
                    color: context.k.muted,
                    max: 1,
                  ),
                  KText(
                    '${groupDigits(v.views)} views',
                    r(14),
                    color: context.k.muted,
                    max: 1,
                  ),
                ],
                onTap: () => context.push('$_base/earn/video/${v.id}'),
              ),
          ]),
        ],
    ];
  }

  List<Widget> _money(
    BuildContext context,
    EarnCampaign c,
    List<EarnVideo> videos,
  ) {
    final paid = videos
        .where((v) => v.status == EarnStatus.paid)
        .fold(0, (a, v) => a + v.earned(c));
    final rows = videos
        .where((v) => v.status == EarnStatus.review || v.accepted)
        .toList();
    return [
      KCard(gradient: Brand.money, [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: VStack(6, align: CrossAxisAlignment.start, [
                KText('Held by Krietas', r(14), color: const Color(0xB3FFFFFF)),
                MoneyText(c.held ?? c.budget - paid, size: 40),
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
          c.budget == 0 ? 0 : paid / c.budget,
          height: 6,
          bg: const Color(0x33FFFFFF),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            KText('${tsh(paid)} paid', r(12), color: Colors.white),
            KText('of ${tsh(c.budget)}', b(12), color: Brand.green),
          ],
        ),
      ]),
      if (rows.isNotEmpty)
        RowsCard(title: 'By creator', [
          for (final v in rows)
            LinkRow(
              v.creator.name,
              sub: switch (v.status) {
                EarnStatus.approved => 'Approved, pays on ${shortDay(v.pays!)}',
                EarnStatus.paid => 'Paid on ${shortDay(v.pays!)}',
                _ => 'Not approved yet',
              },
              photo: v.creator.photo,
              onTap: () => context.push('$_base/earn/video/${v.id}'),
              trailing: canDecide(widget.role, v, c)
                  ? SmallBtn(
                      'Review',
                      () => context.push('$_base/earn/video/${v.id}'),
                      kind: BtnKind.primary,
                    )
                  : KText(groupDigits(v.earned(c)), b(15)),
            ),
        ]),
    ];
  }

  List<Widget> _check(BuildContext context, EarnCampaign c) => [
    Btn('Approve', () async {
      final done = await worked(
        context.read<EarnRepository>().setEarnStage(c.id, EarnStage.open),
      );
      if (!done || !context.mounted) return;
      await showDone(
        context,
        title: '${c.title} is live',
        sub: 'Creators can join now.',
        action: 'See all campaigns',
        onAction: () => context.go('/a/earn'),
      );
    }),
    Btn(
      'Send back',
      () => askText(
        context,
        title: 'What should the brand change?',
        sub: 'They can edit and send it again. The money stays held.',
        label: 'Message to the brand',
        hint: 'Please say what the video must show.',
        action: 'Send back',
        quiet: false,
        onDone: (t) async {
          final done = await worked(
            context.read<EarnRepository>().setEarnStage(
              c.id,
              EarnStage.changes,
              note: t,
            ),
          );
          if (!done || !context.mounted) return;
          toast(context, 'Sent back to the brand');
          context.go('/a/earn');
        },
      ),
      kind: BtnKind.light,
    ),
  ];
}

void earnActions(BuildContext context, Role role, EarnCampaign c) {
  final base = earnBase(role);
  showActions(context, c.title, [
    (
      KIcons.refresh,
      'Post it again',
      'Same brief, new dates',
      () => context.push('$base/earn/new?from=${c.id}&again=1'),
    ),
    (
      KIcons.edit2,
      'Edit campaign',
      null,
      () => context.push('$base/earn/new?from=${c.id}'),
    ),
    (
      KIcons.userAdd,
      'Find creators to invite',
      null,
      () => context.push('$base/discover'),
    ),
    (
      KIcons.send,
      'Share in a chat',
      null,
      () => context.push('$base/new-message'),
    ),
    (
      KIcons.closeCircle,
      'Close campaign',
      'Stop new creators from joining',
      () async {
        final yes = await confirm(
          context,
          title: 'Close campaign?',
          sub: role == Role.admin
              ? 'Approved videos still get paid. Unused money goes to the wallet of who paid.'
              : 'Approved videos still get paid. Unused money goes to your wallet.',
          action: 'Close campaign',
          quiet: true,
        );
        if (!yes || !context.mounted) return;
        final done = await worked(
          context.read<EarnRepository>().setEarnStage(c.id, EarnStage.closed),
        );
        if (!done || !context.mounted) return;
        toast(context, 'Campaign closed');
        context.go(role == Role.admin ? '/a/earn' : '/b/campaigns?show=earn');
      },
    ),
  ]);
}

typedef EarnBoard = ({List<EarnCampaign> campaigns, List<EarnVideo> videos});

Future<EarnBoard> Function() earnBoard(EarnRepository repo) =>
    () async => (
      campaigns: await repo.earnCampaigns(),
      videos: await repo.earnVideos(),
    );

/// Everything in Create and earn the Krietas team looks after.
class AdminEarnView extends StatelessWidget {
  const AdminEarnView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<EarnBoard>(
    load: earnBoard(context.read()),
    placeholder: (campaigns: SampleEarn.campaigns, videos: SampleEarn.videos),
    builder: (context, v, loader) {
      final check = v.campaigns
          .where((c) => c.stage == EarnStage.review)
          .toList();
      final running =
          v.campaigns.where((c) => c.stage == EarnStage.open).toList()..sort(
            (a, z) => (z.byKrietas ? 1 : 0).compareTo(a.byKrietas ? 1 : 0),
          );
      final drafts = v.campaigns
          .where((c) => c.stage == EarnStage.draft && c.byKrietas)
          .toList();
      final late = v.videos.where((x) => x.late).toList();
      Widget head(String t, int n) => Row(
        children: [
          Expanded(child: KText(t, b(18))),
          KText('$n', m(14), color: context.k.muted),
        ],
      );
      return KPage(
        title: 'Create and earn',
        onBack: () => goBack(context, '/a'),
        onRefresh: loader.load,
        action: RoundBtn(
          KIcons.plus,
          () => context.push('/a/earn/new'),
          label: 'New Create and earn',
          glass: true,
        ),
        children: [
          if (check.isNotEmpty) ...[
            head('Waiting for approval', check.length),
            for (final c in check)
              StatusCard(
                photo: c.photo,
                title: c.title,
                sub: '${c.brand.name} · ${groupDigits(c.views)} views',
                status: 'In review',
                tone: Tone.wait,
                onTap: () => context.push('/a/earn/${c.id}'),
              ),
          ],
          if (late.isNotEmpty) ...[
            head('Late reviews', late.length),
            for (final x in late)
              if (v.campaigns.where((c) => c.id == x.campaignId).firstOrNull
                  case final c?)
                StatusCard(
                  photo: c.photo,
                  title: '${x.creator.name}’s video',
                  sub: '${c.title} · ${c.brand.name}',
                  status: '3 days passed',
                  tone: Tone.wait,
                  onTap: () => context.push('/a/earn/video/${x.id}'),
                ),
          ],
          if (drafts.isNotEmpty) ...[
            head('Not paid yet', drafts.length),
            for (final c in drafts)
              StatusCard(
                photo: c.photo,
                title: c.title,
                sub: 'Creators see it once it’s paid',
                status: 'Draft',
                tone: Tone.quiet,
                onTap: () => context.push('/a/earn/new?from=${c.id}'),
              ),
          ],
          if (running.isEmpty && check.isEmpty && drafts.isEmpty)
            EmptyState(
              photos: const [Photos.reach, Photos.friends, Photos.funkyPhone],
              title: 'No campaigns yet',
              sub: 'Creators post videos and earn from every view.',
              action: 'New Create and earn',
              onAction: () => context.push('/a/earn/new'),
            )
          else if (running.isNotEmpty)
            head('Campaigns', running.length),
          MoreList([
            for (final c in running)
              _running(context, c, _toReview(c, v.videos)),
          ]),
        ],
      );
    },
  );

  static int _toReview(EarnCampaign c, List<EarnVideo> all) => all
      .where((v) => v.campaignId == c.id && canDecide(Role.admin, v, c))
      .length;

  Widget _running(BuildContext context, EarnCampaign c, int n) => StatusCard(
    photo: c.photo,
    title: c.title,
    sub:
        '${c.brand.name} · ${groupDigits(c.counted)} of ${groupDigits(c.views)}',
    status: c.byKrietas && n > 0 ? '$n to review' : 'Open',
    tone: c.byKrietas && n > 0 ? Tone.wait : Tone.good,
    onTap: () => context.push('/a/earn/${c.id}'),
  );
}

/// "1 to approve · 4 videos to review", or null when nothing waits.
String? earnWaiting(EarnBoard v) {
  final check = v.campaigns.where((c) => c.stage == EarnStage.review).length;
  final videos = v.videos.where((x) {
    final c = v.campaigns.where((c) => c.id == x.campaignId).firstOrNull;
    return c != null && canDecide(Role.admin, x, c);
  }).length;
  final parts = [
    if (check > 0) '$check to approve',
    if (videos > 0) '$videos ${videos == 1 ? 'video' : 'videos'} to review',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
