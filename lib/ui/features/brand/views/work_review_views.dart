import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_brand.dart';
import '../../../../domain/models/brand.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../../earn/widgets/earn_parts.dart';
import '../../setup/views/pickers.dart';
import 'post_views.dart';

(String, Tone) _badge(JobStatus s) => switch (s) {
  JobStatus.revision => ('Revision requested', Tone.wait),
  JobStatus.approved => ('Approved', Tone.good),
  _ => ('Submitted', Tone.info),
};

class BrandDeliverablesView extends StatefulWidget {
  const BrandDeliverablesView({super.key});

  @override
  State<BrandDeliverablesView> createState() => _BrandDeliverablesViewState();
}

class _BrandDeliverablesViewState extends State<BrandDeliverablesView> {
  String _show = 'All';

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.brand,
    index: 1,
    child: LoadPage(
      keep: true,
      load: context.read<BrandRepository>().deliveries,
      placeholder: SampleBrand.deliveries,
      builder: (context, all, loader) {
        final list = all
            .where(
              (d) => switch (_show) {
                'Submitted' => d.status == JobStatus.review,
                'Revision' => d.status == JobStatus.revision,
                'Approved' => d.status == JobStatus.approved,
                _ => true,
              },
            )
            .toList();
        return KPage(
          title: 'Deliverables',
          bottomSpace: Room.bar,
          onBack: () => goBack(context, '/b'),
          onRefresh: loader.load,
          children: [
            ChipRow(
              items: const ['All', 'Submitted', 'Revision', 'Approved'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (list.isEmpty)
              KCard(padding: const EdgeInsets.symmetric(vertical: 56), [
                Center(child: KText('Nothing here yet', b(18))),
              ]),
            MoreList([
              for (final d in list)
                SideCard(
                  photo: d.photo,
                  badge: d.status == JobStatus.approved
                      ? null
                      : StatusBadge(_badge(d.status).$1, _badge(d.status).$2),
                  mark: d.status == JobStatus.approved
                      ? DoneMark(_badge(d.status).$1)
                      : null,
                  top: [
                    KText(d.campaign.title, b(16), max: 1),
                    KText(
                      d.creator.name,
                      r(14),
                      color: context.k.muted,
                      max: 1,
                    ),
                  ],
                  bottom: [
                    StepBars(switch (d.status) {
                      JobStatus.approved => 4,
                      JobStatus.revision => 2,
                      _ => 3,
                    }, waiting: d.status == JobStatus.revision),
                    const Gap(6),
                    if (d.when.isNotEmpty)
                      KText(
                        d.when[0].toUpperCase() + d.when.substring(1),
                        r(13),
                        color: context.k.muted,
                        max: 1,
                      ),
                  ],
                  onTap: () => context.push(
                    d.status == JobStatus.approved && !d.rated
                        ? '/b/deliverables/${d.id}/rate'
                        : '/b/deliverables/${d.id}',
                  ),
                ),
            ]),
          ],
        );
      },
    ),
  );
}

class _WithDelivery extends StatelessWidget {
  const _WithDelivery(this.id, this.builder);

  final String id;
  final Widget Function(BuildContext, Delivery) builder;

