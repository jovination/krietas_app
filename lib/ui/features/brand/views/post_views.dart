import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_brand.dart';
import '../../../../domain/models/brand.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../setup/views/pickers.dart';
import '../view_models/post_view_model.dart';

const categoryTiles = [
  (Photos.coffee, 'Food'),
  (Photos.skincare, 'Beauty'),
  (Photos.laptop, 'Tech'),
  (Photos.goldenHour, 'Travel'),
  (Photos.handbags, 'Fashion'),
  (Photos.friends, 'Lifestyle'),
];

/// Asks a brand to verify first. Returns true when posting can start.
Future<bool> readyToPost(BuildContext context) async {
  final b0 = await context.read<BrandRepository>().business();
  if (b0.kyc == Kyc.approved) return true;
  if (!context.mounted) return false;
  showSheet(
    context,
    null,
    (sheet) => VStack(18, [
      const Center(
        child: IconDot(
          KIcons.verified,
          size: 64,
          bg: Brand.green,
          fg: Colors.black,
        ),
      ),
      KText('Verify once to post', h(24), align: TextAlign.center),
      KText(
        'You need your TIN, NIDA and a photo of each.',
        r(15),
        color: sheet.k.muted,
        align: TextAlign.center,
      ),
      Btn('Verify my business', () {
        Navigator.pop(sheet);
        context.push('/b/verification/edit');
      }),
      Btn('Later', () => Navigator.pop(sheet), kind: BtnKind.light),
    ]),
  );
  return false;
}

void startCampaign(BuildContext context) async {
  if (await readyToPost(context) && context.mounted) context.push('/b/post');
}

/// Six short steps from a picture to "Check and post".
class PostCampaignView extends StatelessWidget {
  const PostCampaignView({super.key, this.from, this.again = false});

  /// Draft or old campaign to start from.
  final String? from;
  final bool again;

  @override
  Widget build(BuildContext context) {
    if (from == null) return _start(context, null);
    return LoadPage(
      load: () => context.read<BrandRepository>().brandCampaign(from!),
      placeholder: SampleBrand.campaigns.first,
      builder: (context, c, _) => _start(context, c),
    );
  }

  Widget _start(BuildContext context, BrandCampaign? c) =>
      ChangeNotifierProvider(
        key: ValueKey(Skeleton.of(context)),
        create: (x) => PostViewModel(
          x.read(),
          x.read<ProfileRepository>().ownerProfile(Role.brand),
          from: c,
          again: again,
        ),
        child: _PostSteps(c == null ? 1 : 6),
      );
}

class _PostSteps extends StatefulWidget {
  const _PostSteps(this.first);

  final int first;

  @override
  State<_PostSteps> createState() => _PostStepsState();
}

class _PostStepsState extends State<_PostSteps> {
  late int _step = widget.first;

