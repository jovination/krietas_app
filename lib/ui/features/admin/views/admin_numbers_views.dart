import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_admin.dart';
import '../../../../domain/repositories/admin_repository.dart';
import '../../../core/kit.dart';
import 'admin_kit.dart';
import 'admin_money_views.dart';

class ReferralsView extends StatefulWidget {
  const ReferralsView({super.key});

  @override
  State<ReferralsView> createState() => _ReferralsViewState();
}

class _ReferralsViewState extends State<ReferralsView> {
  int _trend = 0, _place = 0;

  static const _trends = [
    ('Link visits, last 30 days', '2,940', '400', .55),
    ('Joined, last 30 days', '318', '44', .45),
    ('Verified, last 30 days', '141', '21', .4),
    ('Verified badge, last 30 days', '75', '12', .3),
  ];
  static const _places = [
    ('2,940', 'visits', [42, 33, 16, 9]),
    ('318', 'joined', [43, 35, 15, 7]),
    ('141', 'verified', [43, 38, 13, 6]),
  ];

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<AdminRepository>().platform,
    placeholder: SampleAdmin.platform,
    builder: (context, p, loader) {
      final k = context.k;
      final (name, total, tip, start) = _trends[_trend];
      final (sum, what, parts) = _places[_place];
      final dark = Theme.brightnessOf(context) == Brightness.dark;
      final colors = [
        k.inkFill,
        Brand.green,
        Brand.leaf,
        dark ? k.muted : k.quietStrong,
      ];
      return KPage(
        title: 'Referrals',
        onBack: () => goBack(context, '/a'),
        onRefresh: loader.load,
        children: [
          KCard(gradient: Brand.money, [
            KText(
              'Rewards earned this month',
              r(14),
              color: const Color(0xB3FFFFFF),
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: MoneyText(410250, size: 40),
            ),
            Row(
              spacing: 8,
              children: [
                for (final (v, l) in const [
                  ('2,940', 'Clicks'),
                  ('318', 'Joined'),
                  ('141', 'Verified'),
                ])
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0x1AFFFFFF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: TitleSub(
                        v,
                        l,
                        subSize: 12,
                        color: Colors.white,
                        subColor: const Color(0x99FFFFFF),
                      ),
                    ),
                  ),
              ],
            ),
          ]),
          KCard(radius: 28, [
            Row(
              children: [
                Expanded(child: KText('Monthly budget', b(16))),
                KText('TSH 589,750 left', m(14)),
              ],
            ),
            const Track(.41, height: 10),
            KText('41% of TSH 1,000,000 used', r(13), color: k.muted),
          ]),
          BarsCard(
            name,
            KText(total, h(32), color: Colors.black),
            [
              for (var i = 0; i < 10; i++)
                start + (1 - start) * (i / 9) * (i.isOdd ? 1 : .94),
            ],
            tip,
            '28 Nov',
            below: Pills(
              const ['Visits', 'Joined', 'Verified', 'Badge'],
              _trend,
              (i) => setState(() => _trend = i),
              onBg: Colors.black,
              onFg: Colors.white,
              offBg: Brand.lightBar,
              offFg: Colors.black,
            ),
          ),
          KCard(title: 'Conversion this month', radius: 28, gap: 18, [
            TrackRow('Link visits', '2,940', 1, color: k.inkFill),
            TrackRow(
              'Joined',
              '318',
              .11,
              sub: '11% of visits',
              color: dark ? const Color(0xFF689854) : Brand.leaf,
            ),
            const TrackRow(
              'Verified',
              '141',
              .05,
              sub: '44% of people who joined',
            ),
            TrackRow(
              'Verified badge',
              '75',
              .04,
              sub: '53% of verified people',
              color: dark ? k.tintText : k.tintStrong,
            ),
          ]),
          KCard(title: 'Which places work best', radius: 28, gap: 18, [
            Pills(
              const ['Visits', 'Joined', 'Verified'],
              _place,
              (i) => setState(() => _place = i),
            ),
            Center(
              child: Donut(
                [for (final (i, x) in parts.indexed) (x.toDouble(), colors[i])],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KText(sum, h(32)),
                    KText(what, r(13), color: k.muted),
                  ],
                ),
              ),
            ),
            for (final (i, (name, icon, sub)) in const [
              ('Instagram', KIcons.instagram, '138 joined · 61 verified'),
              ('WhatsApp', KIcons.whatsapp, '112 joined · 54 verified'),
              ('TikTok', KIcons.tiktok, '46 joined · 18 verified'),
              ('Direct', KIcons.link, '22 joined · 8 verified'),
            ].indexed)
              Row(
                spacing: 12,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors[i],
                    ),
                  ),
                  RowIcon(icon, height: 36),
                  Expanded(child: TitleSub(name, sub, subSize: 13)),
                  KText('${parts[i]}%', b(16)),
                ],
              ),
          ]),
          KCard(title: 'Top inviters this month', [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 10,
              children: [
                for (final (photo, name, value, joined, height, first)
                    in const [
                      (
                        Photos.jovination,
                        'Jovination',
                        '11,500',
                        '14 joined',
                        110.0,
                        true,
                      ),
                      (
                        Photos.alice,
                        'Alice',
                        '10,750',
                        '11 joined',
                        88.0,
                        false,
                      ),
                    ])
                  Expanded(
                    child: Tap(
                      label: name,
                      onTap: () =>
                          context.push('/a/users/${name.toLowerCase()}'),
                      child: Column(
                        spacing: 8,
                        children: [
                          Photo.round(photo, 64),
                          KText(name, b(14)),
                          Container(
                            height: height,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Skeleton.of(context)
                                  ? k.quiet
                                  : first
                                  ? Brand.green
                                  : k.inkFill,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                KText(
                                  value,
                                  b(16),
                                  color: first ? Colors.black : k.onInk,
                                ),
                                KText(
                                  joined,
                                  r(12),
                                  color: first ? Colors.black : k.onInk,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ]),
          if (p['reward'] == 'held')
            KCard(onTap: () => _decide(context), [
              const Row(
                spacing: 14,
                children: [
                  IconDot(KIcons.check, iconSize: 22),
                  Expanded(
                    child: TitleSub(
                      '1 reward held for review',
                      'TSH 5,000 for Jovination. Tap to decide.',
                      subSize: 13,
                    ),
                  ),
                ],
              ),
            ]),
          RowsCard([
            LinkRow(
              'Where people come from',
              icon: KIcons.globe,
              onTap: () => context.push('/a/sources'),
            ),
            LinkRow(
              'Invite rewards',
              icon: KIcons.gear,
              onTap: () => context.push('/a/platform/rewards'),
            ),
          ]),
        ],
      );
    },
  );

  void _decide(
    BuildContext context,
  ) => showSheet(context, 'TSH 5,000 for Jovination', (sheet) {
    Btn end(String label, String done, BtnKind kind) => Btn(label, () async {
      Navigator.pop(sheet);
      await context.read<AdminRepository>().savePlatform({'reward': done});
      if (context.mounted) toast(context, 'Reward $done');
    }, kind: kind);
    return VStack(18, [
      KText(
        'Held: two accounts were made on the same phone.',
        r(14),
        color: sheet.k.muted,
      ),
      const RowsCard([
        LinkRow('Invited', sub: 'Zuhura · joined 24 Dec', icon: KIcons.userAdd),
        LinkRow(
          'Reached',
          sub: 'Got the verified badge',
          icon: KIcons.verified,
        ),
      ]),
      const Field(
        'Reason',
        lines: 3,
        hint: 'Checked both accounts. They are different people.',
      ),
      Row(
        spacing: 10,
        children: [
          Expanded(child: end('Reject', 'rejected', BtnKind.danger)),
          Expanded(child: end('Approve', 'approved', BtnKind.primary)),
        ],
      ),
    ]);
  });
}

class SourcesView extends StatefulWidget {
  const SourcesView({super.key});

  @override
  State<SourcesView> createState() => _SourcesViewState();
}

class _SourcesViewState extends State<SourcesView> {
  int _i = 1;

  static const _periods = [
    ('New accounts, last 7 days', '132', '24', '21 Dec', .6),
    ('New accounts, last 30 days', '540', '74', '28 Nov', .5),
    ('New accounts, last 90 days', '1,406', '182', '28 Sep', .3),
  ];

  Widget _group(
    BuildContext context,
    String title,
    List<(KIcons, String, String, String)> rows, {
    bool month = true,
  }) => KCard(radius: 28, gap: 16, [
    VStack(2, [
      KText(title, b(18)),
      if (month) KText('Last 30 days', r(13), color: context.k.muted),
    ]),
    for (final (icon, name, sub, v) in rows) ValueRow(icon, name, sub, v),
  ]);

  @override
  Widget build(BuildContext context) {
    final (name, total, tip, from, start) = _periods[_i];
    return KPage(
      title: 'Where people come from',
      onBack: () => goBack(context, '/a/referrals'),
      children: [
        Pills(
          const ['7 days', '30 days', '90 days'],
          _i,
          (i) => setState(() => _i = i),
          offBg: context.k.card,
        ),
        BarsCard(
          name,
          KText(total, h(32), color: Colors.black),
          [for (var i = 0; i < 10; i++) start + (1 - start) * i / 9],
          tip,
          from,
        ),
        _group(context, 'How they found Krietas', month: false, const [
          (KIcons.userAdd, 'Invitations', '59% of new accounts', '318'),
          (KIcons.heart, 'Social media', '18% of new accounts', '96'),
          (KIcons.search, 'Search', '11% of new accounts', '62'),
          (KIcons.link, 'Direct', '9% of new accounts', '48'),
          (KIcons.globe, 'Other websites', '3% of new accounts', '16'),
        ]),
        _group(context, 'Invitation links', const [
          (KIcons.link, 'Clicks', '2,310 different people', '2,940'),
          (
            KIcons.refresh,
            'Repeat clicks',
            'Same person, same link, same day',
            '410',
          ),
          (
            KIcons.globe,
            'Link previews left out',
            'WhatsApp, Facebook and other bots',
            '186',
          ),
        ]),
        _group(context, 'Best invitation links', const [
          (KIcons.instagram, 'Jovination', 'Instagram bio · 8 joined', '64'),
          (KIcons.whatsapp, 'Alice', 'WhatsApp group · 7 joined', '58'),
          (KIcons.instagram, 'Azania Foods', 'Instagram bio · 4 joined', '26'),
        ]),
        _group(context, 'Sites people clicked from', const [
          (KIcons.instagram, 'instagram.com', '138 joined', '1,180'),
          (KIcons.whatsapp, 'whatsapp.com', '112 joined', '940'),
          (KIcons.tiktok, 'tiktok.com', '46 joined', '452'),
        ]),
        _group(context, 'Country and device', const [
          (KIcons.location, 'Tanzania', '86% of new accounts', '462'),
          (KIcons.location, 'Kenya', '10% of new accounts', '54'),
          (KIcons.location, 'Uganda', '4% of new accounts', '24'),
          (KIcons.mobile, 'Phone', '92% of new accounts', '498'),
          (KIcons.mobile, 'Computer', '8% of new accounts', '42'),
        ]),
      ],
    );
  }
}

class PlatformNumbersView extends StatefulWidget {
  const PlatformNumbersView({super.key});

  @override
  State<PlatformNumbersView> createState() => _PlatformNumbersViewState();
}

class _PlatformNumbersViewState extends State<PlatformNumbersView> {
  String _show = 'Platform', _period = '6 months';

  String _bucket = 'Dec';

  // The sample provides display heights for every bucket, but exact amounts
  // only for December and its final week. Heights are never money amounts.
  static const _amounts = {'Dec': 8400000, 'Wk 4': 2600000};
  static const _periods = {
    '6 months': (
      31000000,
      [
        ('Jul', .3),
        ('Aug', .42),
        ('Sep', .38),
        ('Oct', .6),
        ('Nov', .74),
        ('Dec', 1.0),
      ],
    ),
    '3 months': (19700000, [('Oct', .6), ('Nov', .74), ('Dec', 1.0)]),
    'This month': (
      8400000,
      [('Wk 1', .5), ('Wk 2', .7), ('Wk 3', .8), ('Wk 4', 1.0)],
    ),
  };

  Widget _top(String title, List<(String, double)> rows) =>
      KCard(title: title, gap: 18, [
        for (final (name, v) in rows)
          TrackRow(name, '${(v * 100).round()}%', v / rows.first.$2),
      ]);

  @override
  Widget build(BuildContext context) {
    final (total, bars) = _periods[_period]!;
    final selected = bars.indexWhere((bar) => bar.$1 == _bucket);
    final amount = _amounts[_bucket];
    return KPage(
      title: 'Analytics',
      onBack: () => goBack(context, '/a'),
      children: [
        ChipRow(
          items: const ['Platform', 'Creators', 'Brands'],
          value: _show,
          label: (s) => s,
          onChanged: (s) => setState(() => _show = s),
        ),
        ...switch (_show) {
          'Creators' => [
            const StatRow([('2,106', 'Creators'), ('312', 'Verified')]),
            _top('Top categories', const [
              ('Food', .28),
              ('Beauty', .23),
              ('Tech', .17),
            ]),
          ],
          'Brands' => [
            const StatRow([('312', 'Brands'), ('148', 'Paying brands')]),
            _top('Top industries', const [
              ('Food & Beverage', .31),
              ('Travel', .19),
              ('Electronics', .14),
            ]),
          ],
          _ => [
            const StatRow([
              ('TSH 8.4M', 'Funds held'),
              ('TSH 31M', 'Brand spending'),
            ]),
            KCard(color: Brand.green, [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: VStack(2, align: CrossAxisAlignment.start, [
                      KText('Project funds', b(14), color: Colors.black),
                      KText('TSH ${short(total)}', h(32), color: Colors.black),
                      KText('Funded by brands', r(12), color: Brand.forest),
                    ]),
                  ),
                  PeriodPill(_period, () async {
                    final p = await pickOne(
                      context,
                      'Period',
                      _periods.keys.toList(),
                      (s) => s,
                      _period,
                      unselectedRadioBorder:
                          Theme.brightnessOf(context) == Brightness.dark
                          ? context.k.muted
                          : null,
                    );
                    if (p == null || !mounted) return;
                    setState(() {
                      _period = p;
                      final buckets = _periods[p]!.$2;
                      if (!buckets.any((b) => b.$1 == _bucket)) {
                        _bucket = buckets.last.$1;
                      }
                    });
                  }),
                ],
              ),
              BarsChart(
                bars,
                amount == null ? 'No data' : short(amount),
                selectedIndex: selected,
                valueLabels: [
                  for (final bar in bars)
                    if (_amounts[bar.$1] case final value?)
                      tsh(value)
                    else
                      'No amount available',
                ],
                onSelected: (i) => setState(() => _bucket = bars[i].$1),
              ),
            ]),
            KCard(
              title: 'Fees',
              onTap: () => context.push('/a/earnings'),
              const [
                Fact('Project funding fees', 'TSH 3.1M'),
                Fact('Platform fees collected', 'TSH 1.05M'),
                Fact('Platform fees pending', 'TSH 420,000'),
              ],
            ),
          ],
        },
      ],
    );
  }
}

