import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_earn.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/earn_repository.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../setup/views/pickers.dart';
import '../widgets/earn_parts.dart';

/// The address every page of one side starts with.
String earnBase(Role role) => switch (role) {
  Role.brand => '/b',
  Role.admin => '/a',
  Role.creator => '/c',
};

class NoEarn extends StatelessWidget {
  const NoEarn(this.role, {super.key});

  final Role role;

  @override
  Widget build(BuildContext context) => KPage(
    title: '',
    onBack: () => goBack(context, earnBase(role)),
    children: [
      EmptyState(
        photos: const [Photos.coffee, Photos.funkyPhone, Photos.tote],
        title: 'Not here any more',
        sub: 'This campaign or video was removed.',
        action: 'Go to home',
        onAction: () => context.go(earnBase(role)),
      ),
    ],
  );
}

typedef EarnPage = ({EarnCampaign? campaign, List<EarnVideo> videos});

/// A campaign with its videos.
class WithEarn extends StatelessWidget {
  const WithEarn(this.id, this.role, this.builder, {super.key});

  final String id;
  final Role role;
  final Widget Function(BuildContext, EarnCampaign, List<EarnVideo>, Loader)
  builder;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<EarnRepository>();
    final known = SampleEarn.campaigns.where((c) => c.id == id).firstOrNull;
    return LoadPage<EarnPage>(
      load: () async => (
        campaign: await repo.earnCampaign(id),
        videos: await repo.earnVideos(campaignId: id),
      ),
      placeholder: (
        campaign: known ?? SampleEarn.campaigns[1],
        videos: SampleEarn.videos.take(3).toList(),
      ),
      builder: (context, v, loader) {
        final c = v.campaign;
        // A brand only opens its own campaigns.
        return c == null ||
                (role == Role.brand &&
                    c.brand.id !=
                        context
                            .read<ProfileRepository>()
                            .ownerProfile(Role.brand)
                            .id)
            ? NoEarn(role)
            : builder(context, c, v.videos, loader);
      },
    );
  }
}

/// One video with the campaign it was sent to.
class _WithVideo extends StatelessWidget {
  const _WithVideo(this.id, this.role, this.builder);

  final String id;
  final Role role;
  final Widget Function(BuildContext, EarnVideo, EarnCampaign) builder;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<EarnRepository>();
    return LoadPage<(EarnVideo?, EarnCampaign?)>(
      load: () async {
        final v = await repo.earnVideo(id);
        return (v, v == null ? null : await repo.earnCampaign(v.campaignId));
      },
      placeholder: (SampleEarn.videos.first, SampleEarn.campaigns[1]),
      builder: (context, x, _) {
        final (v, c) = x;
        return v == null ||
                c == null ||
                (role == Role.brand &&
                    c.brand.id !=
                        context
                            .read<ProfileRepository>()
                            .ownerProfile(Role.brand)
                            .id)
            ? NoEarn(role)
            : builder(context, v, c);
      },
    );
  }
}

/// Who may decide: the campaign owner, or Krietas once the owner is late.
bool canDecide(Role role, EarnVideo v, EarnCampaign c) =>
    v.status == EarnStatus.review &&
    (role == Role.admin ? c.byKrietas || v.late : !v.late);

String _day(int after) {
  final now = DateTime.now();
  return shortDay(DateTime(now.year, now.month, now.day + after));
}

/// Watch the video, read its numbers, then decide.
class EarnVideoView extends StatelessWidget {
  const EarnVideoView(this.id, this.role, {super.key});

  final String id;
  final Role role;

  @override
  Widget build(BuildContext context) => _WithVideo(id, role, (context, v, c) {
    final name = v.creator.name;
    final (label, tone) = earnStatus(v);
    final open = canDecide(role, v, c);
    final left = switch (v.daysLeft) {
      _ when v.status != EarnStatus.review => '',
      <= 0 => ' ${c.brand.name} didn’t review it in 3 days.',
      1 => ' You have 1 day left to review.',
      final n => ' You have $n days left to review.',
    };
    return KPage(
      title: open ? 'Review video' : 'Video',
      onBack: () => goBack(context, '${earnBase(role)}/earn/${c.id}'),
      footer: [
        open
            ? Btn('Decide', () => decideVideo(context, role, v, c))
            : Btn('Watch video', () => watchVideo(context, v, c)),
      ],
      children: [
        EarnCover(
          photo: v.photo ?? c.photo,
          title: c.title,
          person: v.creator,
          status: label,
          tone: tone,
          playTitle: 'Video by $name',
          link: v.link,
        ),
        videoStats(v),
        _AnalyticsCard(
          v,
          () => context.push('${earnBase(role)}/earn/video/$id/analytics'),
        ),
        if (v.accepted)
          KCard([
            KText('Money', b(16)),
            Fact('Earned so far', tsh(v.earned(c))),
            Fact('Can earn up to', tsh(c.each)),
            Fact(
              v.status == EarnStatus.paid ? 'Paid on' : 'Pays on',
              longDay(v.pays!),
            ),
          ]),
        if (v.note.isNotEmpty)
          KCard([
            KText(
              v.status == EarnStatus.fix
                  ? 'What you asked for'
                  : 'What you told $name',
              b(16),
            ),
            KText(v.note, r(14)),
          ]),
        KCard([
          KText('The video', b(16)),
          KText('${creatorLine(v)}$left', r(14)),
          const HairLine(),
          LinkRow(
            v.link,
            sub: 'Copy the link to the post on ${v.platform.label}',
            icon: KIcons.link,
            onTap: () => copyText(context, 'https://${v.link}', 'Link copied'),
          ),
        ]),
        KCard([
          KText(
            role == Role.admin && !c.byKrietas
                ? '${c.brand.name}’s checklist'
                : 'Your checklist',
            b(16),
          ),
          for (final n in c.checklist) TickLine(n),
        ]),
      ],
    );
  });
}

