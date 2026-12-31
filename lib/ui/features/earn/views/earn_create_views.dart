import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_brand.dart';
import '../../../../data/services/sample_earn.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/repositories/earn_repository.dart';
import '../../../../domain/repositories/mobile_money.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../../brand/views/post_views.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../money/views/pay_from.dart';
import '../../money/views/payment_wait_view.dart';
import '../widgets/earn_parts.dart';
import 'earn_review_views.dart';

/// A brand verifies its business first, as for any campaign.
Future<void> startEarn(BuildContext context) async {
  if (await readyToPost(context) && context.mounted) {
    context.push('/b/earn/new');
  }
}

/// Six steps to a new campaign. The views are paid for at the end, also by the
/// Krietas team.
class EarnCreateView extends StatelessWidget {
  const EarnCreateView(this.role, {super.key, this.from, this.again = false});

  final Role role;
  final String? from;
  final bool again;

  @override
  Widget build(BuildContext context) => from == null
      ? _EarnSteps(role)
      : WithEarn(
          from!,
          role,
          (context, c, _, _) => _EarnSteps(
            role,
            key: ValueKey(Skeleton.of(context)),
            from: c,
            again: again,
          ),
        );
}

class _EarnSteps extends StatefulWidget {
  const _EarnSteps(this.role, {super.key, this.from, this.again = false});

  final Role role;
  final EarnCampaign? from;
  final bool again;

  @override
  State<_EarnSteps> createState() => _EarnStepsState();
}

class _EarnStepsState extends State<_EarnSteps> {
  late final EarnCampaign? _from = widget.from;
  late final bool _admin = widget.role == Role.admin;

  /// The money for these views is already held, so the amount can't change.
  late final bool _paid =
      _from != null && !widget.again && _from.stage != EarnStage.draft;