  @override
  Widget build(BuildContext context) => LoadPage<Delivery?>(
    load: () => context.read<BrandRepository>().delivery(id),
    placeholder: SampleBrand.deliveries.first,
    builder: (context, d, _) =>
        d == null ? const NoCampaign() : builder(context, d),
  );
}

/// The submitted work with the brand's checklist.
class ReviewWorkView extends StatelessWidget {
  const ReviewWorkView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => _WithDelivery(id, (context, d) {
    final (label, tone) = _badge(d.status);
    final waiting = d.status == JobStatus.revision;
    final name = d.creator.name;
    return KPage(
      title: waiting ? d.campaign.title : 'Review',
      action: RoundBtn(
        KIcons.download,
        () async {
          if (!isSample(context)) {
            for (final ref in d.files) {
              if (!context.mounted) return;
              await openStoredFile(context, ref);
            }
            return;
          }
          final refs = d.files.where(isLocalAttachment);
          for (final ref in refs.isEmpty ? [d.photo] : refs) {
            if (!context.mounted) return;
            await saveWork(context, ref);
          }
        },
        label: 'Download',
        glass: true,
      ),
      footer: switch (d.status) {
        JobStatus.revision => [
          Btn('Message $name', () => context.push('/b/chats/${d.creator.id}')),
        ],
        JobStatus.approved => [
          Btn(
            'Hire $name again',
            () => inviteSheet(context, d.creator, again: true),
          ),
        ],
        _ => [
          Btn('Approve and release payout', () => _release(context, d)),
          Btn(
            'Request revision',
            () => _revise(context, d),
            kind: BtnKind.outline,
          ),
        ],
      },
      children: [
        Tap(
          label: d.files.isEmpty ? 'Play the video' : 'View submitted file',
          onTap: () => d.files.isEmpty
              ? playEarn(
                  context,
                  d.cover ?? d.photo,
                  title: 'Video by $name',
                  link: d.link,
                )
              : openFile(context, d.files.first, poster: d.cover ?? d.photo),
          child: Photo(
            d.cover ?? d.photo,
            height: 330,
            radius: 40,
            shade: Shades.cover,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Photo.round(d.creator.photo, 36),
                    Flexible(child: KText(name, b(14), color: Colors.white)),
                    if (d.creator.verified)
                      const KIcon(
                        KIcons.verifiedFill,
                        size: 16,
                        color: Brand.green,
                      ),
                    const Spacer(),
                    GlassBadge(label, tone: tone),
                  ],
                ),
                const Spacer(),
                KText(
                  waiting
                      ? 'Waiting for version ${d.version + 1}'
                      : 'Version ${d.version}',
                  h(32),
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
        if (d.revisionNote.isNotEmpty)
          KCard(title: 'Requested changes', [
            KText(d.revisionNote, r(14)),
            if (d.revisionTopics.isNotEmpty)
              KText(d.revisionTopics.join(', '), r(13)),
            if (d.revisionPhoto != null)
              Photo(d.revisionPhoto!, height: 140, radius: 18),
          ]),
        if (d.files.isNotEmpty)
          RowsCard(title: 'Submitted files', [
            for (final ref in d.files)
              FileRow(
                ref,
                sub: 'Version ${d.version}',
                poster: d.cover ?? d.photo,
              ),
          ]),
        if (d.note.isNotEmpty)
          KCard([
            KText('Note from $name', b(16)),
            KText(d.note, r(14)),
            if (d.link.isNotEmpty) const HairLine(),
            if (d.link.isNotEmpty)
              LinkRow(
                d.link,
                sub: 'Content link',
                icon: KIcons.link,
                onTap: () =>
                    openPost(context, d.link, photo: d.cover ?? d.photo),
              ),
          ]),
        KCard([
          KText('Your checklist', b(16)),
          if (d.campaign.needs.isEmpty) KText('No requirements listed', r(14)),
          for (final n in d.campaign.needs) TickLine(n),
        ]),
      ],
    );
  });

  void _revise(BuildContext context, Delivery d) {
    final topics = {'Product shot'};
    var note = '';
    String? photo;
    showSheet(
      context,
      'Request a revision',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          ChipWrap(
            const ['Sound', 'Product shot', 'Caption', 'Length', 'Tag'],
            topics.contains,
            (x) => set(
              () => topics.contains(x) ? topics.remove(x) : topics.add(x),
            ),
          ),
          Field(
            'What needs to change',
            lines: 4,
            hint: 'Please show the packet for a second longer.',
            onChanged: (v) => set(() => note = v),
          ),
          RowsCard([
            LinkRow(
              photo == null
                  ? 'Add a photo or file'
                  : isLocalAttachment(photo!)
                  ? shortFile(photo!)
                  : 'Photo added',
              sub: 'Show the creator what you mean',
              icon: photo == null ? KIcons.imagePlus : null,
              photo: photo,
              onTap: () async {
                final p = await choosePhoto(
                  sheet,
                  title: 'Add a photo or file',
                  use: FileUse.any,
                );
                if (sheet.mounted && p != null) set(() => photo = p);
              },
            ),
          ]),
          Btn('Send request', () async {
            Navigator.pop(sheet);
            final done = await worked(
              context.read<BrandRepository>().askRevision(
                d,
                note.trim(),
                topics: topics.toList(),
                photo: photo,
              ),
            );
            if (!done || !context.mounted) return;
            toast(context, 'Request sent');
            context.go('/b/deliverables');
          }, enabled: note.trim().length > 3),
        ]),
      ),
    );
  }

  void _release(BuildContext context, Delivery d) {
    final name = d.creator.name;
    final split = CreatorSplit(d.price);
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
                Photo.round(d.creator.photo, 56),
              ],
            ),
            KText('Release to $name', m(15), color: sheet.k.muted),
            MoneyText(split.receives, size: 40, color: sheet.k.ink),
          ],
        ),
        KCard([
          Fact('Project funds held', tsh(d.price)),
          Fact(
            'Platform fee, paid by creator (${plainPercent(CreatorSplit.percent)})',
            '− ${tsh(split.fee)}',
          ),
          const HairLine(),
          Fact('$name receives', tsh(split.receives), big: true),
        ]),
        KText(
          'This approves the work and can’t be undone.',
          r(14),
          color: sheet.k.muted,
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
              child: Btn('Release', () async {
                Navigator.pop(sheet);
                final done = await worked(
                  context.read<BrandRepository>().release(d),
                );
                if (done && context.mounted) {
                  context.pushReplacement('/b/deliverables/${d.id}/paid');
                }
              }),
            ),
          ],
        ),
      ]),
    );
  }
}

