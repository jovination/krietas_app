import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../view_models/apply_view_model.dart';
import 'campaign_views.dart';

typedef _Reel = ({
  List<Campaign> campaigns,
  String? next,
  Map<String, JobStatus> applied,
});

/// All open campaigns of one brand, one after another. The brief and a short
/// proposal open on top, so nobody loses their place.
class CampaignStoryView extends StatefulWidget {
  const CampaignStoryView(this.id, {super.key});

  final String id;

  @override
  State<CampaignStoryView> createState() => _CampaignStoryViewState();
}

class _CampaignStoryViewState extends State<CampaignStoryView> {
  int? _at;

  /// The price of a proposal that was just sent.
  int? _sent;

  Future<_Reel> _load() async {
    final campaigns = context.read<CampaignRepository>();
    final feed = context.read<FeedRepository>();
    final work = context.read<WorkRepository>();
    final first = await campaigns.byId(widget.id);
    final same = [
      for (final c in await campaigns.open())
        if (c.brand.id == first.brand.id) c,
    ];
    final stories = (await feed.creatorHome()).stories;
    final i = stories.indexWhere((s) => s.person.id == first.brand.id);
    return (
      campaigns: same.any((c) => c.id == first.id) ? same : [first, ...same],
      next: i < 0
          ? null
          : stories
                .skip(i + 1)
                .where((s) => s.campaignId != null)
                .firstOrNull
                ?.campaignId,
      applied: {for (final j in await work.jobs()) j.campaign.id: j.status},
    );
  }

  @override
  Widget build(BuildContext context) => LoadPage<_Reel>(
    quick: true,
    load: _load,
    placeholder: (
      campaigns: [
        Sample.allCampaigns.firstWhere(
          (c) => c.id == widget.id,
          orElse: () => Sample.ocean,
        ),
      ],
      next: null,
      applied: const {},
    ),
    builder: (context, reel, _) {
      final list = reel.campaigns;
      final first = list.indexWhere((c) => c.id == widget.id);
      final at = (_at ?? (first < 0 ? 0 : first)).clamp(0, list.length - 1);
      final c = list[at];
      if (_sent != null) {
        return MomentPage(
          photo: c.photo,
          chipIcon: KIcons.send,
          chipTitle: tsh(_sent!),
          chipSub: c.title,
          title: 'Proposal sent',
          sub: 'We’ll tell you when they reply.',
          action: at + 1 < list.length || reel.next != null
              ? 'Next campaign'
              : 'Browse more campaigns',
          onAction: () {
            setState(() => _sent = null);
            if (at + 1 < list.length || reel.next != null) {
              _move(reel, at, 1);
            } else {
              context.pushReplacement('/c/campaigns');
            }
          },
          second: 'See my applications',
          onSecond: () => context.go('/c/applications'),
        );
      }
      return LightStatusBar(
        scrim: true,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: Motion.of(context, Motion.quick),
                child: Photo(
                  key: ValueKey(c.id),
                  c.photo,
                  shade: Shades.post,
                  child: const SizedBox.expand(),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (by, label) in [
                    (-1, 'Campaign before'),
                    (1, 'Next campaign'),
                  ])
                    Expanded(
                      flex: by < 0 ? 1 : 2,
                      child: Semantics(
                        button: true,
                        label: label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            Feel.pick();
                            _move(reel, at, by);
                          },
                          onHorizontalDragEnd: (d) {
                            final v = d.primaryVelocity ?? 0;
                            if (v.abs() <= 100) return;
                            Feel.pick();
                            _move(reel, at, v < 0 ? 1 : -1);
                          },
                        ),
                      ),
                    ),
                ],
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: kContentWidth),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      topInset(context) - 5,
                      20,
                      bottomInset(context),
                    ),
                    child: _Slide(
                      c,
                      at: at,
                      of: list.length,
                      onBrief: () => _brief(c, reel.applied[c.id]),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  void _move(_Reel reel, int at, int by) {
    final to = at + by;
    if (to >= 0 && to < reel.campaigns.length) {
      setState(() => _at = to);
      return;
    }
    if (by < 0) return;
    context.read<FeedRepository>().seeStories(reel.campaigns.first.brand.id);
    if (reel.next == null) {
      goBack(context, '/c');
    } else {
      context.pushReplacement('/c/campaigns/${reel.next}/story');
    }
  }

  void _brief(Campaign c, JobStatus? applied) => showSheet(
    context,
    c.title,
    (sheet) => VStack(16, [
      KText(
        '${c.brand.name} · closes ${c.closes}',
        r(14),
        color: sheet.k.muted,
      ),
      Row(
        spacing: 10,
        children: [
          for (final (label, value) in [
            ('Budget', 'TZS ${short(c.min)} – ${short(c.max)}'),
            ('Needs', '${c.creators} creators'),
          ])
            Expanded(
              child: KCard(
                gap: 4,
                radius: 24,
                padding: const EdgeInsets.all(16),
                [
                  KText(label, r(13), color: sheet.k.muted),
                  KText(value, b(15)),
                ],
              ),
            ),
        ],
      ),
      LongText(c.brief, r(15)),
      KCard([for (final n in c.needs) TickLine(n)]),
      Btn(
        switch (applied) {
          null => 'Apply',
          JobStatus.pending || JobStatus.notChosen => 'See my proposal',
          _ => 'Open my work',
        },
        () {
          Navigator.pop(sheet);
          switch (applied) {
            case null:
              _apply(c);
            case JobStatus.pending || JobStatus.notChosen:
              context.push('/c/applications');
            case _:
              context.push('/c/work/${c.id}');
          }
        },
      ),
    ]),
  );

  Future<void> _apply(Campaign c) async {
    final vm = newProposal(context, c);
    final price = await showSheet<int>(
      context,
      'Apply',
      (_) => _ApplySheet(vm),
    );
    vm.dispose();
    if (mounted && price != null) setState(() => _sent = price);
  }
}