  late String _id = _from == null || widget.again
      ? 'e${DateTime.now().millisecondsSinceEpoch}'
      : _from.id;
  late String _title = _from?.title ?? '';
  late String _brief = _from?.brief ?? '';
  late String _photo = _from?.photo ?? '';
  late final Set<Platform> _platforms = {
    ...?_from?.platforms,
    if (_from == null) ...[Platform.instagram, Platform.tiktok],
  };
  late EarnWho _who =
      _from?.who ?? (_admin ? EarnWho.everyone : EarnWho.verified);
  late final Set<String> _makes = {
    ...?_from?.categories,
    if (_from == null && !_admin) 'Food',
  };
  late int _followers = _from?.minFollowers ?? (_admin ? 1000 : 10000);
  late DateTime _closes = _from == null || widget.again
      ? DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 16))
      : _from.closes;
  late int _payAfter = _from?.payAfter ?? (_admin ? 7 : 14);
  late int _views = _from?.views ?? (_admin ? 1000000 : 500000);
  late int _creators = _from?.creators ?? (_admin ? 10 : 20);
  late int _step = _from?.stage == EarnStage.draft && !widget.again ? 6 : 1;
  bool _busy = false;

  /// Whether the campaigns page already holds this draft.
  late bool _saved = _from != null && !widget.again;

  late final Person _brand = _admin
      ? SampleEarn.krietas
      : context.read<ProfileRepository>().ownerProfile(Role.brand);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rules(() {});
    });
  }

  EarnCampaign _campaign(EarnStage stage) => EarnCampaign(
    id: _id,
    title: _title.trim().isEmpty ? 'New campaign' : _title.trim(),
    photo: _photo,
    brand: _brand,
    perView: Fees.now.perView,
    closes: _closes,
    brief: _brief.trim(),
    checklist: [
      'Says it is a paid video',
      'Follows your brief',
      'Tags ${_brand.handle}',
    ],
    views: _views,
    creators: _creators,
    platforms: [
      for (final p in Platform.values)
        if (_platforms.contains(p)) p,
    ],
    who: _who,
    minFollowers: _followers,
    categories: _makes.toList(),
    payAfter: _payAfter,
    stage: stage,
    joined: _paid ? _from!.joined : 0,
    counted: _paid ? _from!.counted : 0,
    note: stage == EarnStage.draft ? 'Not posted' : '',
  );

  void _to(int s) => setState(() => _step = s);
  void _flip<T>(Set<T> set, T v) =>
      _rules(() => set.contains(v) ? set.remove(v) : set.add(v));

  /// Whether it was saved. The campaign may get its id here.
  Future<bool> _save(EarnStage stage) async {
    setState(() => _busy = true);
    final done = await worked(() async {
      _id = await context.read<EarnRepository>().saveEarn(_campaign(stage));
      _saved = true;
    }());
    if (mounted) setState(() => _busy = false);
    return done && mounted;
  }

  Future<void> _draft() async {
    if (!await _save(EarnStage.draft) || !mounted) return;
    toast(context, 'Draft saved');
    context.go(_admin ? '/a/campaigns' : '/b/campaigns');
  }

  Future<void> _finish() async {
    if (_paid) {
      final again = _from!.stage == EarnStage.changes;
      if (!await _save(again ? EarnStage.review : _from.stage) || !mounted) {
        return;
      }
      toast(context, again ? 'Sent for review' : 'Changes saved');
      goBack(context, '${earnBase(widget.role)}/earn/$_id');
    } else {
      // Kept as a draft until the payment is confirmed.
      if (!await _save(EarnStage.draft) || !mounted) return;
      context.push('${earnBase(widget.role)}/earn/$_id/pay');
    }
  }

  void _leave() {
    if (_paid) return goBack(context, '${earnBase(widget.role)}/earn/$_id');
    leaveDraft(
      context,
      title: _title,
      onSave: _draft,
      delete: () async {
        if (_saved) await context.read<EarnRepository>().deleteEarn(_id);
      },
      onDeleted: () => context.go(_admin ? '/a/campaigns' : '/b/campaigns'),
    );
  }

  Widget _page(
    int n,
    String title,
    String sub,
    List<Widget> children, {
    bool ok = true,
  }) => StepPage(
    key: ValueKey(n),
    step: n,
    of: 6,
    title: title,
    sub: sub,
    enabled: ok,
    busy: _busy,
    onBack: n == 1 ? null : () => _to(n - 1),
    action: RoundBtn(KIcons.x, _leave, label: 'Leave', glass: true),
    next: n < 6
        ? 'Continue'
        : _paid
        ? _from!.stage == EarnStage.changes
              ? 'Submit for review'
              : 'Save changes'
        : 'Continue to payment',
    onNext: n < 6 ? () => _to(n + 1) : _finish,
    skip: n == 6 && !_paid ? 'Save draft' : null,
    onSkip: n == 6 && !_paid ? _draft : null,
    children: children,
  );

  @override
  Widget build(BuildContext context) => StepBack(
    step: _step,
    onStep: _to,
    child: switch (_step) {
      1 => _page(
        1,
        'What is it about?',
        'Creators post about it and earn from views.',
        ok: _title.trim().length > 2,
        [
          CoverPicker(_photo, (p) => setState(() => _photo = p)),
          Field(
            'Campaign name',
            icon: KIcons.edit2,
            value: _title,
            hint: _admin
                ? 'Show how you find work on Krietas'
                : 'Breakfast with friends',
            onChanged: (v) => setState(() => _title = v),
          ),
        ],
      ),
      2 => _page(
        2,
        'Tell creators the idea',
        'Say what the video must show.',
        ok: _brief.trim().length > 9,
        [
          Field(
            'Your brief',
            lines: 6,
            value: _brief,
            hint:
                'Say what to show, that it is a paid video, and to tag ${_brand.handle}.',
            onChanged: (v) => setState(() => _brief = v),
          ),
          const Note('Every video must say it is paid. We check this for you.'),
        ],
      ),
      3 => _page(
        3,
        'Who can join?',
        'Only creators who match can join.',
        ok: _platforms.isNotEmpty,
        [
          _group('Where they post', [
            TileRow([
              for (final p in Platform.values)
                IconTile(
                  p.icon,
                  p.label,
                  _platforms.contains(p),
                  () => _flip(_platforms, p),
                ),
            ]),
          ]),
          _group('Creators', [
            TileRow([
              for (final (icon, w) in const [
                (KIcons.users, EarnWho.everyone),
                (KIcons.shieldTick, EarnWho.verified),
                (KIcons.profile, EarnWho.notVerified),
              ])
                IconTile(
                  icon,
                  w.label,
                  _who == w,
                  () => _rules(() => _who = w),
                ),
            ]),
          ]),
          _group('What they make', [
            ChipWrap(
              const [
                'Food',
                'Lifestyle',
                'Beauty',
                'Travel',
                'Fashion',
                'Tech',
              ],
              _makes.contains,
              (x) => _flip(_makes, x),
            ),
          ]),
          KCard(padding: const EdgeInsets.all(18), [
            Row(
              children: [
                Expanded(child: KText('Followers, at least', b(16))),
                KText(groupDigits(_followers), b(18)),
              ],
            ),
            Pills(
              const ['1K', '10K', '50K', '100K'],
              _steps.indexOf(_followers),
              (i) => _rules(() => _followers = _steps[i]),
            ),
          ]),
          if (_matches case final n?)
            Note(
              '${isSample(context) ? 'About ' : ''}${groupDigits(n)} ${n == 1 ? 'creator matches' : 'creators match'}.',
              icon: KIcons.users,
            ),
        ],
      ),
      4 => _page(
        4,
        'When does it close?',
        'Creators can join and post until this day.',
        [
          Calendar(_closes, (d) => setState(() => _closes = d)),
          _group('Pay creators this long after you approve', [
            Pills(
              const ['7 days', '14 days', '30 days'],
              const [7, 14, 30].indexOf(_payAfter),
              (i) => setState(() => _payAfter = const [7, 14, 30][i]),
              offBg: context.k.card,
            ),
          ]),
          const Note(
            'Videos you approve keep earning until payday.',
            icon: KIcons.clock,
          ),
        ],
      ),
      5 => _page(
        5,
        'How many views?',
        '${_admin ? 'Krietas pays' : 'You pay'} TSH ${Fees.now.perView} for each view.',
        [
          if (_paid) const Note('These views are already paid for.'),
          IgnorePointer(
            ignoring: _paid,
            child: VStack(20, [
              KCard([
                Column(
                  spacing: 4,
                  children: [
                    KText('Views you want', m(14), color: context.k.muted),
                    FittedBox(child: KText(groupDigits(_views), h(40))),
                  ],
                ),
                Pills(
                  const ['100K', '500K', '1M', 'Other'],
                  switch (_views) {
                    100000 => 0,
                    500000 => 1,
                    1000000 => 2,
                    _ => 3,
                  },
                  (i) => i == 3
                      ? _otherViews()
                      : _setViews(const [100000, 500000, 1000000][i]),
                ),
              ]),
              KCard(padding: const EdgeInsets.all(18), [
                Row(
                  spacing: 12,
                  children: [
                    const Expanded(
                      child: TitleSub(
                        'Creators who can join',
                        'Views are shared equally',
                      ),
                    ),
                    RoundBtn(
                      KIcons.minus,
                      _creators == 1
                          ? null
                          : () => setState(
                              () => _creators -= _creators > 10 ? 5 : 1,
                            ),
                      label: 'Fewer creators',
                      bg: context.k.quiet,
                      size: 44,
                      iconSize: 22,
                    ),
                    SizedBox(
                      width: 40,
                      child: KText(
                        '$_creators',
                        b(20),
                        align: TextAlign.center,
                      ),
                    ),
                    RoundBtn(
                      KIcons.plus,
                      _creators >= _most
                          ? null
                          : () => setState(
                              () => _creators =
                                  (_creators + (_creators >= 10 ? 5 : 1)).clamp(
                                    1,
                                    _most,
                                  ),
                            ),
                      label: 'More creators',
                      bg: Brand.green,
                      fg: Colors.black,
                      size: 44,
                      iconSize: 22,
                    ),
                  ],
                ),
              ]),
            ]),
          ),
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
                      'For creators',
                      r(15),
                      color: context.k.tintText,
                    ),
                  ),
                  KText(tsh(_views), b(18), color: context.k.tintText),
                ],
              ),
              KText(
                '${groupDigits(_views ~/ _creators)} views each, up to ${tsh(_views ~/ _creators * Fees.now.perView)} per creator.',
                r(14),
                color: context.k.tintText,
              ),
            ],
          ),
        ],
      ),
      _ => _page(
        6,
        _paid ? 'Check your changes' : 'Check and pay',
        !_admin
            ? 'We review it, then creators can join.'
            : _paid
            ? 'Creators see the new version right away.'
            : 'Creators see it once it’s paid.',
        ok: _title.trim().isNotEmpty,
        [
          EarnCover(
            photo: _photo,
            title: _title,
            person: _brand,
            status: 'Preview',
            tone: Tone.quiet,
          ),
          KCard([
            ...earnFacts(_campaign(EarnStage.draft)),
            if (!_admin)
              Fact('You review', 'Within ${Fees.now.reviewDays} days'),
            Fact('Creators paid', '$_payAfter days after approval'),
          ]),
          KCard([KText('The brief', b(16)), KText(_brief, r(14))]),
        ],
      ),
    },
  );

  static const _steps = [1000, 10000, 50000, 100000];

  /// Everyone gets at least 1,000 views.
  int get _most => (_views ~/ 1000).clamp(1, 500);

  /// How many creators can join with the rules on the third step.
  int? _matches;
  int _count = 0;

  Future<void> _rules(VoidCallback change) async {
    setState(change);
    final ask = ++_count;
    try {
      final n = await context.read<EarnRepository>().earnMatches(
        _who,
        _followers,
        _makes.toList(),
      );
      if (mounted && ask == _count) setState(() => _matches = n);
    } on Exception {
      // The step works without the number.
      if (mounted && ask == _count) setState(() => _matches = null);
    }
  }

  void _setViews(int v) => setState(() {
    _views = v;
    _creators = _creators.clamp(1, _most);
  });

  void _otherViews() {
    var typed = 0;
    showSheet(
      context,
      'How many views?',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          Field(
            'Views',
            icon: KIcons.eye,
            hint: '250000',
            keyboard: TextInputType.number,
            formatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(8),
            ],
            onChanged: (v) => set(() => typed = int.tryParse(v) ?? 0),
          ),
          KText(
            '${groupDigits(Fees.now.minViews)} views or more.',
            r(14),
            color: sheet.k.muted,
          ),
          Btn('Use this', () {
            Navigator.pop(sheet);
            _setViews(typed);
          }, enabled: typed >= Fees.now.minViews && typed <= Fees.now.maxViews),
        ]),
      ),
    );
  }

  Widget _group(String title, List<Widget> children) =>
      VStack(10, [KText(title, m(15)), ...children]);
}

