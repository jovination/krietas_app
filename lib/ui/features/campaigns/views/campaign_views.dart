import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../../guest/views/guest_views.dart';
import '../view_models/apply_view_model.dart';

/// Choices in the campaign filter sheet.
class CampaignFilter {
  String category = 'All';
  Set<String> content = {};
  Set<Platform> platforms = {};
  RangeValues budget = const RangeValues(50000, 1000000);

  bool get isOn =>
      category != 'All' ||
      content.isNotEmpty ||
      platforms.isNotEmpty ||
      budget.start > 50000 ||
      budget.end < 1000000;

  bool allows(Campaign c) =>
      (category == 'All' ||
          c.category == category ||
          (category == 'Food & Beverage' && c.category == 'Food')) &&
      (content.isEmpty || c.contentTypes.any(content.contains)) &&
      (platforms.isEmpty || c.platforms.any(platforms.contains)) &&
      c.max >= budget.start &&
      c.min <= budget.end;
}

/// Open campaigns, for creators and for guests.
class BrowseCampaignsView extends StatefulWidget {
  const BrowseCampaignsView({super.key, this.guest = false});

  final bool guest;

  @override
  State<BrowseCampaignsView> createState() => _BrowseCampaignsViewState();
}

class _BrowseCampaignsViewState extends State<BrowseCampaignsView> {
  static const _sorts = ['Newest', 'Highest budget', 'Deadline soon'];
  String _sort = _sorts.first;
  String _query = '';
  CampaignFilter _filter = CampaignFilter();