class _Slide extends StatelessWidget {
  const _Slide(
    this.campaign, {
    required this.at,
    required this.of,
    required this.onBrief,
  });

  final Campaign campaign;
  final int at, of;
  final VoidCallback onBrief;

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    // Words let taps through to the two halves behind them.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Campaign ${at + 1} of $of',
          child: Row(
            spacing: 6,
            children: [
              for (var i = 0; i < of; i++)
                Expanded(
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: i <= at ? Brand.green : const Color(0x80FFFFFF),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Gap(14),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Tap(
                label: c.brand.name,
                onTap: () => context.push('/people/${c.brand.id}'),
                child: Row(
                  spacing: 10,
                  children: [
                    Photo.round(c.brand.photo, 40),
                    Expanded(
                      child: TitleSub(
                        c.brand.name,
                        'Closes ${c.closes}',
                        size: 14,
                        subSize: 12,
                        color: Colors.white,
                        subColor: Colors.white,
                        verified: c.brand.verified,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            RoundBtn(
              KIcons.x,
              () => goBack(context, '/c'),
              label: 'Close',
              onPhoto: true,
            ),
          ],
        ),
        const Spacer(),
        IgnorePointer(
          child: VStack(14, align: CrossAxisAlignment.start, [
            KText(c.title, h(32), color: Colors.white, max: 2),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in [
                  'TZS ${short(c.min)} – ${short(c.max)}',
                  for (final p in c.platforms) p.label,
                  c.followers,
                  '${c.creators} creators',
                ])
                  Glass.photo(
                    lens: false,
                    radius: 40,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    child: KText(t, b(14), color: Colors.white),
                  ),
              ],
            ),
            // Large text: the brief is one tap away.
            if (MediaQuery.textScalerOf(context).scale(16) < 21)
              KText(c.brief, r(16), color: Colors.white, max: 3),
          ]),
        ),
        const Gap(18),
        Glass.panel(
          radius: 38,
          padding: const EdgeInsets.all(8),
          child: Row(
            spacing: 8,
            children: [
              _round(KIcons.x, 'Not for me', () => goBack(context, '/c')),
              _round(KIcons.send, 'Share', () => shareCampaign(context, c)),
              Expanded(child: Btn('See brief', onBrief)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _round(KIcons icon, String label, VoidCallback run) => Tap(
    label: label,
    onTap: run,
    child: Container(
      width: 72,
      height: 60,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x29FFFFFF),
        borderRadius: BorderRadius.circular(60),
      ),
      child: KIcon(icon, size: 24, color: Colors.white),
    ),
  );
}

class _ApplySheet extends StatelessWidget {
  const _ApplySheet(this.vm);

  final ApplyViewModel vm;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: vm,
    builder: (context, _) {
      final c = vm.campaign;
      return VStack(18, [
        KText('${c.title} · ${c.brand.name}', r(14), color: context.k.muted),
        KCard(gap: 14, padding: const EdgeInsets.all(18), [
          Column(
            spacing: 4,
            children: [
              KText('Your price', m(14), color: context.k.muted),
              FittedBox(child: KText(tsh(vm.price), h(40))),
            ],
          ),
          PriceSlider(
            vm.price.toDouble(),
            c.min.toDouble(),
            c.max.toDouble(),
            vm.setPrice,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              KText('TZS ${short(c.min)}', r(12), color: context.k.muted),
              KText('TZS ${short(c.max)}', r(12), color: context.k.muted),
            ],
          ),
        ]),
        Field(
          'Your idea',
          value: vm.idea,
          lines: 4,
          hint: 'My mum and I film breakfast every weekend…',
          onChanged: vm.setIdea,
        ),
        if (vm.choices.isNotEmpty)
          VStack(10, [
            KText('Show past work', m(15)),
            TileRow([
              for (final (p, n, key) in vm.choices)
                PhotoTile(
                  p,
                  n,
                  vm.past.contains(key),
                  () => vm.togglePast(key),
                ),
            ]),
          ]),
        Fact(
          'You receive after the ${plainPercent(CreatorSplit.percent)} fee',
          tsh(vm.split.receives),
        ),
        Btn(
          'Send proposal',
          () async {
            final nav = Navigator.of(context);
            try {
              await vm.send();
              if (context.mounted) nav.pop(vm.price);
            } on StateError {
              if (!context.mounted) return;
              toast(context, 'You have already applied');
              nav.pop();
            } on Exception {
              // A real answer was already shown.
              if (context.mounted && isSample(context)) {
                toast(context, 'That didn’t send. Try again', icon: KIcons.x);
              }
            }
          },
          enabled: vm.ideaReady,
          busy: vm.sending,
        ),
      ]);
    },
  );
}