Future<void> watchVideo(BuildContext context, EarnVideo v, EarnCampaign c) =>
    playEarn(
      context,
      v.photo ?? c.photo,
      title: 'Video by ${v.creator.name}',
      link: v.link,
    );

class _AnalyticsCard extends StatelessWidget {
  const _AnalyticsCard(this.video, this.onTap);

  final EarnVideo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      KCard(color: Brand.green, radius: 36, onTap: onTap, [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 10,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    child: KText(
                      '${video.reacted.toStringAsFixed(1)}%',
                      h(54),
                      color: Colors.black,
                    ),
                  ),
                  const Gap(6),
                  KText('of viewers reacted', r(14), color: Colors.black),
                  if (video.average case final usual?)
                    KText(
                      'Average here is ${usual.reacted.toStringAsFixed(1)}%',
                      r(14),
                      color: Colors.black,
                    ),
                  const Gap(22),
                  KText('See all analytics', b(15), color: Colors.black),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 14,
              children: [
                const IconDot(
                  KIcons.arrowUpRight,
                  size: 44,
                  iconSize: 20,
                  bg: Colors.black,
                  fg: Colors.white,
                ),
                MiniBars(video.days),
              ],
            ),
          ],
        ),
      ]);
}

/// Everything known about one video.
class EarnAnalyticsView extends StatelessWidget {
  const EarnAnalyticsView(this.id, this.role, {super.key});

  final String id;
  final Role role;

  @override
  Widget build(BuildContext context) => _WithVideo(id, role, (context, v, c) {
    final each = v.reactions == 0 ? 0 : (v.earned(c) / v.reactions).round();
    final usual = v.average?.shares ?? 0;
    final reach = c.each == 0 ? 0 : (v.earned(c) * 100 / c.each).round();
    return KPage(
      title: 'Video analytics',
      onBack: () => goBack(context, '${earnBase(role)}/earn/video/$id'),
      footer: [
        canDecide(role, v, c)
            ? Btn('Decide', () => decideVideo(context, role, v, c))
            : Btn('Watch video', () => watchVideo(context, v, c)),
      ],
      children: [
        ViewsHero(
          big: v.counting ? '–' : groupDigits(v.views),
          lines: [
            '${v.days == null ? 'views in 7 days, of' : 'views, paid up to'} ${groupDigits(c.each)}',
          ],
          views: v.views,
          days: v.days,
        ),
        VStack(10, [
          TilePair(
            v.audience
                ? RingTile(v.watched, 'watched to the end')
                : RingTile(reach, 'of the views you pay for'),
            ReactedTile(v),
          ),
          TilePair(
            NumberTile(
              groupDigits(v.shares),
              'shares',
              usual == 0
                  ? '${groupDigits(v.comments)} comments'
                  : '${(v.shares / usual).toStringAsFixed(1)}× the average',
              color: pale(context),
              fg: context.k.ink,
            ),
            NumberTile(
              tsh(each),
              'for each reaction',
              '${tsh(v.earned(c))} so far',
              color: const Color(0xFF000000),
              fg: Colors.white,
              footColor: Brand.green,
            ),
          ),
        ]),
        if (v.audience)
          WhoWatched(
            c.categories.isEmpty
                ? 'new to Krietas'
                : 'like ${c.categories.first.toLowerCase()}',
          ),
        if (v.topComment.isNotEmpty) TopComment(c.photo, v),
        if (v.audience) RealViews(v, unpaid: 'fake or repeat, you don’t pay'),
      ],
    );
  });
}

/// One button opens the three choices.
void decideVideo(BuildContext context, Role role, EarnVideo v, EarnCampaign c) {
  final name = v.creator.name;
  showActions(context, 'What do you want to do?', [
    (
      KIcons.check,
      'Approve video',
      '${tsh(v.earned(c))} so far, paid on ${_day(c.payAfter)}',
      () => _approve(context, role, v, c),
    ),
    (
      KIcons.edit2,
      'Ask for a fix',
      '$name changes it and sends it again',
      () => _reply(context, role, v, c, fix: true),
    ),
    (
      KIcons.closeCircle,
      'Don’t accept',
      '$name isn’t paid for this video',
      () => _reply(context, role, v, c, fix: false),
    ),
  ]);
}