class PayoutReleasedView extends StatelessWidget {
  const PayoutReleasedView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => _WithDelivery(id, (context, d) {
    if (d.status != JobStatus.approved) {
      return NotDoneYet(
        title: 'Not released yet',
        sub: 'The money for this work is still held safely.',
        action: 'See the work',
        route: '/b/deliverables/$id',
      );
    }
    final name = d.creator.name;
    final split = CreatorSplit(d.price);
    return MoneyResult(
      onClose: () => context.go('/b/campaigns/${d.campaign.id}'),
      title: 'Payout released',
      sub: 'It’s in $name’s balance now.',
      ticketLabel: '$name received',
      ticketTitle: tsh(split.receives),
      rows: [
        ('Project funds', tsh(d.price)),
        (
          'Platform fee (${plainPercent(CreatorSplit.percent)})',
          '− ${tsh(split.fee)}',
        ),
        if (isSample(context)) ...[
          ('Date', '27 Dec 2026, 14:02'),
          ('Reference', 'KRT-000413'),
        ],
      ],
      buttons: [
        Btn(
          'Rate $name',
          () => context.pushReplacement('/b/deliverables/$id/rate'),
        ),
        Btn(
          'Hire $name again',
          () => inviteSheet(context, d.creator, again: true),
          kind: BtnKind.onDark,
        ),
      ],
    );
  });
}

class RateCreatorView extends StatefulWidget {
  const RateCreatorView(this.id, {super.key});

  final String id;

  @override
  State<RateCreatorView> createState() => _RateCreatorViewState();
}

class _RateCreatorViewState extends State<RateCreatorView> {
  int _stars = 4;
  final _good = {'On time', 'Easy to talk to'};
  String _text = '';

  @override
  Widget build(BuildContext context) => _WithDelivery(
    widget.id,
    (context, d) => KPage(
      title: 'Rate creator',
      gap: 20,
      onBack: () => goBack(context, '/b/deliverables'),
      footer: [
        Btn('Send review', () async {
          // The chips are part of the review.
          final words = isSample(context)
              ? _text
              : [
                  _text.trim(),
                  _good.join(', '),
                ].where((x) => x.isNotEmpty).join('\n');
          final done = await worked(
            context.read<BrandRepository>().rate(d, _stars, words),
          );
          if (!done || !context.mounted) return;
          toast(context, 'Review sent');
          context.go('/b/hired');
        }),
      ],
      children: [
        Center(child: Photo.round(d.creator.photo, 120)),
        KText('How was ${d.creator.name}?', h(32), align: TextAlign.center),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              Tap(
                label: '$i stars',
                selected: i == _stars,
                onTap: () => setState(() => _stars = i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: AnimatedScale(
                    scale: i <= _stars ? 1 : .84,
                    duration: Motion.of(
                      context,
                      Duration(milliseconds: 380 + i * 60),
                    ),
                    curve: Motion.lively,
                    child: KIcon(
                      KIcons.starFill,
                      size: 44,
                      color: i <= _stars ? Brand.green : context.k.quietStrong,
                    ),
                  ),
                ),
              ),
          ],
        ),
        Center(
          child: Arrive(
            _stars,
            KText(
              const [
                'Tap a star',
                'Not this time',
                'So-so',
                'Good',
                'Really good',
                'Loved it',
              ][_stars],
              m(15),
            ),
          ),
        ),
        ChipWrap(
          const [
            'On time',
            'Easy to talk to',
            'Great quality',
            'Would hire again',
          ],
          _good.contains,
          (x) => setState(
            () => _good.contains(x) ? _good.remove(x) : _good.add(x),
          ),
        ),
        Field(
          'Your review',
          lines: 4,
          hint: 'Creative and quick. The kitchen scene is perfect.',
          onChanged: (v) => _text = v,
        ),
      ],
    ),
  );
}

