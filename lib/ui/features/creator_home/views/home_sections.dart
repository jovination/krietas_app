import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_earn.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';

/// Campaigns that pay for every view, side by side. A single one is as wide as
/// a campaign.
class EarnCarousel extends StatelessWidget {
  const EarnCarousel(this.campaigns, this.sent, {super.key});

  final List<EarnCampaign> campaigns;

  /// Campaigns the creator already sent a video to.
  final Set<String> sent;

  Widget _card(EarnCampaign c, double width) =>
      _EarnCard(c, sent.contains(c.id), width);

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
        child: campaigns.length == 1
            ? _card(campaigns.single, double.infinity)
            : ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: campaigns.length,
                separatorBuilder: (_, _) => const Gap(10),
                itemBuilder: (context, i) => _card(campaigns[i], 290),
              ),
      ),
    ]);
  }
}

class _EarnCard extends StatelessWidget {
  const _EarnCard(this.campaign, this.sent, this.width);

  final EarnCampaign campaign;
  final bool sent;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    void open() => context.push('/c/earn/${c.id}${sent ? '/video' : ''}');
    return Tap(
      label:
          '${c.title}, TZS ${c.perView} per view, ${c.joined} of ${c.creators} joined, ${sent ? 'View' : 'Join'}',
      onTap: open,
      child: Photo(
        c.photo,
        blank: KIcons.briefcase,
        width: width,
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
                    lens: false,
                    radius: 18,
                    width: 36,
                    height: 36,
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
              radius: 36,
              padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: TitleSub(
                      'TZS ${c.perView} per view',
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
                    color: Brand.glassOnDark,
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
        onPageChanged: (_) => Feel.pick(),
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
