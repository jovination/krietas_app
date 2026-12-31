import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../data/services/sample_earn.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/earn_repository.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/earn_rules.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../widgets/earn_parts.dart';
import 'earn_review_views.dart';

/// "A", "A and B" or "A, B and C".
String _and(List<String> x) => x.length < 2
    ? x.join()
    : '${x.sublist(0, x.length - 1).join(', ')} and ${x.last}';

typedef _Mine = ({EarnCampaign? campaign, EarnVideo? video, Person me});

/// A campaign, the creator and the video they sent, if any.
class _WithMine extends StatelessWidget {
  const _WithMine(this.id, this.builder);

  final String id;
  final Widget Function(BuildContext, EarnCampaign, EarnVideo?, Person) builder;

  /// The list has no views for each day, so the video is read once more.
  static Future<EarnVideo?> _mineOf(EarnRepository earn, String id) async {
    final mine = (await earn.myEarnVideos())
        .where((v) => v.campaignId == id)
        .firstOrNull;
    return mine == null ? null : await earn.earnVideo(mine.id) ?? mine;
  }

  @override
  Widget build(BuildContext context) {
    final earn = context.read<EarnRepository>();
    final profile = context.read<ProfileRepository>();
    return LoadPage<_Mine>(
      load: () async => (
        campaign: await earn.earnCampaign(id),
        video: await _mineOf(earn, id),
        me: await profile.me(Role.creator),
      ),
      placeholder: (
        campaign: SampleEarn.campaigns.firstWhere(
          (c) => c.id == id,
          orElse: () => SampleEarn.campaigns.first,
        ),
        video: null,
        me: Sample.jovination,
      ),
      builder: (context, v, _) {
        final c = v.campaign;
        final hidden =
            c == null || (c.stage != EarnStage.open && v.video == null);
        return hidden
            ? const NoEarn(Role.creator)
            : builder(context, c, v.video, v.me);
      },
    );
  }
}

/// What the campaign pays, who can join and what to film.
class EarnDetailsView extends StatelessWidget {
  const EarnDetailsView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => _WithMine(id, (context, c, mine, me) {
    final (label, tone) = earnStage(c.stage);
    final making = isSample(context) ? SampleEarn.makes : me.makes;
    final fit = c.fit ?? EarnFit(c, me, making).rules;
    final ok = fit.verified && fit.followers && fit.category;
    final makes = c.categories.map((x) => x.toLowerCase()).toList();
    return KPage(
      title: 'Campaign',
      onBack: () => goBack(context, '/c'),
      footer: [
        if (mine != null)
          Btn('See my video', () => context.push('/c/earn/$id/video'))
        else if (!ok || c.full)
          Btn('See other campaigns', () => context.push('/c/campaigns'))
        else
          Btn('Join', () => context.push('/c/earn/$id/add')),
      ],
      children: [
        EarnCover(
          photo: c.photo,
          title: c.title,
          person: c.brand,
          status: label,
          tone: tone,
        ),
        KCard([
          Fact('Each view', 'TSH ${c.perView}'),
          Fact('You can earn', 'Up to ${tsh(c.each)}'),
          Fact('Where to post', platformsOf(c)),
          Fact('Creators', '${c.joined} of ${c.creators} joined'),
          Fact('Closes', longDay(c.closes)),
          Fact('You get paid', '${c.payAfter} days after approval'),
        ]),
        KCard([
          KText(
            c.full && mine == null
                ? 'All places are taken'
                : ok
                ? 'You can join'
                : 'You can’t join yet',
            b(16),
          ),
          _Rule(
            fit.verified,
            c.who == EarnWho.everyone
                ? 'Everyone can join'
                : me.verified
                ? 'You are verified'
                : 'You are not verified',
          ),
          _Rule(
            fit.followers,
            'You have ${followersOf(me)} followers, ${groupDigits(c.minFollowers)} needed',
          ),
          if (makes.isNotEmpty)
            _Rule(
              fit.category,
              fit.category
                  ? 'You make ${_and([for (final x in makes)
                      if (making.any((y) => y.toLowerCase() == x)) x])} videos'
                  : 'Only for ${_and(makes)} videos',
            ),
        ]),
        KCard([KText('The brief', b(16)), LongText(c.brief, r(14))]),
      ],
    );
  });
}