/// Invites a creator to one of the brand's open campaigns.
void inviteSheet(
  BuildContext context,
  Person p, {
  bool again = false,
  String? sub,
}) {
  var chosen = 0;
  showSheet(
    context,
    null,
    (sheet) => LoadPage(
      load: context.read<BrandRepository>().brandCampaigns,
      placeholder: SampleBrand.campaigns,
      builder: (_, all, _) {
        final open = all
            .where(
              (c) =>
                  c.stage == CampaignStage.open ||
                  c.stage == CampaignStage.progress,
            )
            .toList();
        return StatefulBuilder(
          builder: (sheet, set) => VStack(18, [
            Row(
              spacing: 14,
              children: [
                Photo.round(p.photo, 52),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      KText(
                        again ? 'Hire ${p.name} again' : 'Invite ${p.name}',
                        h(24),
                      ),
                      KText(sub ?? p.reach, r(14), color: sheet.k.muted),
                    ],
                  ),
                ),
              ],
            ),
            if (open.isNotEmpty)
              RowsCard([
                for (final (i, c) in open.indexed)
                  Tap(
                    label: c.campaign.title,
                    selected: i == chosen,
                    onTap: () => set(() => chosen = i),
                    child: Row(
                      children: [
                        Expanded(
                          child: TitleSub(
                            c.campaign.title,
                            'TSH ${short(c.campaign.min)} – ${short(c.campaign.max)} · ${c.campaign.dueText}',
                            subSize: 13,
                          ),
                        ),
                        CheckDot(size: 24, on: i == chosen),
                      ],
                    ),
                  ),
              ]),
            if (open.isNotEmpty)
              Btn('Send invite', () async {
                Navigator.pop(sheet);
                final done = await worked(
                  context.read<BrandRepository>().invite(p, open[chosen]),
                );
                if (done && context.mounted) toast(context, 'Invite sent');
              }),
            Btn('Start a new campaign', () {
              Navigator.pop(sheet);
              startCampaign(context);
            }, kind: open.isEmpty ? BtnKind.primary : BtnKind.light),
          ]),
        );
      },
    ),
  );
}

class HiredView extends StatefulWidget {
  const HiredView({super.key});

  @override
  State<HiredView> createState() => _HiredViewState();
}

class _HiredViewState extends State<HiredView> {
  String _q = '';

  @override
  Widget build(BuildContext context) => LoadPage(
    quick: true,
    load: context.read<BrandRepository>().hired,
    placeholder: SampleBrand.hired,
    builder: (context, all, loader) {
      final list = all
          .where((x) => x.person.name.toLowerCase().contains(_q.toLowerCase()))
          .toList();
      return KPage(
        title: 'Hired creators',
        onBack: () => goBack(context, '/b'),
        onRefresh: loader.load,
        children: [
          SearchField(
            'Search your creators',
            onChanged: (v) => setState(() => _q = v),
          ),
          if (list.isEmpty)
            KText(
              all.isEmpty
                  ? 'Creators you hire show here.'
                  : 'No creator with that name yet.',
              r(14),
              color: context.k.muted,
            ),
          TileRow(columns: 2, [
            for (final x in list)
              Tap(
                label: x.person.name,
                onTap: () => context.push('/people/${x.person.id}'),
                child: Photo(
                  x.photo,
                  height: 250,
                  radius: 32,
                  shade: Shades.tile,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: KText(x.person.name, b(17), color: Colors.white),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: KText(
                          '${x.times} · ${ratingText(x.rating)}',
                          m(12),
                          color: const Color(0xCCFFFFFF),
                        ),
                      ),
                      const Gap(6),
                      Tap(
                        label: 'Hire ${x.person.name} again',
                        onTap: () => inviteSheet(
                          context,
                          x.person,
                          again: true,
                          sub: dots([
                            '${x.times} together',
                            if (x.rating > 0) 'rated ${x.rating}',
                          ]),
                        ),
                        child: Glass.photo(
                          lens: true,
                          radius: 22,
                          height: 44,
                          color: Brand.glassBadge,
                          line: Brand.glassBadgeLine,
                          child: Center(
                            child: KText(
                              'Hire again',
                              b(15),
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ]),
        ],
      );
    },
  );
}
