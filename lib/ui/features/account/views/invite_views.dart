import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';

KIcons placeIcon(String place) => switch (place) {
  'Instagram' => KIcons.instagram,
  'TikTok' => KIcons.tiktok,
  'WhatsApp' => KIcons.whatsapp,
  'Telegram' => KIcons.send,
  _ => KIcons.globe,
};

/// Numbers behind the invite page.
class InviteData {
  const InviteData({
    required this.link,
    required this.totals,
    required this.earned,
    required this.ready,
    required this.readyLabel,
    required this.waiting,
    required this.days,
    required this.places,
    required this.funnel,
  });

  static const creator = InviteData(
    link: 'krietas.com/c/jovination',
    totals: [128, 14, 6, 2],
    earned: 11500,
    ready: 6000,
    readyLabel: 'Added to balance',
    waiting: 5500,
    days: [
      [5, 7, 6, 9, 11, 13, 17, 19, 20, 21],
      [0, 1, 0, 1, 1, 2, 2, 1, 3, 3],
      [0, 0, 0, 1, 0, 1, 1, 0, 1, 2],
      [0, 0, 0, 0, 0, 0, 1, 0, 0, 1],
    ],
    places: [
      [64, 41, 23],
      [8, 5, 1],
      [3, 3, 0],
    ],
    funnel: [11, 43, 33],
  );

  static const brand = InviteData(
    link: 'krietas.com/invite/azania',
    totals: [54, 8, 3, 1],
    earned: 5750,
    ready: 5500,
    readyLabel: 'Krietas credit',
    waiting: 250,
    days: [
      [2, 3, 3, 4, 5, 6, 7, 7, 8, 9],
      [0, 0, 1, 0, 1, 1, 1, 1, 1, 2],
      [0, 0, 0, 0, 1, 0, 0, 1, 0, 1],
      [0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
    ],
    places: [
      [26, 19, 9],
      [4, 3, 1],
      [2, 1, 0],
    ],
    funnel: [15, 38, 33],
  );

  final String link, readyLabel;
  final int earned, ready, waiting;
  final List<int> totals, funnel;

  /// Ten three-day groups for visits, joined, verified and badge.
  final List<List<int>> days;

  /// Instagram, WhatsApp and TikTok for visits, joined and verified.
  final List<List<int>> places;
}

class InviteView extends StatefulWidget {
  const InviteView({super.key, required this.data, required this.links});

  final InviteData data;

  /// Address of the tracked links page.
  final String links;

  @override
  State<InviteView> createState() => _InviteViewState();
}

class _InviteViewState extends State<InviteView> {
  int _trend = 0, _place = 0;