class _Rule extends StatelessWidget {
  const _Rule(this.ok, this.text);

  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) => ok
      ? TickLine(text)
      : Row(
          spacing: 10,
          children: [
            IconDot(
              KIcons.x,
              size: 24,
              iconSize: 12,
              bg: context.k.quiet,
              fg: context.k.ink,
            ),
            Expanded(child: KText(text, b(14))),
          ],
        );
}

/// Choose where the video is, paste its link and check what we found.
class EarnAddView extends StatelessWidget {
  const EarnAddView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => _WithMine(
    id,
    (context, c, mine, me) =>
        mine != null &&
            mine.status != EarnStatus.fix &&
            mine.status != EarnStatus.rejected
        ? NotDoneYet(
            title: 'You already sent a video',
            sub: 'One video for each campaign. See how it is doing.',
            action: 'See my video',
            route: '/c/earn/$id/video',
          )
        : _AddSteps(c, key: ValueKey(Skeleton.of(context))),
  );
}

class _AddSteps extends StatefulWidget {
  const _AddSteps(this.campaign, {super.key});

  final EarnCampaign campaign;

  @override
  State<_AddSteps> createState() => _AddStepsState();
}

class _AddStepsState extends State<_AddSteps> {
  final _link = TextEditingController();
  Platform? _platform;
  FoundVideo? _found;
  String? _error;
  bool _looking = false, _sending = false;
  int _ask = 0;

  EarnCampaign get c => widget.campaign;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      toast(context, 'Copy your video link first', icon: KIcons.link);
      return;
    }
    _link.text = text;
    await _look();
  }

  /// Reads the link and loads the video behind it.
  Future<void> _look() async {
    final ask = ++_ask;
    final text = _link.text.trim();
    final at = platformOfLink(text);
    final allowed = at != null && c.platforms.contains(at);
    setState(() {
      _found = null;
      _looking = allowed;
      _error = text.isEmpty || allowed
          ? null
          : at == null
          ? text.length < 12
                ? null
                : 'That isn’t a ${_and([for (final p in c.platforms) p.label]).replaceAll(' and ', ' or ')} link'
          : 'This campaign isn’t on ${at.label}';
      if (allowed) _platform = at;
    });
    if (!allowed) return;
    // Typing asks for each letter, so a real lookup waits for a pause.
    if (!isSample(context)) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted || ask != _ask) return;
    }
    FoundVideo? found;
    String? error;
    try {
      found = await context.read<EarnRepository>().findVideo(c, text);
    } on ApiException catch (e) {
      error = e.message;
    } on OfflineException {
      error = 'You’re offline. Check your connection and try again.';
    }
    if (!mounted || ask != _ask) return;
    setState(() {
      _found = found;
      _error = error;
      _looking = false;
    });
  }

  void _clear() {
    _ask++;
    _link.clear();
    setState(() {
      _found = null;
      _error = null;
      _looking = false;
    });
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final sent = await worked(
      context.read<EarnRepository>().sendVideo(
        c,
        _platform!,
        _link.text.trim().replaceFirst(RegExp('^https?://'), ''),
        _found!,
      ),
    );
    if (!mounted) return;
    if (!sent) return setState(() => _sending = false);
    context.go('/c');
    context.push('/c/earn/${c.id}/video');
  }

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Add your video',
    onBack: () => goBack(context, '/c/earn/${c.id}'),
    footer: [Btn('Submit', _send, enabled: _found != null, busy: _sending)],
    children: [
      Heading(
        'Where did you post it?',
        '${c.title} · TSH ${c.perView} per view',
      ),
      VStack(10, [
        KText('Posted on', m(15)),
        TileRow(columns: c.platforms.length.clamp(2, 3), [
          for (final p in c.platforms)
            IconTile(p.icon, p.label, _platform == p, () {
              final other =
                  _link.text.isNotEmpty && platformOfLink(_link.text) != p;
              if (other) _clear();
              setState(() => _platform = p);
            }),
        ]),
      ]),
      VStack(10, [
        Row(
          children: [
            Expanded(child: KText('Video link', m(15))),
            Tap(
              label: 'Paste',
              onTap: _paste,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 4,
                ),
                child: KText('Paste', b(15), color: context.k.tintText),
              ),
            ),
          ],
        ),
        Field(
          null,
          icon: KIcons.link,
          controller: _link,
          keyboard: TextInputType.url,
          hint: _platform == null
              ? 'Your video link'
              : 'Your ${_platform!.label} link',
          error: _error,
          onChanged: (_) => _look(),
        ),
      ]),
      if (_looking || _found != null)
        _FoundCard(c, _found, _link.text.trim(), _clear)
      else ...[
        LongText(c.brief, r(14), color: context.k.muted),
        if (c.byKrietas)
          Align(
            alignment: Alignment.centerLeft,
            child: Tap(
              label: 'No video yet? Record with prompts',
              onTap: () => context.push('/c/earn/${c.id}/record'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: KText('No video yet? Record with prompts', b(14)),
              ),
            ),
          ),
      ],
    ],
  );
}

