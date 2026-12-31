import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/public_website.dart';
import '../../../app/session.dart';
import '../../../domain/models/models.dart';
import '../../../domain/repositories/repositories.dart';
import '../kit.dart';

extension PlatformIcon on Platform {
  KIcons get icon => switch (this) {
    Platform.instagram => KIcons.instagram,
    Platform.tiktok => KIcons.tiktok,
    Platform.youtube => KIcons.youtube,
  };
}

/// "TZS 150K – TZS 400K"
String budget(Campaign c) => 'TZS ${short(c.min)} – TZS ${short(c.max)}';

class CampaignCard extends StatelessWidget {
  const CampaignCard(
    this.campaign, {
    super.key,
    required this.onTap,
    this.onMore,
    this.badge,
  });

  final Campaign campaign;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    return ZoomArea(
      c.photo,
      child: Tap(
        onTap: onTap,
        label: '${c.title}, ${c.brand.name}, ${budget(c)}, closes ${c.closes}',
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Skeleton.of(context) ? null : context.k.card,
            borderRadius: BorderRadius.circular(40),
          ),
          child: VStack(0, [
            ZoomPhoto(
              child: Photo(
                c.photo,
                blank: KIcons.briefcase,
                drift: true,
                height: 240,
                radius: 36,
                shade: Shades.card,
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Photo.round(c.brand.photo, 33),
                        const Gap(8),
                        Expanded(
                          child: Row(
                            spacing: 4,
                            children: [
                              Flexible(
                                child: KText(
                                  c.brand.name,
                                  b(14),
                                  color: Colors.white,
                                  max: 1,
                                ),
                              ),
                              if (c.brand.verified)
                                const KIcon(
                                  KIcons.verifiedFill,
                                  size: 16,
                                  color: Brand.green,
                                ),
                            ],
                          ),
                        ),
                        badge ??
                            RoundBtn(
                              KIcons.moreH,
                              onMore,
                              label: 'More',
                              onPhoto: true,
                            ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: KText(
                            c.title,
                            b(18),
                            color: Colors.white,
                            max: 1,
                          ),
                        ),
                        for (final p in c.platforms)
                          KIcon(p.icon, size: 18, color: Colors.white),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Flexible(
                    flex: 3,
                    child: _fact(context, 'EST. BUDGET', budget(c)),
                  ),
                  Flexible(flex: 2, child: _fact(context, 'CLOSES', c.closes)),
                  const IconDot(
                    KIcons.sendFill,
                    size: 36,
                    iconSize: 18,
                    bg: Brand.green,
                    fg: Colors.black,
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _fact(BuildContext context, String k, String v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      KText(k, r(11), color: context.k.muted),
      KText(v, b(12)),
    ],
  );
}

/// "Post options" and "Campaign options".
void postOptions(BuildContext context, Person author) => showSheet(
  context,
  null,
  (sheet) => RowsCard([
    for (final (icon, name, sub, run) in [
      (
        KIcons.profile,
        'View profile',
        null,
        () => context.push('/people/${author.id}'),
      ),
      (KIcons.send, 'Share', null, () => sharePerson(context, author)),
      (KIcons.flag, 'Report', null, () => reportSheet(context, author.id)),
      if (canBlock(context) && author.id.isNotEmpty)
        (
          KIcons.closeCircle,
          'Block',
          null,
          () => blockPerson(context, author.id, author.name),
        ),
    ])
      LinkRow(
        name,
        sub: sub,
        icon: icon,
        onTap: () {
          Navigator.pop(sheet);
          run();
        },
      ),
  ]),
);

/// Where a person can be seen on the web.
String personLink(BuildContext context, Person p) => !p.isBrand
    ? 'krietas.com/c/${p.handle.isEmpty ? p.id : p.handle.replaceFirst('@', '')}'
    : isSample(context)
    ? 'krietas.com/b/${p.id}'
    : 'krietas.com/creator/brands/${p.id}';

void sharePerson(BuildContext context, Person p, {String? sub}) => shareSheet(
  context,
  link: personLink(context, p),
  sub: sub ?? p.name,
  photo: p.photo,
);

void shareSheet(
  BuildContext context, {
  required String link,
  required String sub,
  required String photo,
}) => showSheet(
  context,
  'Share',
  (sheet) => VStack(18, [
    KCard(padding: const EdgeInsets.all(14), [
      Row(
        spacing: 14,
        children: [
          Photo(photo, width: 50, height: 50, radius: 16),
          Expanded(child: TitleSub(link, sub)),
        ],
      ),
    ]),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (icon, name) in const [
          (KIcons.link, 'Copy link'),
          (KIcons.whatsapp, 'WhatsApp'),
          (KIcons.instagram, 'Instagram'),
          (KIcons.tiktok, 'TikTok'),
          (KIcons.send, 'Telegram'),
        ])
          Tap(
            label: name,
            onTap: () {
              Navigator.pop(sheet);
              _share(context, name, 'https://$link');
            },
            child: ExcludeSemantics(
              child: Column(
                spacing: 6,
                children: [
                  IconDot(icon, size: 56, bg: sheet.k.card),
                  KText(name, m(12)),
                ],
              ),
            ),
          ),
      ],
    ),
  ]),
);

/// WhatsApp and Telegram take a link along. Instagram and TikTok do not, so
/// it is copied for pasting there.
Future<void> _share(BuildContext context, String place, String link) async {
  final to = switch (place) {
    'WhatsApp' => Uri.https('wa.me', '/', {'text': link}),
    'Telegram' => Uri.https('t.me', '/share/url', {'url': link}),
    'Instagram' => Uri.https('www.instagram.com', '/'),
    'TikTok' => Uri.https('www.tiktok.com', '/'),
    _ => null,
  };
  if (to == null || to.query.isEmpty) {
    copyText(
      context,
      link,
      to == null ? 'Link copied' : 'Link copied. Paste it in $place',
    );
  }
  if (to != null) await openPublicWebsite(context, '$to');
}

/// Opens a web page outside the app.
Future<void> openPublicWebsite(BuildContext context, String address) async {
  final uri = Uri.tryParse(
    address.contains('://') ? address : 'https://$address',
  );
  if (uri != null &&
      const {'http', 'https'}.contains(uri.scheme) &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty) {
    try {
      if (await context.read<OpenWebsite>()(uri)) {
        return;
      }
    } on PlatformException {
      // A browser may be absent or restricted on this device.
    } on MissingPluginException {
      // Other platforms can still copy the public address.
    }
  }
  if (!context.mounted) return;
  showSheet(
    context,
    'Browser unavailable',
    (sheet) => VStack(14, [
      KText(address, r(16)),
      Btn('Copy website address', () {
        Navigator.pop(sheet);
        copyText(context, address, 'Website copied');
      }),
    ]),
  );
}

/// Shows a file that Krietas keeps, also one that only some people may see.
Future<void> openStoredFile(BuildContext context, String ref) async {
  String? address;
  await worked(() async {
    address = await context.read<AppData>().fileLink(ref);
  }());
  if (address != null && context.mounted) {
    await openPublicWebsite(context, address!);
  }
}

/// Stops contact between this person and another, once they are sure.
Future<void> blockPerson(BuildContext context, String id, String name) async {
  final yes = await confirm(
    context,
    title: 'Block $name?',
    sub:
        'You won’t be able to message each other or work together on new '
        'campaigns. They aren’t told.',
    action: 'Block',
  );
  if (!yes || !context.mounted) return;
  final done = await worked(context.read<AccountRepository>().block(id, name));
  if (done && context.mounted) toast(context, '$name is blocked');
}

Future<void> unblockPerson(BuildContext context, String id, String name) async {
  final done = await worked(context.read<AccountRepository>().unblock(id));
  if (done && context.mounted) toast(context, '$name is unblocked');
}

/// Creators and brands can block people. The Krietas team can't.
bool canBlock(BuildContext context) =>
    const {Role.creator, Role.brand}.contains(context.read<Session>().role);

/// "Report" and "Block" for a person.
void personOptions(BuildContext context, Person p) => canBlock(context)
    ? showActions(context, '', [
        (KIcons.flag, 'Report', null, () => reportSheet(context, p.id)),
        (
          KIcons.closeCircle,
          'Block',
          null,
          () => blockPerson(context, p.id, p.name),
        ),
      ])
    : reportSheet(context, p.id);

/// Reports a person, or a campaign, by its [id].
void reportSheet(BuildContext context, String id, {bool campaign = false}) =>
    showSheet(context, 'Report', (sheet) {
      var reason = 'Fraud', words = '';
      return StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KCard([
            for (final (i, x) in const [
              'Spam',
              'Fraud',
              'Harassment',
              'Inappropriate',
              'Misleading',
              'Something else',
            ].indexed) ...[
              if (i > 0) const HairLine(),
              Tap(
                label: x,
                selected: x == reason,
                onTap: () => set(() => reason = x),
                child: SizedBox(
                  height: 36,
                  child: Row(
                    children: [
                      Expanded(child: KText(x, m(16))),
                      RadioDot(x == reason),
                    ],
                  ),
                ),
              ),
            ],
          ]),
          Field(
            'What happened?',
            hint: 'A sentence or two helps our team',
            lines: 4,
            onChanged: (v) => set(() => words = v.trim()),
          ),
          Btn('Submit report', () async {
            Navigator.pop(sheet);
            final sent = await worked(
              context.read<AccountRepository>().report(
                id,
                reason,
                words,
                campaign: campaign,
              ),
            );
            if (sent && context.mounted) toast(context, 'Report sent');
          }, enabled: words.length >= 10),
        ]),
      );
    });

