import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_admin_numbers.dart';
import '../../../../domain/models/admin_numbers.dart';
import '../../../../domain/models/models.dart';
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
    'Link visits, last 30 days',
    'Joined, last 30 days',
    'Verified, last 30 days',
    'Verified badge, last 30 days',
  ];

  @override
  Widget build(BuildContext context) => LoadPage<ReferralNumbers>(
    quick: true,
    load: context.read<AdminRepository>().referralNumbers,
    placeholder: SampleNumbers.referrals,
    builder: (context, n, loader) {
      final k = context.k;
      final bars = n.trends[_trend];
      final what = const ['visits', 'joined', 'verified'][_place];
      final sum = [n.visits, n.joined, n.verified][_place];
      final counts = [
        for (final p in n.places) [p.visits, p.joined, p.verified][_place],
      ];
      final all = counts.fold(0, (a, b) => a + b);
      final used = part(n.earned, n.budget);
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
            Align(
              alignment: Alignment.centerLeft,
              child: MoneyText(n.earned, size: 40),
            ),
            Row(
              spacing: 8,
              children: [
                for (final (v, l) in [
                  (groupDigits(n.visits), 'Clicks'),
                  (groupDigits(n.joined), 'Joined'),
                  (groupDigits(n.verified), 'Verified'),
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
                KText(
                  '${tsh((n.budget - n.earned).clamp(0, n.budget))} left',
                  m(14),
                ),
              ],
            ),
            Track((used / 100).clamp(0, 1), height: 10),
            KText('$used% of ${tsh(n.budget)} used', r(13), color: k.muted),
          ]),
          BarsCard(
            _trends[_trend],
            KText(
              groupDigits([n.visits, n.joined, n.verified, n.badges][_trend]),
              h(32),
              color: Colors.black,
            ),
            barHeights(bars),
            groupDigits(bars.lastOrNull?.$2 ?? 0),
            bars.firstOrNull?.$1 ?? '',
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
            TrackRow('Link visits', groupDigits(n.visits), 1, color: k.inkFill),
            TrackRow(
              'Joined',
              groupDigits(n.joined),
              part(n.joined, n.visits) / 100,
              sub: '${part(n.joined, n.visits)}% of visits',
              color: dark ? const Color(0xFF689854) : Brand.leaf,
            ),
            TrackRow(
              'Verified',
              groupDigits(n.verified),
              part(n.verified, n.visits) / 100,
              sub: '${part(n.verified, n.joined)}% of people who joined',
            ),
            TrackRow(
              'Verified badge',
              groupDigits(n.badges),
              part(n.badges, n.visits) / 100,
              sub: '${part(n.badges, n.verified)}% of verified people',
              color: dark ? k.tintText : k.tintStrong,
            ),
          ]),
          if (n.places.isNotEmpty)
            KCard(title: 'Which places work best', radius: 28, gap: 18, [
              Pills(
                const ['Visits', 'Joined', 'Verified'],
                _place,
                (i) => setState(() => _place = i),
              ),
              Center(
                child: Donut(
                  [
                    for (final (i, x) in counts.indexed)
                      (
                        all == 0 ? 1.0 : x.toDouble(),
                        colors[i % colors.length],
                      ),
                  ],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      KText(groupDigits(sum), h(32)),
                      KText(what, r(13), color: k.muted),
                    ],
                  ),
                ),
              ),
              for (final (i, (name, icon, sub)) in [
                for (final p in n.places)
                  (
                    p.name,
                    _icon(p.name),
                    '${p.joined} joined · ${p.verified} verified',
                  ),
              ].indexed)
                Row(
                  spacing: 12,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors[i % colors.length],
                      ),
                    ),
                    RowIcon(icon, height: 36),
                    Expanded(child: TitleSub(name, sub, subSize: 13)),
                    KText('${part(counts[i], all)}%', b(16)),
                  ],
                ),
            ]),
          if (n.top.isNotEmpty)
            KCard(title: 'Top inviters this month', [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 10,
                children: [
                  for (final (i, (id, name, photo, value))
                      in n.top.take(2).indexed)
                    Expanded(
                      child: Tap(
                        label: name,
                        onTap: () => context.push('/a/users/$id'),
                        child: Column(
                          spacing: 8,
                          children: [
                            Photo.round(photo, 64),
                            KText(name, b(14)),
                            Container(
                              height: i == 0 ? 110 : 88,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Skeleton.of(context)
                                    ? k.quiet
                                    : i == 0
                                    ? Brand.green
                                    : k.inkFill,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  KText(
                                    groupDigits(value),
                                    b(16),
                                    color: i == 0 ? Colors.black : k.onInk,
                                  ),
                                  if (isSample(context))
                                    KText(
                                      i == 0 ? '14 joined' : '11 joined',
                                      r(12),
                                      color: i == 0 ? Colors.black : k.onInk,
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
          for (final reward in n.held)
            KCard(onTap: () => _decide(context, reward), [
              Row(
                spacing: 14,
                children: [
                  const IconDot(KIcons.check, iconSize: 22),
                  Expanded(
                    child: TitleSub(
                      '1 reward held for review',
                      '${tsh(reward.amount)} for ${reward.inviter}. Tap to decide.',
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

  void _decide(BuildContext context, HeldReward x) {
    var reason = '';
    showSheet(
      context,
      '${tsh(x.amount)} for ${x.inviter}',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) {
          Btn end(String label, bool approve, BtnKind kind) => Btn(
            label,
            () async {
              Navigator.pop(sheet);
              final done = await worked(
                context.read<AdminRepository>().decideReward(
                  x,
                  approve: approve,
                  reason: reason.trim(),
                ),
              );
              if (done && context.mounted) {
                toast(context, 'Reward ${approve ? 'approved' : 'rejected'}');
              }
            },
            kind: kind,
            enabled: reason.trim().length > 2,
          );
          return VStack(18, [
            KText('Held: ${x.why}', r(14), color: sheet.k.muted),
            RowsCard([
              LinkRow('Invited', sub: x.invited, icon: KIcons.userAdd),
              LinkRow('Reached', sub: x.reached, icon: KIcons.verified),
            ]),
            Field(
              'Reason',
              lines: 3,
              hint: 'Checked both accounts. They are different people.',
              onChanged: (v) => set(() => reason = v),
            ),
            Row(
              spacing: 10,
              children: [
                Expanded(child: end('Reject', false, BtnKind.danger)),
                Expanded(child: end('Approve', true, BtnKind.primary)),
              ],
            ),
          ]);
        },
      ),
    );
  }
}

/// The icon of an app or website people came from.
KIcons _icon(String place) {
  final p = place.toLowerCase();
  for (final (name, icon) in const [
    ('instagram', KIcons.instagram),
    ('whatsapp', KIcons.whatsapp),
    ('tiktok', KIcons.tiktok),
    ('youtube', KIcons.youtube),
    ('invit', KIcons.userAdd),
    ('social', KIcons.heart),
    ('search', KIcons.search),
    ('direct', KIcons.link),
    ('phone', KIcons.mobile),
    ('computer', KIcons.mobile),
  ]) {
    if (p.contains(name)) return icon;
  }
  return KIcons.globe;
}

class SourcesView extends StatefulWidget {
  const SourcesView({super.key});

  @override
  State<SourcesView> createState() => _SourcesViewState();
}

class _SourcesViewState extends State<SourcesView> {
  int _i = 1;

  static const _days = [7, 30, 90];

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
    final days = _days[_i];
    return LoadPage<SourceNumbers>(
      quick: true,
      key: ValueKey(days),
      load: () => context.read<AdminRepository>().sources(days),
      placeholder: SampleNumbers.sources(days),
      builder: (context, n, loader) {
        final total = n.accounts.fold(0, (a, b) => a + b.$2);
        String of(int x, List<(String, int)> all) =>
            '${part(x, all.fold(0, (a, b) => a + b.$2))}% of new accounts';
        return KPage(
          title: 'Where people come from',
          onBack: () => goBack(context, '/a/referrals'),
          onRefresh: loader.load,
          children: [
            Pills(
              const ['7 days', '30 days', '90 days'],
              _i,
              (i) => setState(() => _i = i),
              offBg: context.k.card,
            ),
            BarsCard(
              'New accounts, last $days days',
              KText(
                isSample(context)
                    ? const ['132', '540', '1,406'][_i]
                    : groupDigits(total),
                h(32),
                color: Colors.black,
              ),
              barHeights(n.accounts),
              groupDigits(n.accounts.lastOrNull?.$2 ?? 0),
              isSample(context)
                  ? const ['21 Dec', '28 Nov', '28 Sep'][_i]
                  : n.accounts.firstOrNull?.$1 ?? '',
            ),
            if (n.channels.isNotEmpty)
              _group(context, 'How they found Krietas', month: false, [
                for (final (name, x) in n.channels)
                  (_icon(name), name, of(x, n.channels), groupDigits(x)),
              ]),
            _group(context, 'Invitation links', [
              (
                KIcons.link,
                'Clicks',
                '${groupDigits(n.visitors)} different people',
                groupDigits(n.clicks),
              ),
              (
                KIcons.refresh,
                'Repeat clicks',
                'Same person, same link, same day',
                groupDigits(n.repeats),
              ),
              (
                KIcons.globe,
                'Link previews left out',
                'WhatsApp, Facebook and other bots',
                groupDigits(n.bots),
              ),
            ]),
            if (n.links.isNotEmpty)
              _group(context, 'Best invitation links', [
                for (final (who, place, clicks, joined) in n.links)
                  (
                    _icon(place),
                    who,
                    '$place · $joined joined',
                    groupDigits(clicks),
                  ),
              ]),
            if (n.sites.isNotEmpty)
              _group(context, 'Sites people clicked from', [
                for (final (site, clicks, joined) in n.sites)
                  (_icon(site), site, '$joined joined', groupDigits(clicks)),
              ]),
            if (n.countries.isNotEmpty || n.devices.isNotEmpty)
              _group(context, 'Country and device', [
                for (final (name, x) in n.countries)
                  (KIcons.location, name, of(x, n.countries), groupDigits(x)),
                for (final (name, x) in n.devices)
                  (KIcons.mobile, name, of(x, n.devices), groupDigits(x)),
              ]),
          ],
        );
      },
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

  String? _bucket;

  Widget _top(String title, List<(String, double)> rows) =>
      KCard(title: title, gap: 18, [
        for (final (name, v) in rows)
          TrackRow(
            name,
            '${(v * 100).round()}%',
            rows.first.$2 == 0 ? 0 : v / rows.first.$2,
          ),
      ]);

  @override
  Widget build(BuildContext context) => LoadPage<PlatformNumbers>(
    quick: true,
    load: context.read<AdminRepository>().numbers,
    placeholder: SampleNumbers.platform,
    builder: _page,
  );

  Widget _page(
    BuildContext context,
    PlatformNumbers n,
    Loader<PlatformNumbers> loader,
  ) {
    final bars = n.funded[_period] ?? const <Bar>[];
    final total = bars.fold(0, (a, b) => a + b.$2);
    final heights = barHeights(bars);
    final at = bars.indexWhere((bar) => bar.$1 == _bucket);
    final selected = at < 0 ? bars.length - 1 : at;
    return KPage(
      title: 'Analytics',
      onBack: () => goBack(context, '/a'),
      onRefresh: loader.load,
      children: [
        ChipRow(
          items: const ['Platform', 'Creators', 'Brands'],
          value: _show,
          label: (s) => s,
          onChanged: (s) => setState(() => _show = s),
        ),
        ...switch (_show) {
          'Creators' => [
            StatRow([
              (groupDigits(n.creators), 'Creators'),
              (groupDigits(n.verifiedCreators), 'Verified'),
            ]),
            if (n.categories.isNotEmpty) _top('Top categories', n.categories),
          ],
          'Brands' => [
            StatRow([
              (groupDigits(n.brands), 'Brands'),
              (groupDigits(n.payingBrands), 'Paying brands'),
            ]),
            if (n.industries.isNotEmpty) _top('Top industries', n.industries),
          ],
          _ => [
            StatRow([
              ('TZS ${short(n.held + n.heldEarn)}', 'Funds held'),
              ('TZS ${short(n.spent)}', 'Brand spending'),
            ]),
            KCard(color: Brand.green, [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: VStack(2, align: CrossAxisAlignment.start, [
                      KText('Project funds', b(14), color: Colors.black),
                      KText('TZS ${short(total)}', h(32), color: Colors.black),
                      KText('Funded by brands', r(12), color: Brand.forest),
                    ]),
                  ),
                  PeriodPill(_period, () async {
                    final p = await pickOne(
                      context,
                      'Period',
                      n.funded.keys.toList(),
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
                    });
                  }),
                ],
              ),
              if (bars.isNotEmpty)
                BarsChart(
                  [for (final (i, bar) in bars.indexed) (bar.$1, heights[i])],
                  short(bars[selected].$2),
                  selectedIndex: selected,
                  valueLabels: [for (final bar in bars) tsh(bar.$2)],
                  onSelected: (i) => setState(() => _bucket = bars[i].$1),
                ),
            ]),
            KCard(title: 'Fees', onTap: () => context.push('/a/earnings'), [
              Fact('Project funding fees', 'TZS ${short(n.fundingFees)}'),
              Fact('Platform fees collected', 'TZS ${short(n.platformFees)}'),
              Fact('Platform fees pending', tsh(n.pendingFees)),
            ]),
          ],
        },
      ],
    );
  }
}

class SocialNumbersView extends StatelessWidget {
  const SocialNumbersView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<SocialNumbers>(
    quick: true,
    load: context.read<AdminRepository>().socialNumbers,
    placeholder: SampleNumbers.social,
    builder: _page,
  );

  Widget _page(
    BuildContext context,
    SocialNumbers n,
    Loader<SocialNumbers> loader,
  ) {
    final k = context.k;
    final counts = n.platforms.entries.toList()
      ..sort((a, z) => z.value.compareTo(a.value));
    final all = counts.fold(0, (a, x) => a + x.value);
    return KPage(
      onRefresh: loader.load,
      title: 'Insights',
      onBack: () => goBack(context, '/a'),
      children: [
        KCard(gradient: Brand.money, [
          KText('Verified followers', r(14), color: const Color(0xB3FFFFFF)),
          KText(short(n.followers), h(46), color: Colors.white),
          Row(
            spacing: 8,
            children: [
              WalletTile(KIcons.link, groupDigits(n.accounts), 'Accounts'),
              if (n.er case final er?)
                WalletTile(KIcons.chartBar, plainPercent(er), 'ER'),
            ],
          ),
        ]),
        KCard([
          Row(
            children: [
              Expanded(child: KText('By platform', b(18))),
              KText(
                '${groupDigits(n.verified)} verified creators',
                r(13),
                color: k.muted,
              ),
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
                    for (final (i, (x, y, d, bg, fg)) in [
                      (0.0, 0.0, 196.0, Brand.green, Colors.black),
                      (172.0, 112.0, 146.0, k.inkFill, k.onInk),
                      (96.0, 200.0, 84.0, k.quiet, k.ink),
                    ].indexed)
                      if (i < counts.length && counts[i].value > 0)
                        bubble(
                          x,
                          y,
                          d,
                          bg,
                          fg,
                          '${part(counts[i].value, all)}%',
                          counts[i].key.label,
                          i < 2 ? groupDigits(counts[i].value) : '',
                        ),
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

class ActivityLogView extends StatelessWidget {
  const ActivityLogView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<LogEntry>(
    title: 'Activity log',
    what: 'Activity',
    load: (_) => context.read<AdminRepository>().activityLog(),
    placeholder: SampleNumbers.log,
    chips: {
      'All': (_) => true,
      'Security': (e) => e.kind == LogKind.security,
      'Financial': (e) => e.kind == LogKind.money,
      'Campaigns': (e) => e.kind == LogKind.campaigns,
    },
    row: logRow,
  );
}

LinkRow logRow(BuildContext context, LogEntry e) => LinkRow(
  e.title,
  sub: e.sub,
  icon: switch (e.kind) {
    LogKind.money when e.title.startsWith('Withdraw') => KIcons.moneySend,
    LogKind.money => KIcons.wallet,
    LogKind.security when e.title.toLowerCase().contains('sign') => KIcons.lock,
    LogKind.security => KIcons.shieldTick,
    LogKind.campaigns => KIcons.briefcase,
    LogKind.other => KIcons.documentText,
  },
  trailing: e.amount == 0 ? null : KText(groupDigits(e.amount), b(14)),
  onTap: e.route == null ? null : () => context.push(e.route!),
);

class BudgetsView extends StatelessWidget {
  const BudgetsView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<List<ServiceUse>>(
    quick: true,
    load: context.read<AdminRepository>().budgets,
    placeholder: SampleNumbers.budgets,
    builder: (context, all, loader) => KPage(
      title: 'Service budgets',
      onBack: () => goBack(context, '/a/platform'),
      onRefresh: loader.load,
      children: [
        KText(
          'What each service has used so far.',
          r(14),
          color: context.k.muted,
        ),
        TileRow(columns: 2, [
          for (final x in all)
            KCard(radius: 30, gap: 12, [
              Center(child: _ring(context, x)),
              Column(
                spacing: 2,
                children: [
                  KText(x.name, b(16)),
                  if (x.part != null) KText(x.used, m(13)),
                  KText(x.span, r(12), color: context.k.muted),
                ],
              ),
            ]),
        ]),
      ],
    ),
  );

  /// Without a limit there is only the amount to show.
  Widget _ring(BuildContext context, ServiceUse x) {
    final part = (x.part ?? 0).clamp(0.0, 1.0);
    return Donut(
      [
        if (part > 0) (part, part > .6 ? context.k.inkFill : Brand.green),
        if (part < 1) (1 - part, context.darkTrack ?? context.k.quiet),
      ],
      size: 108,
      stroke: 12,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: KText(
          x.part == null ? x.used : '${(part * 100).round()}%',
          b(x.part == null ? 15 : 20),
        ),
      ),
    );
  }
}
