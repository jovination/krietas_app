import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_earn.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../account/views/own_picture.dart';
import 'share_loop.dart';

/// Campaigns that pay for every view, side by side.
class EarnCarousel extends StatelessWidget {
  const EarnCarousel(this.campaigns, this.sent, {super.key});

  final List<EarnCampaign> campaigns;

  /// Campaigns the creator already sent a video to.
  final Set<String> sent;

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.textScalerOf(context).scale(16) / 16;
    return VStack(14, [
      const TitleSub(
        'Create and earn',
        'Post a video. Earn from every view.',
        size: 18,
      ),
      SizedBox(
        height: 400 * big.clamp(1, 1.4),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: campaigns.length,
          separatorBuilder: (_, _) => const Gap(10),
          itemBuilder: (context, i) =>
              _EarnCard(campaigns[i], sent.contains(campaigns[i].id)),
        ),
      ),
    ]);
  }
}

class _EarnCard extends StatelessWidget {
  const _EarnCard(this.campaign, this.sent);

  final EarnCampaign campaign;
  final bool sent;

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    void open() => context.push('/c/earn/${c.id}${sent ? '/video' : ''}');
    return Tap(
      label:
          '${c.title}, TSH 1 per view, ${c.joined} of ${c.creators} joined, ${sent ? 'View' : 'Join'}',
      onTap: open,
      child: Photo(
        c.photo,
        blank: KIcons.briefcase,
        width: 290,
        radius: 36,
        shade: Shades.post,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 6,
              children: [
                for (final p in c.platforms)
                  Glass.photo(
                    radius: 19,
                    width: 38,
                    height: 38,
                    child: Center(
                      child: KIcon(p.icon, size: 18, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: KText(c.title, h(26), color: Colors.white, max: 2),
            ),
            const Gap(14),
            Glass.photo(
              lens: true,
              radius: 36,
              padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: TitleSub(
                      'TSH 1 per view',
                      '${c.joined} of ${c.creators} joined',
                      size: 14,
                      subSize: 12,
                      color: Colors.white,
                      subColor: Colors.white,
                    ),
                  ),
                  Glass.photo(
                    radius: 28,
                    height: 54,
                    color: const Color(0x59FFFFFF),
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Center(
                      widthFactor: 1,
                      child: KText(
                        sent ? 'View' : 'Join',
                        b(15),
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three short reads.
class TipsCard extends StatelessWidget {
  const TipsCard(this.tips, {super.key});

  final List<GrowthTip> tips;

  @override
  Widget build(BuildContext context) => KCard([
    const TitleSub('Growth tips', 'Short reads you can use today', size: 18),
    for (final (i, t) in tips.indexed)
      Tap(
        label: t.title,
        onTap: () => context.push('/c/tips/${i + 1}'),
        child: Row(
          spacing: 12,
          children: [
            Photo(t.photo, width: 56, height: 56, radius: 18),
            Expanded(
              child: TitleSub(
                t.title,
                '${t.steps.length} steps',
                size: 15,
                subSize: 13,
              ),
            ),
            const KIcon(KIcons.arrowUpRight, size: 20),
          ],
        ),
      ),
  ]);
}

class NewBrandsCard extends StatelessWidget {
  const NewBrandsCard(this.brands, {super.key});

  final List<Person> brands;

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.textScalerOf(context).scale(16) / 16;
    return KCard(padding: const EdgeInsets.symmetric(vertical: 20), [
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: TitleSub(
          'New brands on Krietas',
          'Get to know them before their first campaign',
          size: 18,
        ),
      ),
      SizedBox(
        height: 140 + 42 * big,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final p in brands)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Tap(
                  label: dots([p.name, if (p.verified) 'Verified', p.about]),
                  onTap: () => context.push('/people/${p.id}'),
                  child: SizedBox(
                    width: 132,
                    child: VStack(8, [
                      Photo(p.photo, height: 132, radius: 26),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            spacing: 4,
                            children: [
                              Flexible(child: KText(p.name, b(14), max: 1)),
                              if (p.verified)
                                const KIcon(
                                  KIcons.verifiedFill,
                                  size: 14,
                                  color: Brand.green,
                                ),
                            ],
                          ),
                          KText(p.about, r(12), color: context.k.muted, max: 1),
                        ],
                      ),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}

/// The invite card in the look of krietas.com.
class ShareEarnCard extends StatelessWidget {
  const ShareEarnCard(this.invites, {super.key});

  final Invites invites;

  @override
  Widget build(BuildContext context) =>
      OwnPicture(Role.creator, (own) => _card(context, own ?? ''));

  Widget _card(BuildContext context, String photo) {
    final link = invites.link;
    const side = EdgeInsets.symmetric(horizontal: 24);
    return KCard(
      color: ShareLoop.forest,
      gap: 14,
      padding: const EdgeInsets.only(top: 20, bottom: 24),
      [
        Tap(
          onTap: () => context.push('/c/invite'),
          child: VStack(20, [
            ShareLoop(photo),
            Padding(
              padding: side,
              child: VStack(14, [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: KText(
                    'SHARE & EARN',
                    const TextStyle(
                      fontFamily: 'Luckiest Guy',
                      fontSize: 44,
                      height: .9,
                      letterSpacing: .88,
                    ),
                    color: Brand.green,
                  ),
                ),
                KText(
                  'Earn up to ${tsh(invites.reward)} for each person you '
                  'invite when they sign up, complete their profile and earn '
                  'a verified badge.',
                  r(16),
                  color: const Color(0xFFE8EBE6),
                ),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: side,
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: const Color(0x668FF466)),
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: KText(link, b(14), color: Brand.green, max: 1)),
                CopyPill('https://$link'),
              ],
            ),
          ),
        ),
        Padding(
          padding: side,
          child: Btn(
            'Share',
            () => shareSheet(
              context,
              link: link,
              sub: 'Your invite link',
              photo: photo,
            ),
          ),
        ),
      ],
    );
  }
}

/// One tip, full screen. Swipe for the next one.
class TipView extends StatefulWidget {
  const TipView(this.first, {super.key});

  /// Counted from 1.
  final int first;

  @override
  State<TipView> createState() => _TipViewState();
}

class _TipViewState extends State<TipView> {
  late final _pages = PageController(initialPage: widget.first - 1);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LoadPage(
    quick: true,
    load: context.read<FeedRepository>().tips,
    placeholder: SampleEarn.tips,
    builder: (context, tips, _) => _page(context, tips),
  );

  Widget _page(BuildContext context, List<GrowthTip> tips) => LightStatusBar(
    scrim: true,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: PageView(
        controller: _pages,
        children: [
          for (final (i, t) in tips.indexed)
            Photo(
              t.photo,
              shade: Shades.moment,
              child: SizedBox.expand(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: kContentWidth),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        topInset(context),
                        20,
                        bottomInset(context),
                      ),
                      child: VStack(14, [
                        Row(
                          children: [
                            Expanded(
                              child: KText(
                                'Growth tip ${i + 1} of ${tips.length}',
                                b(14),
                                color: Colors.white,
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
                        KText(t.title, h(40), color: Colors.white),
                        for (final (n, s) in t.steps.indexed)
                          Row(
                            spacing: 12,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: Brand.green,
                                  shape: BoxShape.circle,
                                ),
                                child: KText(
                                  '${n + 1}',
                                  b(13),
                                  color: Colors.black,
                                ),
                              ),
                              Expanded(
                                child: KText(s, r(16), color: Colors.white),
                              ),
                            ],
                          ),
                        const Gap(4),
                        Btn(t.action, () => context.pushReplacement(t.route)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