/// The campaign and the number that pays. The Krietas team keeps no number, so
/// it types one each time.
typedef _Checkout = ({
  EarnCampaign? campaign,
  FundingTotal? cost,
  String network,
  String phone,
  int wallet,
});

class _WithCheckout extends StatelessWidget {
  const _WithCheckout(this.id, this.role, this.builder);

  final String id;
  final Role role;
  final Widget Function(BuildContext, _Checkout, EarnCampaign) builder;

  @override
  Widget build(BuildContext context) {
    final earn = context.read<EarnRepository>();
    final brand = context.read<BrandRepository>();
    final ours = context.read<WalletRepository>();
    return LoadPage<_Checkout>(
      load: () async {
        final campaign = await earn.earnCampaign(id);
        final cost = campaign == null ? null : await earn.earnCost(campaign);
        if (role == Role.admin) {
          return (
            campaign: campaign,
            cost: cost,
            network: 'M-Pesa',
            phone: '',
            wallet: (await ours.unusedMoney(role)).available,
          );
        }
        final w = await brand.brandWallet();
        return (
          campaign: campaign,
          cost: cost,
          network: w.network,
          phone: w.phone,
          wallet: w.unused,
        );
      },
      placeholder: (
        campaign: SampleEarn.campaigns[1],
        cost: null,
        network: SampleBrand.wallet.network,
        phone: SampleBrand.wallet.phone,
        wallet: 0,
      ),
      builder: (context, v, _) =>
          // The team pays for Krietas' own campaigns only.
          v.campaign == null || (role == Role.admin && !v.campaign!.byKrietas)
          ? NoEarn(role)
          : builder(context, v, v.campaign!),
    );
  }
}

