import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../data/services/sample_earn.dart';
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

class InviteView extends StatefulWidget {
  const InviteView(this.role, {super.key, required this.links});

  final Role role;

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
  Widget build(BuildContext context) => LoadPage<Invites>(
    load: () => context.read<AccountRepository>().invites(widget.role),
    placeholder: widget.role == Role.brand
        ? SampleEarn.brandInvites
        : SampleEarn.creatorInvites,
    builder: (context, d, loader) => d.open && d.link.isNotEmpty
        ? _page(context, d, loader)
        : KPage(
            title: 'Invite & earn',
            onRefresh: loader.load,
            children: [
              EmptyState(
                photos: const [Photos.friends, Photos.alice, Photos.jack],
                title: 'Inviting is closed for now',
                sub: d.closedText,
              ),
            ],
          ),
  );

  static int _share(int part, int whole) =>
      whole == 0 ? 0 : (part * 100 / whole).round();

  Widget _page(BuildContext context, Invites d, Loader<Invites> loader) {
    final k = context.k;
    final trend = _names[_trend],
        total = d.totals[_trend],
        days = d.days.isEmpty ? const <int>[] : d.days[_trend];
    final dots = [k.deep, Brand.green, Brand.leaf, k.tintStrong, k.quietStrong];
    final [visits, joined, verified, badge] = d.totals;
    final top = days.fold(0, (a, b) => a > b ? a : b);
    final what = const ['visits', 'joined', 'verified'][_place];
    final counts = [
      for (final (_, v, j, a) in d.places) [v, j, a][_place],
    ];
    final sum = counts.fold(0, (a, b) => a + b);
    final now = DateTime.now();
    final sample = isSample(context);
    return KPage(
      title: 'Invite & earn',
      glow: true,
      onRefresh: loader.load,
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
                  () => shareSheet(
                    context,
                    link: d.link,
                    sub: 'Your invitation link',
                    photo: context
                        .read<ProfileRepository>()
                        .ownerProfile(widget.role)
                        .photo,
                  ),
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
                (
                  tsh(d.ready),
                  widget.role == Role.brand
                      ? 'Krietas credit'
                      : 'Added to balance',
                ),
                (tsh(d.waiting), 'Waiting, ${d.holdDays} days'),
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
          if (days.isNotEmpty)
            SmallBars([
              for (final n in days) top == 0 ? 0 : n / top,
            ], '${days.last}'),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              KText(
                sample
                    ? '28 Nov'
                    : shortDay(now.subtract(const Duration(days: 29))),
                r(12),
                color: Colors.black,
              ),
              KText(
                sample ? '27 Dec' : shortDay(now),
                r(12),
                color: Colors.black,
              ),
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
              visits == 0 ? 0 : joined / visits,
              sub: '${_share(joined, visits)}% of visits',
              color: Brand.leaf,
            ),
            TrackRow(
              'Got verified',
              '$verified',
              visits == 0 ? 0 : verified / visits,
              sub: '${_share(verified, joined)}% of people who joined',
            ),
            TrackRow(
              'Earned the verified badge',
              '$badge',
              visits == 0 ? 0 : badge / visits,
              sub: '${_share(badge, verified)}% of verified people',
              color: k.tintStrong,
            ),
          ],
        ),
        if (d.places.isNotEmpty)
          KCard(title: 'Which places work best', radius: 28, gap: 18, [
            Pills(
              const ['Visits', 'Joined', 'Verified'],
              _place,
              (i) => setState(() => _place = i),
            ),
            Center(
              child: Donut(
                [
                  for (final (i, n) in counts.indexed)
                    (sum == 0 ? 0.0 : n / sum, dots[i % dots.length]),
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
            for (final (i, (name, v, j, a)) in d.places.indexed)
              Row(
                spacing: 12,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dots[i % dots.length],
                    ),
                  ),
                  RowIcon(placeIcon(name), height: 36),
                  Expanded(
                    child: TitleSub(
                      name,
                      '$v visits · $j joined · $a verified',
                      subSize: 13,
                    ),
                  ),
                  KText('${_share(counts[i], sum)}%', b(16)),
                ],
              ),
          ]),
        if (d.people.isNotEmpty)
          RowsCard(title: 'People you invited', lines: false, [
            for (final (n, s, v) in d.people)
              LinkRow(
                n,
                sub: s,
                photo: sample
                    ? const {
                        'Alice': Photos.alice,
                        'Jack': Photos.jack,
                        'Ben': Photos.ben,
                      }[n]
                    : null,
                icon: KIcons.profile,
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
  const LinksView(this.role, {super.key});

  final Role role;

  @override
  Widget build(BuildContext context) => LoadPage<Invites>(
    load: () => context.read<AccountRepository>().invites(role),
    placeholder: SampleEarn.creatorInvites.withLinks(Sample.account.links),
    builder: (context, v, _) => KPage(
      title: 'Your tracked links',
      footer: [Btn('Make a new link', () => _make(context), enabled: v.open)],
      children: [
        KText(
          v.open ? 'See which places bring people in.' : v.closedText,
          r(14),
          color: context.k.muted,
        ),
        if (v.links.isNotEmpty)
          RowsCard([
            for (final l in v.links)
              LinkRow(
                l.title,
                sub: l.stats.split(' · ').take(2).join(' · '),
                icon: placeIcon(l.place),
                onTap: () => _open(context, v, l),
              ),
          ]),
      ],
    ),
  );

  /// Links of the design have no address of their own.
  String _url(Invites v, TrackedLink l) => l.url.isNotEmpty
      ? (l.url.startsWith('http') ? l.url : 'https://${l.url}')
      : 'https://${v.link}?from=${l.place.toLowerCase()}-${l.use.toLowerCase().replaceAll(' ', '-')}';

  void _open(BuildContext context, Invites v, TrackedLink l) => showSheet(
    context,
    l.title,
    (sheet) => VStack(18, [
      KText(l.stats, r(14), color: sheet.k.muted),
      Btn('Copy link', () {
        Navigator.pop(sheet);
        copyText(context, _url(v, l), 'Link copied');
      }),
      Btn('Remove link', () async {
        Navigator.pop(sheet);
        final done = await worked(
          context.read<AccountRepository>().removeLink(l),
        );
        if (done && context.mounted) toast(context, 'Link removed');
      }, kind: BtnKind.danger),
    ]),
  );

  void _make(BuildContext context) {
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
          Btn('Make and copy link', () async {
            Navigator.pop(sheet);
            final accounts = context.read<AccountRepository>();
            String? url;
            await worked(() async {
              url = await accounts.makeLink(place, use, name.trim());
            }());
            if (url == null || !context.mounted) return;
            copyText(
              context,
              url!.startsWith('http') ? url! : 'https://$url',
              'Link copied',
            );
          }),
        ]),
      ),
    );
  }
}