  static const _names = [
    'Link visits, last 30 days',
    'Joined, last 30 days',
    'Verified, last 30 days',
    'Earned the badge, last 30 days',
  ];

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final d = widget.data;
    final trend = _names[_trend],
        total = d.totals[_trend],
        days = d.days[_trend];
    final [visits, joined, verified, badge] = d.totals;
    final top = days.reduce((a, b) => a > b ? a : b);
    final what = const ['visits', 'joined', 'verified'][_place];
    final counts = d.places[_place];
    final sum = counts.reduce((a, b) => a + b);
    return KPage(
      title: 'Invite & earn',
      glow: true,
      children: [
        KText('Invite people you know', h(32)),
        KCard(radius: 36, color: k.deep, [
          KText('Your invitation link', r(14), color: Brand.green),
          KText(d.link, b(18), color: Colors.white),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Btn(
                  'Copy link',
                  () => copyText(context, 'https://${d.link}', 'Link copied'),
                ),
              ),
              Expanded(
                child: Btn(
                  'Share',
                  () => shareSheet(context, link: d.link),
                  kind: BtnKind.light,
                ),
              ),
            ],
          ),
        ]),
        StatRow([
          ('$visits', 'Link visits'),
          ('$joined', 'Joined'),
          ('$verified', 'Verified'),
        ]),
        RowsCard([
          LinkRow(
            'A link for one place',
            icon: KIcons.link,
            onTap: () => context.push(widget.links),
          ),
        ]),
        KCard(gradient: Brand.money, [
          KText(
            'Earned from invitations',
            r(14),
            color: const Color(0xB3FFFFFF),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: MoneyText(d.earned, size: 40),
          ),
          Row(
            spacing: 10,
            children: [
              for (final (v, l) in [
                (tsh(d.ready), d.readyLabel),
                (tsh(d.waiting), 'Waiting, 7 days'),
              ])
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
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
        KCard(color: Brand.green, radius: 28, [
          VStack(2, align: CrossAxisAlignment.start, [
            KText(trend, b(14), color: Colors.black),
            KText('$total', h(32), color: Colors.black),
          ]),
          SmallBars([
            for (final n in days) top == 0 ? 0 : n / top,
          ], '${days.last}'),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              KText('28 Nov', r(12), color: Colors.black),
              KText('27 Dec', r(12), color: Colors.black),
            ],
          ),
          Pills(
            const ['Visits', 'Joined', 'Verified', 'Badge'],
            _trend,
            (i) => setState(() => _trend = i),
            onBg: Colors.black,
            onFg: Colors.white,
            offBg: Brand.lightBar,
            offFg: Colors.black,
          ),
        ]),
        KCard(
          title: 'From a visit to a verified account',
          radius: 28,
          gap: 18,
          [
            TrackRow('Visited your link', '$visits', 1, color: k.inkFill),
            TrackRow(
              'Signed up',
              '$joined',
              joined / visits,
              sub: '${d.funnel[0]}% of visits',
              color: Brand.leaf,
            ),
            TrackRow(
              'Got verified',
              '$verified',
              verified / visits,
              sub: '${d.funnel[1]}% of people who joined',
            ),
            TrackRow(
              'Earned the verified badge',
              '$badge',
              badge / visits,
              sub: '${d.funnel[2]}% of verified people',
              color: k.tintStrong,
            ),
          ],
        ),
        KCard(title: 'Which places work best', radius: 28, gap: 18, [
          Pills(
            const ['Visits', 'Joined', 'Verified'],
            _place,
            (i) => setState(() => _place = i),
          ),
          Center(
            child: Donut(
              [
                (counts[0] / sum, k.deep),
                (counts[1] / sum, Brand.green),
                (counts[2] / sum, Brand.leaf),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KText('$sum', h(32)),
                  KText(what, r(13), color: k.muted),
                ],
              ),
            ),
          ),
          for (final (i, (name, icon, dot)) in [
            ('Instagram', KIcons.instagram, k.deep),
            ('WhatsApp', KIcons.whatsapp, Brand.green),
            ('TikTok', KIcons.tiktok, Brand.leaf),
          ].indexed)
            Row(
              spacing: 12,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
                ),
                RowIcon(icon, height: 36),
                Expanded(
                  child: TitleSub(
                    name,
                    '${d.places[0][i]} visits · ${d.places[1][i]} joined · ${d.places[2][i]} verified',
                    subSize: 13,
                  ),
                ),
                KText('${(counts[i] * 100 / sum).round()}%', b(16)),
              ],
            ),
        ]),
        RowsCard(title: 'People you invited', lines: false, [
          for (final (p, n, s, v) in const [
            (Photos.alice, 'Alice', 'Got the verified badge', 5250),
            (Photos.jack, 'Jack', 'Verified', 250),
            (Photos.ben, 'Ben', 'Joined, not verified yet', 0),
          ])
            LinkRow(
              n,
              sub: s,
              photo: p,
              trailing: v == 0
                  ? const StatusBadge('Waiting', Tone.quiet)
                  : KText('+ ${tsh(v)}', b(14), color: k.tintText),
            ),
        ]),
      ],
    );
  }
}