class _FoundCard extends StatelessWidget {
  const _FoundCard(this.campaign, this.found, this.link, this.onRemove);

  final EarnCampaign campaign;
  final String link;
  final FoundVideo? found;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final f = found;
    Widget stat(int? n, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (f == null)
            Container(
              width: 44,
              height: 18,
              decoration: BoxDecoration(
                color: context.k.quiet,
                borderRadius: BorderRadius.circular(8),
              ),
            )
          else
            KText(n == null ? '–' : groupDigits(n), b(18)),
          KText(label, r(12), color: context.k.muted),
        ],
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.k.card,
        borderRadius: BorderRadius.circular(32),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 146,
              child: f == null
                  ? ColoredBox(
                      color: context.k.quiet,
                      child: const Center(child: Spinner()),
                    )
                  : Photo(
                      f.photo ?? campaign.photo,
                      width: 146,
                      child: Center(
                        child: PlayDot(
                          onTap: () => playEarn(
                            context,
                            f.photo ?? campaign.photo,
                            title: 'Your video',
                            link: link,
                          ),
                        ),
                      ),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: f == null
                          ? const Gap(36)
                          : RoundBtn(
                              KIcons.x,
                              onRemove,
                              label: 'Remove video',
                              size: 36,
                              iconSize: 16,
                              bg: context.k.soft,
                            ),
                    ),
                    KText(
                      f == null ? 'Getting your video' : campaign.title,
                      b(16),
                    ),
                    if (f != null)
                      KText(
                        [
                          if (isSample(context))
                            '@jovination'
                          else if (f.author.isNotEmpty)
                            f.author,
                          if (f.length.isNotEmpty) f.length,
                        ].join(' · '),
                        r(13),
                        color: context.k.muted,
                      ),
                    const Gap(14),
                    Row(
                      children: [
                        stat(f?.views, 'Views'),
                        stat(f?.likes, 'Likes'),
                      ],
                    ),
                    const Gap(10),
                    Row(
                      children: [
                        stat(f?.comments, 'Comments'),
                        stat(f?.shares, 'Shares'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The creator's own video: how it does, or what to change.
class EarnMineView extends StatelessWidget {
  const EarnMineView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => _WithMine(id, (context, c, v, me) {
    if (v == null) {
      return Skeleton.of(context)
          ? const Scaffold(backgroundColor: Brand.forest)
          : NotDoneYet(
              title: 'No video yet',
              sub: 'Add your video and its numbers show here.',
              action: 'Add your video',
              route: '/c/earn/$id/add',
            );
    }
    return v.status == EarnStatus.fix || v.status == EarnStatus.rejected
        ? _SentBack(c, v)
        : _MyAnalytics(c, v);
  });
}

/// Takes a video back before it is approved, after asking.
class _RemoveVideo extends StatelessWidget {
  const _RemoveVideo(this.campaign, this.video, {this.color});

  final EarnCampaign campaign;
  final EarnVideo video;
  final Color? color;

  Future<void> _remove(BuildContext context) async {
    final earn = context.read<EarnRepository>();
    final again = campaign.stage == EarnStage.open
        ? 'and you can send another video'
        : 'but the campaign is closed, so you can’t send another';
    final yes = await confirm(
      context,
      title: 'Remove this video?',
      sub:
          'It won’t be reviewed or paid. The post stays on ${video.platform.label}, $again.',
      action: 'Remove',
      quiet: true,
    );
    if (!yes || !await worked(earn.removeVideo(video.id))) return;
    if (!context.mounted) return;
    toast(context, 'Video removed', icon: KIcons.trash2);
    context.go('/c');
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Tap(
      label: 'Remove video',
      onTap: () => _remove(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        child: KText('Remove video', b(15), color: color ?? context.k.ink),
      ),
    ),
  );
}

/// A video that needs a fix or was not accepted.
class _SentBack extends StatelessWidget {
  const _SentBack(this.campaign, this.video);

  final EarnCampaign campaign;
  final EarnVideo video;

  @override
  Widget build(BuildContext context) {
    final c = campaign, v = video;
    final fix = v.status == EarnStatus.fix;
    final (label, tone) = earnStatus(v, mine: true);
    return KPage(
      title: 'Your video',
      onBack: () => goBack(context, '/c/earn'),
      action: c.byKrietas
          ? null
          : RoundBtn(
              KIcons.chatRoundDots,
              () => context.push('/c/chats/${c.brand.id}'),
              label: 'Message ${c.brand.name}',
              glass: true,
            ),
      footer: [
        Btn(
          fix ? 'Send it again' : 'Send a new video',
          () => context.push('/c/earn/${c.id}/add'),
          enabled: c.stage == EarnStage.open,
        ),
      ],
      children: [
        EarnCover(
          photo: v.photo ?? c.photo,
          title: c.title,
          person: c.brand,
          status: label,
          tone: tone,
          playTitle: 'Your video',
          link: v.link,
        ),
        Timeline([
          (Stage.done, 'Sent for review', v.when),
          (
            Stage.now,
            '${c.brand.name} ${fix ? 'asked for a fix' : 'didn’t accept it'}',
            v.note,
          ),
          if (c.stage != EarnStage.open)
            (Stage.later, 'Campaign closed', 'New videos can’t be sent')
          else if (fix)
            (Stage.later, 'Payout', '${c.payAfter} days after approval')
          else
            (Stage.later, 'No payout', 'You can still send a new video'),
        ]),
        if (v.file case final file?) KCard([FileRow(file)]),
        KCard([
          LinkRow(
            v.link,
            sub: 'Your video on ${v.platform.label}',
            icon: KIcons.link,
            onTap: () => copyText(context, 'https://${v.link}', 'Link copied'),
          ),
        ]),
        _RemoveVideo(c, v),
      ],
    );
  }
}

/// Dark green page with the number that matters on top.
class _MyAnalytics extends StatelessWidget {
  const _MyAnalytics(this.campaign, this.video);

  final EarnCampaign campaign;
  final EarnVideo video;

  @override
  Widget build(BuildContext context) {
    final c = campaign, v = video;
    final waiting = v.status == EarnStatus.review;
    final paid = v.status == EarnStatus.paid;
    final earned = v.earned(c);
    final left = c.each * c.perView - earned;
    final part = earned / c.each;
    return LightStatusBar(
      child: Scaffold(
        backgroundColor: Brand.forest,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kContentWidth),
            child: UnderTitle(
              color: Brand.forest,
              gap: 12,
              bar: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: KText(
                        'Your analytics',
                        b(18),
                        color: Colors.white,
                      ),
                    ),
                  ),
                  RoundBtn(
                    KIcons.x,
                    () => goBack(context, '/c/earn'),
                    label: 'Close',
                    glass: true,
                    bg: Brand.glassOnDark,
                    fg: Colors.white,
                  ),
                ],
              ),
              list: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  bottomInset(context) + 10,
                ),
                children: [
                  VStack(12, [
                    if (waiting) ...[
                      KCard(color: Brand.green, radius: 36, gap: 4, [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: KText(tsh(earned), h(52), color: Colors.black),
                        ),
                        const Gap(4),
                        KText(
                          v.counting ? v.viewsText : '${v.viewsText} × TSH 1',
                          r(14),
                          color: Colors.black,
                        ),
                        KText('Under review', b(14), color: Colors.black),
                      ]),
                      Track(
                        part.clamp(.02, 1),
                        height: 8,
                        bg: const Color(0x33FFFFFF),
                      ),
                      KText(
                        '${tsh(c.each)} is the most you can earn from this campaign',
                        r(13),
                        color: const Color(0xCCFFFFFF),
                        align: TextAlign.center,
                      ),
                      Timeline([
                        (Stage.done, 'Sent for review', v.when),
                        (
                          Stage.now,
                          '${c.brand.name} review',
                          c.byKrietas
                              ? 'You’ll get a notification either way'
                              : 'Within 3 days, or Krietas reviews it',
                        ),
                        (
                          Stage.later,
                          'Payout',
                          '${c.payAfter} days after approval',
                        ),
                      ]),
                    ] else ...[
                      ViewsHero(
                        big: tsh(earned),
                        lines: [
                          v.counting ? v.viewsText : '${v.viewsText} × TSH 1',
                          paid
                              ? 'Paid to you on ${shortDay(v.pays!)}'
                              : 'Approved, paid to you on ${shortDay(v.pays!)}',
                        ],
                        views: v.views,
                        days: v.days,
                      ),
                      TilePair(
                        RingTile(
                          (part * 100).round(),
                          'of ${tsh(c.each)}',
                          plain: true,
                        ),
                        ReactedTile(v),
                      ),
                      TilePair(
                        v.audience
                            ? NumberTile(
                                '${v.watched}%',
                                'watched to the end',
                                'Average is ${EarnAverage.watched}%',
                                color: const Color(0xFFE3F9DA),
                                fg: Colors.black,
                              )
                            : NumberTile(
                                groupDigits(v.reactions),
                                'reactions',
                                'Likes, comments and shares',
                                color: const Color(0xFFE3F9DA),
                                fg: Colors.black,
                              ),
                        NumberTile(
                          tsh(left),
                          paid
                              ? 'was still open to earn'
                              : 'you can still earn',
                          'TSH ${Fees.now.perView} for every view',
                          color: const Color(0xFF000000),
                          fg: Colors.white,
                          footColor: Brand.green,
                        ),
                      ),
                    ],
                    Row(
                      spacing: 10,
                      children: [
                        for (final (n, label) in [
                          (v.likes, 'Likes'),
                          (v.comments, 'Comments'),
                          (v.shares, 'Shares'),
                        ])
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color: context.k.card,
                                borderRadius: BorderRadius.circular(26),
                              ),
                              child: Column(
                                children: [
                                  KText(groupDigits(n), b(18)),
                                  KText(label, r(13), color: context.k.muted),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (!waiting && v.audience) const WhoWatched('new to you'),
                    KCard([
                      KText('Your money', b(18)),
                      if (waiting)
                        Fact('Waiting for approval', tsh(earned))
                      else
                        Fact(
                          paid ? 'Held' : 'Held until ${shortDay(v.pays!)}',
                          tsh(paid ? 0 : earned),
                        ),
                      Fact('Paid to your balance', tsh(paid ? earned : 0)),
                    ]),
                    KCard(padding: const EdgeInsets.all(18), [
                      Row(
                        spacing: 14,
                        children: [
                          Photo(
                            v.photo ?? c.photo,
                            width: 64,
                            height: 64,
                            radius: 22,
                          ),
                          Expanded(
                            child: TitleSub(
                              c.title,
                              '${v.platform.label} · ${v.when.toLowerCase()}',
                              subSize: 13,
                            ),
                          ),
                          PlayDot(
                            onTap: () => playEarn(
                              context,
                              v.photo ?? c.photo,
                              title: 'Your video',
                              link: v.link,
                            ),
                          ),
                        ],
                      ),
                    ]),
                    const Gap(4),
                    Btn('See my earnings', () => context.push('/c/earnings')),
                    if (waiting) _RemoveVideo(c, v, color: Colors.white),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

typedef MyEarn = ({List<EarnVideo> videos, List<EarnCampaign> campaigns});

Future<MyEarn> Function() myEarn(EarnRepository repo) =>
    () async => (
      videos: await repo.myEarnVideos(),
      campaigns: await repo.earnCampaigns(),
    );

extension on MyEarn {
  EarnCampaign? of(EarnVideo v) =>
      campaigns.where((c) => c.id == v.campaignId).firstOrNull;
  int sum(EarnStatus s) => videos
      .where((v) => v.status == s)
      .fold(0, (a, v) => a + (of(v) == null ? 0 : v.earned(of(v)!)));
  int get views =>
      videos.where((v) => v.accepted).fold(0, (a, v) => a + v.views);
}

MyEarn _sample() => (
  videos: SampleEarn.videos
      .where((v) => v.creator.id == Sample.jovination.id)
      .toList(),
  campaigns: SampleEarn.campaigns,
);

/// Every video the creator sent, with what they earned together.
class EarnHubView extends StatelessWidget {
  const EarnHubView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<MyEarn>(
    quick: true,
    load: myEarn(context.read()),
    placeholder: _sample(),
    builder: (context, mine, loader) {
      final good = mine.videos.where((v) => v.accepted).toList()
        ..sort((a, z) => z.pays!.compareTo(a.pays!));
      final other = mine.videos.where((v) => !v.accepted);
      final next = good
          .where((v) => v.status == EarnStatus.approved)
          .lastOrNull
          ?.pays;
      return KPage(
        title: 'Your videos',
        onBack: () => goBack(context, '/c'),
        onRefresh: loader.load,
        children: [
          if (mine.videos.isEmpty)
            EmptyState(
              photos: const [Photos.reach, Photos.friends, Photos.hero],
              title: 'No videos yet',
              sub: 'Post a video for a campaign and earn from every view.',
              action: 'See campaigns',
              onAction: () => context.go('/c'),
            ),
          if (good.isNotEmpty) ...[
            ViewsHero(
              big: groupDigits(mine.views),
              lines: [
                'views on ${good.length} ${good.length == 1 ? 'video' : 'videos'}',
                'TSH ${Fees.now.perView} for every view',
              ],
              views: mine.views,
              days: earnDays(good),
            ),
            TilePair(
              NumberTile(
                tsh(mine.sum(EarnStatus.approved)),
                'held for you',
                next == null ? 'Nothing waiting' : 'Paid on ${shortDay(next)}',
                color: const Color(0xFF000000),
                fg: Colors.white,
                footColor: Brand.green,
              ),
              NumberTile(
                tsh(mine.sum(EarnStatus.paid)),
                'paid to you',
                'See my earnings',
                color: pale(context),
                fg: context.k.ink,
                onTap: () => context.push('/c/earnings'),
              ),
            ),
          ],
          if (mine.videos.isNotEmpty) KText('Every video', b(18)),
          MoreList([
            for (final v in [...other, ...good])
              if (mine.of(v) case final c?) MyVideoCard(c, v),
          ]),
        ],
      );
    },
  );
}

class MyVideoCard extends StatelessWidget {
  const MyVideoCard(this.campaign, this.video, {super.key});

  final EarnCampaign campaign;
  final EarnVideo video;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = earnStatus(video, mine: true);
    return SideCard(
      photo: campaign.photo,
      badge: StatusBadge(label, tone),
      onTap: () => context.push('/c/earn/${campaign.id}/video'),
      top: [
        KText(campaign.title, b(16), max: 1),
        const Gap(4),
        for (final fact in [
          video.viewsText,
          if (!video.counting) '${video.reactedText} reacted',
        ])
          KText(fact, r(14), color: context.k.muted, max: 1),
      ],
    );
  }
}

/// Black card that opens the hub. Nothing shows until a video was approved.
class MyVideosCard extends StatelessWidget {
  const MyVideosCard({super.key});

  @override
  Widget build(BuildContext context) => _MyEarnBuilder((context, mine) {
    if (mine.views == 0) return const SizedBox.shrink();
    return KCard(
      color: const Color(0xFF000000),
      onTap: () => context.push('/c/earn'),
      [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KText(groupDigits(mine.views), h(40), color: Colors.white),
                  const Gap(4),
                  KText('views on your videos', r(14), color: Colors.white),
                  const Gap(18),
                  KText('See all analytics', b(14), color: Brand.green),
                ],
              ),
            ),
            const IconDot(
              KIcons.arrowUpRight,
              size: 44,
              iconSize: 20,
              bg: Brand.green,
              fg: Colors.black,
            ),
          ],
        ),
      ],
    );
  });
}

/// Videos that are still in progress, for My work.
class MyEarnWork extends StatelessWidget {
  const MyEarnWork({super.key});

  @override
  Widget build(BuildContext context) => _MyEarnBuilder((context, mine) {
    final open = mine.videos.where((v) => v.status != EarnStatus.paid);
    if (open.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: VStack(16, [
        SectionTitle('Create and earn', onAll: () => context.push('/c/earn')),
        for (final v in open)
          if (mine.of(v) case final c?) MyVideoCard(c, v),
      ]),
    );
  });
}

/// A small part of a page that keeps itself up to date.
class _MyEarnBuilder extends StatefulWidget {
  const _MyEarnBuilder(this.builder);

  final Widget Function(BuildContext, MyEarn) builder;

  @override
  State<_MyEarnBuilder> createState() => _MyEarnBuilderState();
}

class _MyEarnBuilderState extends State<_MyEarnBuilder> {
  late final Loader<MyEarn> _loader = Loader(myEarn(context.read()));
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    _changes = context.read<DataChanges>().changes.listen(
      (_) => _loader.load(),
    );
  }

  @override
  void dispose() {
    _changes.cancel();
    _loader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _loader,
    builder: (context, _) => _loader.value == null
        ? const SizedBox.shrink()
        : widget.builder(context, _loader.value!),
  );
}