/// What the views cost and where the money goes.
class EarnPayView extends StatefulWidget {
  const EarnPayView(this.id, this.role, {super.key});

  final String id;
  final Role role;

  @override
  State<EarnPayView> createState() => _EarnPayViewState();
}

class _EarnPayViewState extends State<EarnPayView> {
  PayFrom? _payFrom;

  @override
  Widget build(BuildContext context) => _WithCheckout(widget.id, widget.role, (
    context,
    v,
    c,
  ) {
    final t = v.cost ?? FundingTotal(c.budget);
    final from =
        _payFrom ?? PayFrom.best(v.network, v.phone, v.wallet, t.fromWallet);
    final total = from.wallet ? t.fromWallet : t.total;
    return MoneyPage(
      title: 'Pay for views',
      wallet: [
        FromTo(
          from: payParty(
            context,
            widget.role,
            from,
            available: v.wallet,
            total: t.fromWallet,
            onChange: (f) => setState(() => _payFrom = f),
          ),
          to: Party(
            KIcons.shieldTick,
            'Held by Krietas for',
            '${c.creators} ${c.creators == 1 ? 'creator' : 'creators'}',
            trailing: Photo.round(c.photo, 42),
          ),
        ),
        Column(
          spacing: 6,
          children: [
            MoneyText(total),
            KText(
              'Paid only for views on videos you approve',
              r(13),
              color: const Color(0xA6FFFFFF),
            ),
          ],
        ),
      ],
      sheet: [
        KCard([
          KText('What you pay', b(18)),
          Fact('${groupDigits(c.views)} views', tsh(c.budget)),
          Fact('Krietas fee (${plainPercent(t.rate)})', tsh(t.fundingFee)),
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
            (code) => context.read<MobileMoney>().views(
              c,
              from.network,
              from.phone,
              walletCode: code,
              cost: t,
            ),
            (id) =>
                '${earnBase(widget.role)}/earn/${c.id}/pay/confirm?attempt=$id',
          ),
          enabled:
              c.stage == EarnStage.draft &&
              (from.wallet || from.phone.isNotEmpty),
        ),
      ],
    );
  });
}