  void _to(int s) => setState(() => _step = s);

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PostViewModel>();
    StepPage page(
      int n,
      String title,
      String sub, {
      required List<Widget> children,
      bool ok = true,
    }) => StepPage(
      key: ValueKey(n),
      step: n,
      of: 6,
      title: title,
      sub: sub,
      next: n == 6 ? 'Submit for review' : 'Continue',
      enabled: ok,
      busy: vm.busy,
      onBack: n == 1 ? null : () => _to(n - 1),
      action: RoundBtn(
        KIcons.x,
        () => _leave(context, vm),
        label: 'Leave',
        glass: true,
      ),
      skip: n == 6 ? 'Save draft' : null,
      onSkip: n == 6
          ? () async {
              final done = await worked(vm.save(draft: true));
              if (done && context.mounted) context.go('/b/campaigns');
            }
          : null,
      onNext: n < 6
          ? () => _to(n + 1)
          : () async {
              final done = await worked(vm.save(draft: false));
              if (done && context.mounted) {
                context.go(
                  '/b/post/sent?title=${Uri.encodeComponent(vm.title)}',
                );
              }
            },
      children: children,
    );
    final c = vm.campaign;
    return StepBack(
      step: _step,
      onStep: _to,
      child: switch (_step) {
        1 => page(
          1,
          'What are you making?',
          'A good picture is the first thing creators see.',
          ok: vm.title.trim().length > 2,
          children: [
            CoverPicker(vm.photo, (p) => vm.change(() => vm.photo = p)),
            Field(
              'Campaign name',
              icon: KIcons.edit2,
              value: vm.title,
              hint: 'Ramadan breakfast stories',
              onChanged: (v) => vm.change(() => vm.title = v),
            ),
          ],
        ),
        2 => page(
          2,
          'Tell creators the idea',
          'Pick one category, then say what you want.',
          ok: vm.brief.trim().length > 9,
          children: [
            TileRow([
              for (final (p, n) in categoryTiles)
                PhotoTile(
                  p,
                  n,
                  vm.category == n,
                  () => vm.change(() => vm.category = n),
                ),
            ]),
            Field(
              'Your brief',
              lines: 5,
              value: vm.brief,
              hint: 'Show how your family breaks the fast. Warm light, real kitchen.',
              onChanged: (v) => vm.change(() => vm.brief = v),
            ),
          ],
        ),
        3 => page(
          3,
          'Set your budget',
          'Creators propose a price inside this range.',
          children: [
            BudgetCard(
              vm.min,
              vm.max,
              (a, z) => vm.change(() {
                vm.min = a;
                vm.max = z;
              }),
            ),
            KCard(padding: const EdgeInsets.all(18), [
              Row(
                spacing: 12,
                children: [
                  const Expanded(
                    child: TitleSub('Creators needed', 'You choose each one'),
                  ),
                  RoundBtn(
                    KIcons.minus,
                    vm.places == 1 ? null : () => vm.change(() => vm.places--),
                    label: 'One less',
                    bg: context.k.quiet,
                  ),
                  SizedBox(
                    width: 28,
                    child: KText(
                      '${vm.places}',
                      b(20),
                      align: TextAlign.center,
                    ),
                  ),
                  RoundBtn(
                    KIcons.plus,
                    () => vm.change(() => vm.places++),
                    label: 'One more',
                    bg: Brand.green,
                    fg: Colors.black,
                  ),
                ],
              ),
            ]),
            KCard(
              radius: 28,
              gap: 6,
              color: context.k.tint,
              padding: const EdgeInsets.all(18),
              [
                Row(
                  children: [
                    Expanded(
                      child: KText(
                        'Highest total',
                        r(15),
                        color: context.k.tintText,
                      ),
                    ),
                    KText(
                      tsh(vm.max * vm.places),
                      b(18),
                      color: context.k.tintText,
                    ),
                  ],
                ),
                KText(
                  'You pay only when you hire a creator.',
                  r(14),
                  color: context.k.tintText,
                ),
              ],
            ),
          ],
        ),
        4 => page(
          4,
          'When do you need it?',
          'Creators must send their work by this day.',
          children: [
            Calendar(vm.day, (d) => vm.change(() => vm.day = d)),
            Note(
              vm.daysLeft == 1
                  ? 'That gives creators one day from today.'
                  : 'That gives creators ${vm.daysLeft} days from today.',
              icon: KIcons.clock,
            ),
          ],
        ),
        5 => page(
          5,
          'Who is it for?',
          'Choose where the work goes and who can apply.',
          ok: vm.platforms.isNotEmpty && vm.content.isNotEmpty,
          children: [
            VStack(10, [
              KText('Where it is posted', m(15)),
              TileRow([
                for (final p in Platform.values)
                  IconTile(
                    p.icon,
                    p.label,
                    vm.platforms.contains(p),
                    () => vm.change(() => _flip(vm.platforms, p)),
                  ),
              ]),
            ]),
            VStack(10, [
              KText('What you want', m(15)),
              TileRow([
                for (final (i, n) in const [
                  (KIcons.playFill, 'Video'),
                  (KIcons.camera, 'Photo'),
                  (KIcons.clock, 'Story'),
                ])
                  IconTile(
                    i,
                    n,
                    vm.content.contains(n),
                    () => vm.change(() => _flip(vm.content, n)),
                  ),
              ]),
            ]),
            KCard(padding: const EdgeInsets.all(18), [
              Row(
                children: [
                  Expanded(child: KText('Followers, at least', b(16))),
                  KText(groupDigits(vm.minFollowers), b(18)),
                ],
              ),
              PriceSlider(
                vm.followers.toDouble(),
                0,
                PostViewModel.steps.length - 1,
                (v) => vm.change(() => vm.followers = v.round()),
                label: 'Minimum followers',
                format: (v) =>
                    '${groupDigits(PostViewModel.steps[v.round()])} followers',
                step: 1,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KText('1K', r(12), color: context.k.muted),
                  KText('1M', r(12), color: context.k.muted),
                ],
              ),
            ]),
            KCard(padding: const EdgeInsets.all(18), [
              KText('Requirements', b(16)),
              for (final n in vm.needs)
                Tap(
                  label: 'Remove $n',
                  onTap: () => vm.change(() => vm.needs.remove(n)),
                  child: TickLine(n),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: SmallBtn(
                  'Add a requirement',
                  () => _addNeed(context, vm),
                  kind: BtnKind.light,
                ),
              ),
            ]),
          ],
        ),
        _ => page(
          6,
          'Check and post',
          'We review it, then creators can apply.',
          ok: vm.title.trim().isNotEmpty,
          children: [
            CampaignCover(c, 'Preview', tone: Tone.quiet),
            KCard([
              Fact('Budget', 'TSH ${short(c.min)} – ${short(c.max)}'),
              Fact('Deadline', c.lastDay),
              Fact('Creators needed', '${vm.places}'),
              Fact('Platforms', c.platforms.map((p) => p.label).join(', ')),
              Fact('Minimum followers', c.minFollowers),
              Fact('Category', c.category),
              Fact('Content type', c.contentTypes.join(', ')),
              Fact('Highest total', tsh(c.max * vm.places)),
              Fact('Brief', c.brief),
              for (final requirement in c.needs) TickLine(requirement),
            ]),
          ],
        ),
      },
    );
  }

  static void _flip<T>(Set<T> set, T v) =>
      set.contains(v) ? set.remove(v) : set.add(v);

  void _addNeed(BuildContext context, PostViewModel vm) {
    var text = '';
    showSheet(
      context,
      'Add a requirement',
      (sheet) => VStack(18, [
        Field(
          'What must the creator do?',
          hint: 'Mention the new flavour',
          onChanged: (v) => text = v,
        ),
        Btn('Add', () {
          if (text.trim().isEmpty) return;
          Navigator.pop(sheet);
          vm.change(() => vm.needs = [...vm.needs, text.trim()]);
        }),
      ]),
    );
  }

  void _leave(BuildContext context, PostViewModel vm) => showSheet(
    context,
    'Leave this draft?',
    (sheet) => VStack(18, [
      KText('We’ll keep what you wrote in My campaigns.', r(16)),
      Btn('Keep writing', () => Navigator.pop(sheet), kind: BtnKind.outline),
      Btn('Save and leave', () async {
        Navigator.pop(sheet);
        final done = await worked(vm.save(draft: true));
        if (done && context.mounted) context.go('/b/campaigns');
      }, kind: BtnKind.dark),
    ]),
  );
}