/// Ten slim bars, the last one black with its value on top.
class SmallBars extends StatelessWidget {
  const SmallBars(
    this.values,
    this.tip, {
    super.key,
    this.height = 130,
    this.inactiveOutline,
  });

  final Color? inactiveOutline;

  final List<double> values;
  final String tip;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height + 20,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 6,
      children: [
        for (final (i, v) in values.indexed)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                // The value is wider than its bar, so it may stick out evenly.
                if (i == values.length - 1)
                  SizedBox(
                    height: 16,
                    child: OverflowBox(
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      child: KText(tip, b(12), color: Colors.black, max: 1),
                    ),
                  ),
                AnimatedContainer(
                  duration: Motion.move,
                  curve: Motion.smooth,
                  constraints: const BoxConstraints(maxWidth: 28),
                  height: 6 + (height - 6) * v,
                  decoration: BoxDecoration(
                    color: i == values.length - 1
                        ? Colors.black
                        : Brand.lightBar,
                    border: i != values.length - 1 && inactiveOutline != null
                        ? Border.all(color: inactiveOutline!)
                        : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class LinksView extends StatelessWidget {
  const LinksView(this.base, {super.key});

  /// The invitation link that the place is added to.
  final String base;

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<AccountRepository>().account,
    placeholder: Sample.account,
    builder: (context, a, _) => KPage(
      title: 'Your tracked links',
      footer: [Btn('Make a new link', () => _make(context, a))],
      children: [
        KText(
          'See which places bring people in.',
          r(14),
          color: context.k.muted,
        ),
        if (a.links.isNotEmpty)
          RowsCard([
            for (final l in a.links)
              LinkRow(
                l.title,
                sub: l.stats.split(' · ').take(2).join(' · '),
                icon: placeIcon(l.place),
                onTap: () => _open(context, a, l),
              ),
          ]),
      ],
    ),
  );

  String _url(TrackedLink l) =>
      'https://$base?from=${l.place.toLowerCase()}-${l.use.toLowerCase().replaceAll(' ', '-')}';

  void _open(BuildContext context, Account a, TrackedLink l) => showSheet(
    context,
    l.title,
    (sheet) => VStack(18, [
      KText(l.stats, r(14), color: sheet.k.muted),
      Btn('Copy link', () {
        Navigator.pop(sheet);
        copyText(context, _url(l), 'Link copied');
      }),
      Btn('Remove link', () {
        Navigator.pop(sheet);
        context.read<AccountRepository>().saveAccount(
          a.copyWith(links: a.links.where((x) => x != l).toList()),
        );
        toast(context, 'Link removed');
      }, kind: BtnKind.danger),
    ]),
  );

  void _make(BuildContext context, Account a) {
    var place = 'WhatsApp', use = 'Status', name = '';
    showSheet(
      context,
      'A link for one place',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText('Where you’ll share it', b(14)),
          ChipWrap(
            const [
              'WhatsApp',
              'Instagram',
              'TikTok',
              'Facebook',
              'Telegram',
              'Website',
            ],
            (x) => x == place,
            (x) => set(() => place = x),
          ),
          KText('As a', b(14)),
          ChipWrap(
            const ['Bio', 'Status', 'Story', 'Post', 'Direct message'],
            (x) => x == use,
            (x) => set(() => use = x),
          ),
          Field(
            'Name this link (optional)',
            icon: KIcons.profile,
            hint: 'December status',
            onChanged: (v) => name = v,
          ),
          Btn('Make and copy link', () {
            final l = TrackedLink(
              place,
              use.toLowerCase(),
              '0 visits · 0 joined · 0 verified',
              name: name.trim(),
            );
            Navigator.pop(sheet);
            context.read<AccountRepository>().saveAccount(
              a.copyWith(links: [l, ...a.links]),
            );
            copyText(context, _url(l), 'Link copied');
          }),
        ]),
      ),
    );
  }
}