class EarnConfirmView extends StatelessWidget {
  const EarnConfirmView(this.id, this.role, this.attempt, {super.key});

  final String id;
  final Role role;
  final String? attempt;

  @override
  Widget build(BuildContext context) =>
      _WithCheckout(id, role, (context, _, c) {
        final team = role == Role.admin;
        final base = '${earnBase(role)}/earn/$id/pay';
        final payment = context.read<MobileMoney>().find(base, attempt);
        return PaymentWaitView(
          payment: payment,
          checkout: base,
          rows: [
            ('For', c.title),
            ('Views', groupDigits(c.views)),
            ('Pay with', payment?.network ?? ''),
          ],
          confirmed: (_) => MoneyResult(
            title: 'Payment received',
            sub: team
                ? 'Your campaign is live. Creators can join now.'
                : 'Krietas holds the money until you approve videos.',
            ticketLabel: 'Held safely',
            ticketTitle: tsh(c.budget),
            rows: [
              ('You paid', tsh(payment!.amount)),
              ('Paid with', payment.network),
              if (isSample(context)) ('Reference', 'KRT-000413'),
            ],
            buttons: team
                ? [
                    Btn('See campaign', () {
                      final router = GoRouter.of(context);
                      router.go('/a/earn');
                      router.push('/a/earn/$id');
                    }),
                    Btn(
                      'All campaigns',
                      () => context.go('/a/earn'),
                      kind: BtnKind.onDark,
                    ),
                  ]
                : [
                    Btn('Continue', () => context.go('/b/earn/$id/sent')),
                    Btn(
                      'See receipt',
                      () => context.push('/b/payments'),
                      kind: BtnKind.onDark,
                    ),
                  ],
          ),
        );
      });
}

class EarnSentView extends StatelessWidget {
  const EarnSentView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => _WithCheckout(
    id,
    Role.brand,
    (context, _, c) => c.stage == EarnStage.draft
        ? NotDoneYet(
            title: 'Not paid yet',
            sub: 'We review it once the views are paid.',
            action: 'Go to payment',
            route: '/b/earn/$id/pay',
          )
        : MomentPage(
            photo: c.photo,
            chipIcon: KIcons.clock,
            chipTitle: c.title,
            chipSub: 'Sent for review',
            title: 'In review',
            sub: 'We’ll tell you when it is live.',
            action: 'See my campaigns',
            onAction: () => context.go('/b/campaigns?show=earn'),
            second: 'Go to home',
            onSecond: () => context.go('/b'),
          ),
  );
}