class SocialNumbersView extends StatelessWidget {
  const SocialNumbersView({super.key});

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KPage(
      title: 'Insights',
      onBack: () => goBack(context, '/a'),
      children: [
        KCard(gradient: Brand.money, [
          KText('Verified followers', r(14), color: const Color(0xB3FFFFFF)),
          KText('18.6M', h(46), color: Colors.white),
          const Row(
            spacing: 8,
            children: [
              WalletTile(KIcons.link, '1,204', 'Accounts'),
              WalletTile(KIcons.chartBar, '5.9%', 'ER'),
            ],
          ),
        ]),
        KCard([
          Row(
            children: [
              Expanded(child: KText('By platform', b(18))),
              KText('312 verified creators', r(13), color: k.muted),
            ],
          ),
          AspectRatio(
            aspectRatio: 322 / 290,
            child: LayoutBuilder(
              builder: (context, box) {
                final s = box.maxWidth / 322;
                Widget bubble(
                  double x,
                  double y,
                  double d,
                  Color bg,
                  Color fg,
                  String percent,
                  String name,
                  String count,
                ) => Positioned(
                  left: x * s,
                  top: y * s,
                  child: Container(
                    width: d * s,
                    height: d * s,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: bg,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        KText(percent, h(d * .165), color: fg),
                        KText(name, m(d > 100 ? 14 : 11), color: fg),
                        if (count.isNotEmpty) KText(count, r(12), color: fg),
                      ],
                    ),
                  ),
                );
                return Stack(
                  children: [
                    bubble(
                      0,
                      0,
                      196,
                      Brand.green,
                      Colors.black,
                      '59%',
                      'Instagram',
                      '712',
                    ),
                    bubble(
                      172,
                      112,
                      146,
                      k.inkFill,
                      k.onInk,
                      '32%',
                      'TikTok',
                      '388',
                    ),
                    bubble(96, 200, 84, k.quiet, k.ink, '9%', 'YouTube', ''),
                  ],
                );
              },
            ),
          ),
        ]),
      ],
    );
  }
}