  List<Campaign> _shown(List<Campaign> all) {
    final q = _query.toLowerCase();
    final list = all
        .where(
          (c) =>
              _filter.allows(c) &&
              '${c.title} ${c.brand.name}'.toLowerCase().contains(q),
        )
        .toList();
    if (_sort == 'Highest budget') list.sort((a, b) => b.max.compareTo(a.max));
    if (_sort == 'Deadline soon') {
      list.sort((a, b) {
        final first = parseLongDay(a.deadline);
        final second = parseLongDay(b.deadline);
        if (first == null && second != null) return 1;
        if (first != null && second == null) return -1;
        final byDate = first == null ? 0 : first.compareTo(second!);
        return byDate != 0 ? byDate : all.indexOf(a).compareTo(all.indexOf(b));
      });
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final page = LoadPage(
      keep: true,
      load: context.read<CampaignRepository>().open,
      placeholder: Sample.campaigns,
      builder: (context, all, loader) {
        final list = _shown(all);
        return KPage(
          glow: true,
          bottomSpace: Room.bar,
          top: widget.guest ? const GuestBar() : const HomeBar(Role.creator),
          onRefresh: loader.load,
          children: [
            widget.guest
                ? const GuestTabs(1)
                : GlassTabs(const ['For you', 'Campaigns', 'My work'], 1, (i) {
                    if (i == 0) context.go('/c');
                    if (i == 2) context.push('/c/applications');
                  }),
            SearchField(
              'Search campaigns or brands',
              onChanged: (v) => setState(() => _query = v),
              button: KIcons.filter,
              buttonLabel: _filter.isOn ? 'Filters, on' : 'Filters',
              onButton: () async {
                final f = await _openFilter(context, _filter, all);
                if (f != null) setState(() => _filter = f);
              },
            ),
            ChipRow(
              items: _sorts,
              value: _sort,
              label: (s) => s,
              onChanged: (s) => setState(() => _sort = s),
            ),
            if (list.isEmpty)
              EmptyState(
                photos: const [
                  Photos.goldenHour,
                  Photos.fourPhones,
                  Photos.funkyPhone,
                ],
                title: 'No matches',
                sub: 'We looked everywhere. Try fewer filters or another word.',
                action: 'Clear filters',
                onAction: () => setState(() {
                  _filter = CampaignFilter();
                  _query = '';
                }),
              ),
            MoreList([
              for (final c in list)
                CampaignCard(
                  c,
                  onTap: () => context.push(
                    widget.guest
                        ? '/guest/campaigns/${c.id}'
                        : '/c/campaigns/${c.id}',
                  ),
                  onMore: () => widget.guest
                      ? joinSheet(context)
                      : campaignOptions(context, c),
                ),
            ]),
          ],
        );
      },
    );
    return widget.guest
        ? GuestShell(child: page)
        : TabPage(role: Role.creator, index: 1, child: page);
  }
}

void campaignOptions(BuildContext context, Campaign c) => showSheet(
  context,
  null,
  (sheet) => RowsCard([
    LinkRow(
      'Share',
      icon: KIcons.send,
      onTap: () {
        Navigator.pop(sheet);
        shareCampaign(context, c);
      },
    ),
    LinkRow(
      'Report',
      icon: KIcons.flag,
      onTap: () {
        Navigator.pop(sheet);
        reportSheet(context, c.id, campaign: true);
      },
    ),
  ]),
);

void shareCampaign(BuildContext context, Campaign c) => shareSheet(
  context,
  link: isSample(context)
      ? 'krietas.com/campaigns/${c.id}'
      : 'krietas.com/creator/campaigns/${c.id}',
  sub: c.title,
  photo: c.photo,
);

Future<CampaignFilter?> _openFilter(
  BuildContext context,
  CampaignFilter now,
  List<Campaign> all,
) {
  var f = CampaignFilter()
    ..category = now.category
    ..content = {...now.content}
    ..platforms = {...now.platforms}
    ..budget = now.budget;
  return showSheet<CampaignFilter>(
    context,
    'Filters',
    (sheet) => StatefulBuilder(
      builder: (sheet, set) {
        final n = all.where(f.allows).length;
        void flip<T>(Set<T> s, T v) =>
            set(() => s.contains(v) ? s.remove(v) : s.add(v));
        return VStack(18, [
          KText('Category', b(14)),
          ChipWrap(
            const [
              'All',
              'Food & Beverage',
              'Beauty',
              'Tech',
              'Travel',
              'Fashion',
            ],
            (x) => x == f.category,
            (x) => set(() => f.category = x),
          ),
          KText('Content type', b(14)),
          ChipWrap(
            const ['Video', 'Photo', 'Story', 'Live'],
            f.content.contains,
            (x) => flip(f.content, x),
          ),
          KText('Platform', b(14)),
          ChipWrap(
            [for (final p in Platform.values) p.label],
            (x) => f.platforms.any((p) => p.label == x),
            (x) => flip(
              f.platforms,
              Platform.values.firstWhere((p) => p.label == x),
            ),
          ),
          VStack(12, [
            Row(
              children: [
                Expanded(child: KText('Budget', b(14))),
                KText(
                  'TSH ${short(f.budget.start.round())} – TSH ${short(f.budget.end.round())}',
                  b(14),
                  color: sheet.k.tintText,
                ),
              ],
            ),
            PriceRange(
              f.budget,
              50000,
              1000000,
              (v) => set(() => f.budget = v),
              step: 50000,
            ),
          ]),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Btn(
                  'Clear',
                  () => set(() => f = CampaignFilter()),
                  kind: BtnKind.outline,
                ),
              ),
              Expanded(
                child: Btn(
                  n == 1 ? 'Show 1 result' : 'Show $n results',
                  () => Navigator.pop(sheet, f),
                  enabled: n > 0,
                ),
              ),
            ],
          ),
        ]);
      },
    ),
  );
}

typedef _CampaignAndJob = ({Campaign campaign, Job? job});

/// The brief, for creators and guests.
class CampaignDetailView extends StatelessWidget {
  const CampaignDetailView(
    this.id, {
    super.key,
    this.guest = false,
    this.readOnly = false,
  });

  /// Brands and admins can read it but not apply.
  final bool readOnly;

  final String id;
  final bool guest;

  Future<_CampaignAndJob> Function() _load(
    CampaignRepository campaigns,
    WorkRepository work,
  ) =>
      () async => (
        campaign: await campaigns.byId(id),
        job: guest || readOnly ? null : await work.job(id),
      );