void _approve(BuildContext context, Role role, EarnVideo v, EarnCampaign c) {
  final name = v.creator.name;
  final now = DateTime.now();
  final pays = DateTime(now.year, now.month, now.day + c.payAfter);
  showSheet(
    context,
    null,
    (sheet) => VStack(18, [
      Column(
        spacing: 8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              IconDot(KIcons.shieldTick, size: 56, bg: sheet.k.card),
              const IconDot(
                KIcons.chevronRight,
                size: 30,
                iconSize: 16,
                bg: Brand.green,
                fg: Colors.black,
              ),
              Photo.round(v.creator.photo, 56),
            ],
          ),
          KText('$name has earned', m(15), color: sheet.k.muted),
          MoneyText(v.earned(c), size: 40, color: sheet.k.ink),
        ],
      ),
      KCard([
        Fact(
          'Views so far',
          v.counting ? 'Counting views' : groupDigits(v.views),
        ),
        Fact('Can earn up to', tsh(c.each)),
        const HairLine(),
        Fact('Paid on', longDay(pays), big: true),
      ]),
      KText(
        'Views keep counting until then.',
        r(14),
        color: sheet.k.muted,
        align: TextAlign.center,
      ),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: Btn(
              'Cancel',
              () => Navigator.pop(sheet),
              kind: BtnKind.outline,
            ),
          ),
          Expanded(
            child: Btn('Approve', () async {
              Navigator.pop(sheet);
              final done = await worked(
                context.read<EarnRepository>().approveVideo(v.id),
              );
              if (!done || !context.mounted) return;
              _finished(
                context,
                role,
                c,
                'Video approved',
                '$name gets paid on ${shortDay(pays)}.',
              );
            }),
          ),
        ],
      ),
    ]),
  );
}

void _finished(
  BuildContext context,
  Role role,
  EarnCampaign c,
  String title,
  String sub,
) {
  final late = role == Role.admin && !c.byKrietas;
  showDone(
    context,
    title: title,
    sub: sub,
    action: late ? 'See all campaigns' : 'See all videos',
    onAction: () => context.go(late ? '/a/earn' : _videosOf(role, c.id)),
  );
}

String _videosOf(Role role, String id) => '${earnBase(role)}/earn/$id?tab=1';

/// The same sheet asks for a fix or says why a video is not accepted.
void _reply(
  BuildContext context,
  Role role,
  EarnVideo v,
  EarnCampaign c, {
  required bool fix,
}) {
  final name = v.creator.name;
  final topics = <String>{fix ? 'Paid label' : 'Wrong topic'};
  var note = '';
  String? file;
  showSheet(
    context,
    fix ? 'Ask for a fix' : 'Don’t accept this video?',
    (sheet) => StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        ChipWrap(
          fix
              ? const ['Wrong tag', 'Paid label', 'Caption', 'Length', 'Topic']
              : const [
                  'Fake views',
                  'Wrong topic',
                  'Not theirs',
                  'Unsafe',
                  'Removed',
                ],
          topics.contains,
          (x) =>
              set(() => topics.contains(x) ? topics.remove(x) : topics.add(x)),
        ),
        Field(
          fix ? 'What needs to change' : 'Tell $name why',
          lines: 4,
          hint: fix
              ? 'Please add the paid video label.'
              : 'The video is not about this campaign.',
          onChanged: (t) => set(() => note = t),
        ),
        RowsCard([
          LinkRow(
            file == null
                ? 'Add a photo or file'
                : isLocalAttachment(file!)
                ? shortFile(file!)
                : 'Photo added',
            sub: 'Show the creator what you mean',
            icon: file == null ? KIcons.imagePlus : null,
            photo: file,
            onTap: () async {
              final p = await choosePhoto(
                sheet,
                title: 'Add a photo or file',
                use: FileUse.any,
              );
              if (sheet.mounted && p != null) set(() => file = p);
            },
          ),
        ]),
        Btn(fix ? 'Send request' : 'Don’t accept', () async {
          Navigator.pop(sheet);
          final repo = context.read<EarnRepository>();
          final done = await worked(
            (fix ? repo.askVideoFix : repo.rejectVideo)(
              v.id,
              note.trim(),
              topics: topics.toList(),
              file: file,
            ),
          );
          if (!done || !context.mounted) return;
          _finished(
            context,
            role,
            c,
            fix ? 'Sent to $name' : 'Video not accepted',
            fix
                ? 'No money moves until you approve the video.'
                : '$name isn’t paid. The money stays in ${role == Role.admin && !c.byKrietas ? 'the' : 'your'} campaign.',
          );
        }, enabled: note.trim().length > 3),
      ]),
    ),
  );
}