typedef _Event = (KIcons, String, String, String, String, String?);

class ActivityLogView extends StatelessWidget {
  const ActivityLogView({super.key});

  static const _events = <_Event>[
    (
      KIcons.wallet,
      'Project funded',
      'Azania Foods · 14:02',
      '502,425',
      'Financial',
      '/a/funds/ramadan',
    ),
    (
      KIcons.shieldTick,
      'Verification approved',
      'Jack, by Krietas team · 13:40',
      '',
      'Security',
      '/a/reviews/jack',
    ),
    (
      KIcons.lock,
      'Admin signed in',
      '2-step used · 08:51',
      '',
      'Security',
      null,
    ),
    (
      KIcons.moneySend,
      'Withdrawal requested',
      'Jovination · 09:12',
      '200,000',
      'Financial',
      '/a/withdrawals/jovination',
    ),
  ];

  @override
  Widget build(BuildContext context) => AdminList<_Event>(
    title: 'Activity log',
    what: 'Activity',
    load: () async => _events,
    placeholder: _events,
    chips: {
      'All': (_) => true,
      for (final x in const ['Security', 'Financial', 'Campaigns'])
        x: (e) => e.$5 == x,
    },
    row: (context, e) => LinkRow(
      e.$2,
      sub: e.$3,
      icon: e.$1,
      trailing: e.$4.isEmpty ? null : KText(e.$4, b(14)),
      onTap: e.$6 == null ? null : () => context.push(e.$6!),
    ),
  );
}

class BudgetsView extends StatelessWidget {
  const BudgetsView({super.key});

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Service budgets',
    onBack: () => goBack(context, '/a/platform'),
    children: [
      KText(
        'What each service has used so far.',
        r(14),
        color: context.k.muted,
      ),
      TileRow(columns: 2, [
        for (final (name, part, used, span) in const [
          ('Email', .39, '39 of 100', 'today'),
          ('Web research', .42, '210 of 500', 'this month'),
          ('AI', .21, r'$0.41 of $2.00', 'today'),
          ('Instagram data', .62, r'$3.10 of $5.00', 'this month'),
        ])
          KCard(radius: 30, gap: 12, [
            Center(
              child: Donut(
                [
                  (part, part > .6 ? context.k.inkFill : Brand.green),
                  (1 - part, context.darkTrack ?? context.k.quiet),
                ],
                size: 108,
                stroke: 12,
                child: KText('${(part * 100).round()}%', b(20)),
              ),
            ),
            Column(
              spacing: 2,
              children: [
                KText(name, b(16)),
                KText(used, m(13)),
                KText(span, r(12), color: context.k.muted),
              ],
            ),
          ]),
      ]),
    ],
  );
}