  @override
  Widget build(BuildContext context) => LoadPage<_CampaignAndJob>(
    load: _load(context.read(), context.read()),
    placeholder: (campaign: Sample.ramadan, job: null),
    builder: (context, v, _) {
      final c = v.campaign;
      final job = v.job;
      return KPage(
        title: 'Campaign',
        action: RoundBtn(
          KIcons.share,
          () => shareCampaign(context, c),
          label: 'Share',
          glass: true,
        ),
        footer: [
          if (readOnly)
            ...const []
          else if (guest)
            Btn('Join to apply', () => joinSheet(context, campaignId: c.id))
          else if (job == null)
            Btn(
              'Apply to campaign',
              () => context.push('/c/campaigns/$id/apply'),
            )
          else if (job.status == JobStatus.pending ||
              job.status == JobStatus.notChosen)
            Btn('See my proposal', () => context.push('/c/applications'))
          else
            Btn('Open my work', () => context.push('/c/work/$id')),
        ],
        children: [
          CampaignCover(c, switch (job?.status) {
            null => 'Open',
            JobStatus.pending => 'Applied',
            JobStatus.notChosen => 'Not chosen',
            _ => 'Accepted',
          }, tone: job?.status == JobStatus.notChosen ? Tone.quiet : Tone.good),
          VStack(10, [
            StatRow([
              ('TSH ${short(c.min)} – ${short(c.max)}', 'Budget'),
              (c.lastDay, 'Deadline'),
            ], size: 16),
            StatRow([
              ('${c.creators}', 'Creators needed'),
              (
                c.minFollowers.isEmpty ? 'Any' : c.minFollowers,
                'Minimum followers',
              ),
            ], size: 16),
          ]),
          KCard([
            KText('The brief', b(18)),
            KText(c.brief, r(14)),
            const HairLine(),
            KText('Requirements', b(18)),
            for (final n in c.needs) TickLine(n),
          ]),
          KCard(padding: const EdgeInsets.all(16), [
            LinkRow(
              c.brand.name,
              sub: dots([
                c.brand.handle,
                if (c.brand.stats.firstOrNull case final s?)
                  '${s.$1} campaigns',
              ]),
              photo: c.brand.photo,
              onTap: () => guest
                  ? joinSheet(context)
                  : context.push('/people/${c.brand.id}'),
            ),
          ]),
        ],
      );
    },
  );
}

/// Three steps: price, idea, check.
class ApplyView extends StatefulWidget {
  const ApplyView(this.id, {super.key});

  final String id;

  @override
  State<ApplyView> createState() => _ApplyViewState();
}

class _ApplyViewState extends State<ApplyView> {
  late final Future<Job?> _existing = context.read<WorkRepository>().job(
    widget.id,
  );
  @override
  Widget build(BuildContext context) => LoadPage<_CampaignAndJob>(
    load: () async {
      final campaigns = context.read<CampaignRepository>();
      final existing = _existing;
      return (campaign: await campaigns.byId(widget.id), job: await existing);
    },
    placeholder: (campaign: Sample.ramadan, job: null),
    builder: (context, record, _) => record.job != null
        ? CampaignDetailView(widget.id)
        : ChangeNotifierProvider(
            key: ValueKey(Skeleton.of(context)),
            create: (context) => newProposal(context, record.campaign),
            child: const _ApplySteps(),
          ),
  );
}

/// A proposal with the work this creator can add to it.
ApplyViewModel newProposal(BuildContext context, Campaign c) {
  final work = context.read<WorkRepository>();
  if (isSample(context)) {
    return ApplyViewModel(
      work,
      c,
      const [
        (Photos.goldenHour, 'Golden hour', 'Golden hour'),
        (Photos.reach, 'One take', 'One take'),
        (Photos.limeCase, 'Funky', 'Funky'),
      ],
      past: {'Golden hour', 'One take'},
    );
  }
  final mine = context.read<ProfileRepository>().ownerProfile(Role.creator);
  return ApplyViewModel(work, c, [
    for (final (i, w) in mine.portfolio.take(6).indexed)
      if (w.photo.isNotEmpty)
        (w.photo, w.title.isEmpty ? 'Work ${i + 1}' : w.title, w.photo),
  ]);
}

class _ApplySteps extends StatefulWidget {
  const _ApplySteps();

  @override
  State<_ApplySteps> createState() => _ApplyStepsState();
}