/// Room for a cover. With one there is a glass "Change cover" button on it.
class CoverPicker extends StatelessWidget {
  const CoverPicker(this.photo, this.onChanged, {super.key});

  final String photo;
  final ValueChanged<String> onChanged;

  Future<void> _choose(BuildContext context) async {
    final p = await choosePhoto(context, title: 'Choose a cover');
    if (context.mounted && p != null) onChanged(p);
  }

  @override
  Widget build(BuildContext context) => photo.isEmpty
      ? Tap(
          label: 'Add a cover',
          onTap: () => _choose(context),
          child: Container(
            height: 260,
            decoration: BoxDecoration(
              color: context.k.card,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 12,
              children: [
                IconDot(KIcons.imagePlus, size: 64, bg: context.k.page),
                KText('Add a cover', b(15)),
              ],
            ),
          ),
        )
      : _cover(context);

  Widget _cover(BuildContext context) => Photo(
    photo,
    height: 260,
    radius: 32,
    padding: const EdgeInsets.all(14),
    child: Align(
      alignment: Alignment.bottomRight,
      child: Tap(
        label: 'Change cover',
        onTap: () => _choose(context),
        child: Glass.photo(
          lens: true,
          radius: 22,
          height: 44,
          color: Brand.glassBadge,
          line: Brand.glassBadgeLine,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              const KIcon(KIcons.imagePlus, size: 20, color: Colors.white),
              KText('Change cover', b(15), color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Budget range for one creator.
class BudgetCard extends StatelessWidget {
  const BudgetCard(this.min, this.max, this.onChanged, {super.key});

  final int min, max;
  final void Function(int, int) onChanged;

  @override
  Widget build(BuildContext context) =>
      KCard(gap: 16, padding: const EdgeInsets.all(18), [
        Column(
          spacing: 4,
          children: [
            KText('For each creator', m(14), color: context.k.muted),
            FittedBox(child: KText('TSH ${short(min)} – ${short(max)}', h(40))),
          ],
        ),
        VStack(6, [
          PriceRange(
            RangeValues(min.toDouble(), max.toDouble()),
            50000,
            1000000,
            (v) => onChanged(v.start.round(), v.end.round()),
            step: 50000,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              KText('TSH 50K', r(12), color: context.k.muted),
              KText('TSH 1M', r(12), color: context.k.muted),
            ],
          ),
        ]),
      ]);
}

class PostSentView extends StatelessWidget {
  const PostSentView(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => MomentPage(
    photo: Photos.redPhone,
    chipIcon: KIcons.clock,
    chipTitle: title,
    chipSub: 'Sent for review',
    title: 'In review',
    sub: 'We’ll tell you when it is live.',
    action: 'See my campaigns',
    onAction: () => context.go('/b/campaigns'),
    second: 'Go to home',
    onSecond: () => context.go('/b'),
  );
}

/// Three steps to change a campaign that is already posted.
class EditCampaignView extends StatelessWidget {
  const EditCampaignView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => LoadPage<BrandCampaign?>(
    load: () => context.read<BrandRepository>().brandCampaign(id),
    placeholder: SampleBrand.campaigns.first,
    builder: (context, c, _) => c == null
        ? const NoCampaign()
        : _EditSteps(c, key: ValueKey(Skeleton.of(context))),
  );
}

class _EditSteps extends StatefulWidget {
  const _EditSteps(this.campaign, {super.key});

  final BrandCampaign campaign;

  @override
  State<_EditSteps> createState() => _EditStepsState();
}

class _EditStepsState extends State<_EditSteps> {
  int _step = 1;
  late Campaign _c = widget.campaign.campaign;
  late DateTime _day =
      parseLongDay(_c.deadline) ?? DateTime.now().add(const Duration(days: 16));
  bool _busy = false;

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
        title: 'Edit your campaign',
        sub: 'Picture, name and brief.',
        next: 'Continue',
        enabled: _c.title.trim().isNotEmpty,
        onNext: () => _to(2),
        children: [
          CoverPicker(
            _c.photo,
            (p) => setState(() => _c = _c.copyWith(photo: p)),
          ),
          Field(
            'Campaign name',
            icon: KIcons.edit2,
            value: _c.title,
            onChanged: (v) => setState(() => _c = _c.copyWith(title: v)),
          ),
          Field(
            'Your brief',
            lines: 4,
            value: _c.brief,
            onChanged: (v) => _c = _c.copyWith(brief: v),
          ),
        ],
      ),
      2 => StepPage(
        key: const ValueKey(2),
        step: 2,
        of: 3,
        title: 'Edit the budget',
        sub: 'New proposals use the new range.',
        next: 'Continue',
        onNext: () => _to(3),
        onBack: () => _to(1),
        children: [
          BudgetCard(
            _c.min,
            _c.max,
            (a, z) => setState(() => _c = _c.copyWith(min: a, max: z)),
          ),
          const Note('Creators you already hired keep their agreed price.'),
        ],
      ),
      _ => StepPage(
        key: const ValueKey(3),
        step: 3,
        of: 3,
        title: 'Edit the deadline',
        sub: 'Creators with open work get a notification.',
        next: 'Save changes',
        busy: _busy,
        onBack: () => _to(2),
        onNext: () async {
          setState(() => _busy = true);
          final old = widget.campaign;
          final again = old.stage == CampaignStage.changes;
          await context.read<BrandRepository>().saveCampaign(
            old.copyWith(
              campaign: _c.copyWith(
                closes: shortDay(_day),
                deadline: longDay(_day),
              ),
              daysLeft: _day.difference(DateTime.now()).inDays + 1,
              stage: again ? CampaignStage.review : null,
              note: again ? 'Sent today' : null,
            ),
          );
          if (!context.mounted) return;
          toast(context, again ? 'Sent for review' : 'Changes saved');
          goBack(context, '/b/campaigns/${old.id}');
        },
        children: [Calendar(_day, (d) => setState(() => _day = d))],
      ),
    },
  );
}

class NoCampaign extends StatelessWidget {
  const NoCampaign({super.key});

  @override
  Widget build(BuildContext context) => KPage(
    title: 'My campaigns',
    children: [
      EmptyState(
        photos: const [Photos.limeCase, Photos.fourPhones, Photos.alice],
        title: 'Post your first brief',
        sub: 'Creators apply once it is live. You choose who to hire.',
        action: 'Post a campaign',
        onAction: () => startCampaign(context),
      ),
    ],
  );
}
