import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/public_website.dart';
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

/// "TSH 150K – TSH 400K"
String budget(Campaign c) => 'TSH ${short(c.min)} – TSH ${short(c.max)}';

String short(int v) => v >= 1000000
    ? '${((v / 10000).round() / 100).toString().replaceFirst(RegExp(r'\.0$'), '')}M'
    : v >= 1000
    ? '${v ~/ 1000}K'
    : '$v';

class PostCard extends StatelessWidget {
  const PostCard(
    this.post, {
    super.key,
    this.onTap,
    this.onMore,
    this.onAuthor,
  });

  final PostItem post;
  final VoidCallback? onTap, onMore, onAuthor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: Skeleton.of(context) ? null : context.k.card,
      borderRadius: BorderRadius.circular(42),
    ),
    child: Tap(
      onTap: onTap,
      label: post.caption,
      child: Photo(
        post.photo,
        height: 430,
        radius: 36,
        shade: Shades.post,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Tap(
                    onTap: onAuthor,
                    label: post.author.name,
                    child: Glass.photo(
                      lens: true,
                      line: Colors.transparent,
                      radius: 50,
                      padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          Photo.round(post.author.photo, 35),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 4,
                                  children: [
                                    Flexible(
                                      child: KText(
                                        post.author.name,
                                        b(14),
                                        color: Colors.white,
                                        max: 1,
                                      ),
                                    ),
                                    if (post.author.verified)
                                      const KIcon(
                                        KIcons.verifiedFill,
                                        size: 14,
                                        color: Brand.green,
                                      ),
                                  ],
                                ),
                                KText(
                                  'for ${post.forBrand}',
                                  r(12),
                                  color: Colors.white,
                                  max: 1,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                RoundBtn(KIcons.moreH, onMore, label: 'More', onPhoto: true),
              ],
            ),
            const Spacer(),
            Align(
              alignment: Alignment.centerLeft,
              child: KText(post.caption, m(16), color: Colors.white),
            ),
            const Gap(12),
            Glass.photo(
              radius: 52,
              height: 52,
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.sizeOf(context).width < 360 ? 8 : 18,
              ),
              child: Row(
                spacing: 6,
                children: [
                  const KIcon(KIcons.heartFill, color: Brand.green),
                  KText(post.likes, b(14), color: Colors.white),
                  const Gap(6),
                  const KIcon(KIcons.chatRoundDots, color: Colors.white),
                  KText(post.comments, b(14), color: Colors.white),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 6,
                      children: [
                        KIcon(
                          post.platform.icon,
                          size: 18,
                          color: Colors.white,
                        ),
                        Flexible(
                          child: KText(
                            post.platform.label,
                            b(12),
                            color: Colors.white,
                            max: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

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
                          child: KText(c.title, b(18), color: Colors.white),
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

class PhotoSetCard extends StatelessWidget {
  const PhotoSetCard(this.set, {super.key, this.onAuthor, this.onPhoto});

  final PhotoSetItem set;
  final VoidCallback? onAuthor;
  final ValueChanged<String>? onPhoto;

  @override
  Widget build(BuildContext context) =>
      KCard(gap: 12, padding: const EdgeInsets.all(12), [
        Tap(
          onTap: onAuthor,
          label: set.author.name,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              spacing: 10,
              children: [
                Photo.round(set.author.photo, 40),
                Expanded(
                  child: TitleSub(
                    set.author.name,
                    '${set.photos.length} photos · for ${set.forBrand}',
                    size: 14,
                    subSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 310,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: set.photos.length,
            separatorBuilder: (_, _) => const Gap(8),
            itemBuilder: (_, i) => Tap(
              onTap: onPhoto == null ? null : () => onPhoto!(set.photos[i]),
              label: 'Photo ${i + 1}',
              child: Photo(set.photos[i], width: 256, height: 310, radius: 26),
            ),
          ),
        ),
        KText(set.caption, m(14)),
      ]);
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