class _ApplyStepsState extends State<_ApplySteps> {
  int _step = 1;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ApplyViewModel>();
    final c = vm.campaign;
    void to(int s) => setState(() => _step = s);
    return StepBack(
      step: _step,
      onStep: to,
      child: switch (_step) {
        1 => StepPage(
          key: const ValueKey(1),
          step: 1,
          of: 3,
          title: 'Name your price',
          sub:
              'The brand set a range of TSH ${short(c.min)} – ${short(c.max)}.',
          next: 'Continue',
          onNext: () => to(2),
          children: [
            CampaignMini(c),
            KCard(gap: 16, padding: const EdgeInsets.all(18), [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  spacing: 4,
                  children: [
                    KText('Your price', m(14), color: context.k.muted),
                    KText('TSH ${MoneyText.group(vm.price)}', h(40)),
                  ],
                ),
              ),
              VStack(6, [
                PriceSlider(
                  vm.price.toDouble(),
                  c.min.toDouble(),
                  c.max.toDouble(),
                  vm.setPrice,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    KText('TSH ${short(c.min)}', r(12), color: context.k.muted),
                    KText('TSH ${short(c.max)}', r(12), color: context.k.muted),
                  ],
                ),
              ]),
            ]),
            _Split(vm),
          ],
        ),
        2 => StepPage(
          key: const ValueKey(2),
          step: 2,
          of: 3,
          title: 'Why you’re the right fit',
          sub: 'Say what you would film and who would watch it.',
          next: 'Continue',
          enabled: vm.ideaReady,
          onNext: () => to(3),
          onBack: () => to(1),
          children: [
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
          ],
        ),
        _ => StepPage(
          key: const ValueKey(3),
          step: 3,
          of: 3,
          title: 'Ready to send?',
          sub: 'You can’t edit a proposal after the brand opens it.',
          next: 'Send proposal',
          busy: vm.sending,
          onBack: () => to(2),
          onNext: () async {
            try {
              await vm.send();
            } on StateError {
              if (context.mounted) {
                toast(context, 'You have already applied');
                context.go('/c/campaigns/${c.id}');
              }
              return;
            } on ApiException {
              return;
            } on OfflineException {
              return;
            }
            if (context.mounted) {
              context.pushReplacement(
                '/c/campaigns/${c.id}/sent?price=${vm.price}',
              );
            }
          },
          children: [
            CampaignMini(c),
            KCard(padding: const EdgeInsets.all(18), [
              KText('Your idea', r(13), color: context.k.muted),
              KText(vm.idea, m(16)),
              Fact(
                'Past work',
                vm.past.length == 1 ? '1 piece' : '${vm.past.length} pieces',
              ),
            ]),
            _Split(vm),
            const Note(
              'Krietas holds the payment and releases it when the brand approves your work.',
            ),
          ],
        ),
      },
    );
  }
}

/// Makes the phone's back button go one step back inside a form.
class StepBack extends StatelessWidget {
  const StepBack({
    super.key,
    required this.step,
    required this.onStep,
    required this.child,
  });

  final int step;
  final ValueChanged<int> onStep;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: step == 1,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) onStep(step - 1);
    },
    child: StepTurn(step: step, child: child),
  );
}

class _Split extends StatelessWidget {
  const _Split(this.vm);

  final ApplyViewModel vm;

  @override
  Widget build(BuildContext context) =>
      KCard(padding: const EdgeInsets.all(18), [
        Fact('Your price', 'TSH ${MoneyText.group(vm.price)}'),
        Fact(
          'Platform fee (${plainPercent(CreatorSplit.percent)})',
          '− TSH ${MoneyText.group(vm.split.fee)}',
        ),
        const HairLine(),
        Fact(
          'You receive',
          'TSH ${MoneyText.group(vm.split.receives)}',
          big: true,
        ),
      ]);
}

class ProposalSentView extends StatelessWidget {
  const ProposalSentView(this.id, this.price, {super.key});

  final String id;
  final int price;

  @override
  Widget build(BuildContext context) => LoadPage(
    load: () => context.read<CampaignRepository>().byId(id),
    placeholder: Sample.ramadan,
    builder: (context, c, _) => MomentPage(
      photo: Photos.reach,
      chipIcon: KIcons.send,
      chipTitle: 'TSH ${MoneyText.group(price)}',
      chipSub: c.title,
      title: 'Proposal sent',
      sub:
          '${c.brand.name} will review it. You’ll get a notification when they reply.',
      extra: Glass.photo(
        radius: 32,
        color: Brand.glassBadge,
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
        child: Row(
          spacing: 12,
          children: [
            const KIcon(KIcons.verified, size: 24, color: Colors.white),
            Expanded(
              child: TitleSub(
                'Be seen first',
                '${c.creators} places, closes ${c.closes}',
                size: 14,
                subSize: 12,
                color: Colors.white,
                subColor: Colors.white,
              ),
            ),
            SmallBtn(
              'Get the badge',
              () => context.push('/c/badge'),
              kind: BtnKind.primary,
            ),
          ],
        ),
      ),
      action: 'See my applications',
      onAction: () => context.go('/c/applications'),
      second: 'Browse more campaigns',
      onSecond: () => context.go('/c/campaigns'),
    ),
  );
}