/// Photo tiles of different heights in two columns, as on every Discover
/// page. More come when they are asked for.
class CoverGrid extends StatefulWidget {
  const CoverGrid(this.count, this.tile, {super.key, this.onMore});

  static const step = 20;

  final int count;

  /// Brings the next ones. Null when there are no more than [count].
  final Future<void> Function()? onMore;

  /// Builds one tile for its place and height.
  final Widget Function(int, double) tile;

  @override
  State<CoverGrid> createState() => _CoverGridState();
}

class _CoverGridState extends State<CoverGrid> {
  static const _heights = [240.0, 180.0, 200.0, 260.0, 220.0, 180.0];
  int _shown = CoverGrid.step;
  bool _busy = false;

  Future<void> _more() async {
    setState(() => _shown += CoverGrid.step);
    if (widget.count >= _shown || widget.onMore == null) return;
    setState(() => _busy = true);
    await widget.onMore!();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.count < _shown ? widget.count : _shown;
    Widget column(int from) => VStack(8, [
      for (var i = from; i < n; i += 2)
        widget.tile(i, _heights[i % _heights.length]),
    ]);
    return VStack(16, [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Expanded(child: column(0)),
          Expanded(child: column(1)),
        ],
      ),
      if (!_busy && (widget.count > n || widget.onMore != null))
        Center(child: SmallBtn('Show more', _more, kind: BtnKind.light)),
    ]);
  }
}

/// A creator on a Discover page: engagement and one button above, name,
/// followers and town below.
class CreatorTile extends StatelessWidget {
  const CreatorTile({
    super.key,
    required this.photo,
    required this.name,
    required this.sub,
    required this.height,
    required this.button,
    required this.onTap,
    this.er,
    this.verified = false,
  });

  final String photo, name, sub;
  final String? er;
  final double height;
  final bool verified;
  final Widget button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    label: 'Open $name',
    onTap: onTap,
    child: Photo(
      photo,
      height: height,
      radius: 30,
      shade: Shades.tile,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: er == null
                      ? const SizedBox.shrink()
                      : GlassBadge('$er ER', dot: false),
                ),
              ),
              button,
            ],
          ),
          const Spacer(),
          Row(
            spacing: 4,
            children: [
              Flexible(child: KText(name, b(16), color: Colors.white, max: 1)),
              if (verified)
                const KIcon(KIcons.verifiedFill, size: 18, color: Brand.green),
            ],
          ),
          KText(sub, r(12), color: Colors.white, max: 1),
        ],
      ),
    ),
  );
}
