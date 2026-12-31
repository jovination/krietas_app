import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/use_cases/earn_rules.dart';
import '../../../core/kit.dart';

(String, Tone) earnStage(EarnStage s) => switch (s) {
  EarnStage.open => ('Open', Tone.good),
  EarnStage.review => ('In review', Tone.wait),
  EarnStage.changes => ('Changes needed', Tone.wait),
  EarnStage.draft => ('Draft', Tone.quiet),
  EarnStage.closed => ('Closed', Tone.quiet),
};

(String, Tone) earnStatus(EarnVideo v, {bool mine = false}) =>
    switch (v.status) {
      EarnStatus.review => ('Under review', Tone.quiet),
      EarnStatus.fix => (mine ? 'Fix needed' : 'Fix asked', Tone.wait),
      EarnStatus.rejected => ('Not accepted', Tone.quiet),
      EarnStatus.approved => (
        mine
            ? 'Held until ${shortDay(v.pays!)}'
            : 'Pays on ${shortDay(v.pays!)}',
        mine ? Tone.good : Tone.wait,
      ),
      EarnStatus.paid => ('Paid', Tone.good),
    };

String whoCanJoin(EarnCampaign c) =>
    '${c.who.label}, ${groupDigits(c.minFollowers)}+';

String platformsOf(EarnCampaign c) =>
    c.platforms.map((p) => p.label).join(', ');

int daysLeftOf(EarnCampaign c) =>
    c.closes.difference(DateTime.now()).inDays.clamp(0, 999);

/// Averages across Krietas, used to say how a video does.
abstract final class EarnAverage {
  static const reacted = 6.1, shares = 80, watched = 31;
}

/// Plays a video. Real ones play in their platform's own player.
Future<void> playEarn(
  BuildContext context,
  String photo, {
  required String title,
  required String link,
}) => isSample(context) || link.isEmpty
    ? VideoPreview.open(context, photo, title: title)
    : openPost(context, link, photo: photo, title: title);

typedef EarnDays = List<(DateTime, int)>;

/// Adds the days of several videos up. Null when these are sample videos.
EarnDays? earnDays(Iterable<EarnVideo> videos) {
  if (videos.any((v) => v.days == null)) return null;
  final sum = <DateTime, int>{};
  for (final v in videos) {
    for (final (day, n) in v.days!) {
      sum[day] = (sum[day] ?? 0) + n;
    }
  }
  return [for (final d in sum.keys.toList()..sort()) (d, sum[d]!)];
}

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// The last seven days as bars from 0 to 1, with the letter under each.
({List<double> bars, List<String> letters, int best, int most}) _bars(
  int views,
  EarnDays? days,
) {
  if (days == null) {
    final total = _week.fold(0.0, (a, x) => a + x);
    return (
      bars: _week,
      letters: _days,
      best: 3,
      most: (views / total).round(),
    );
  }
  final last = days.length > 7 ? days.sublist(days.length - 7) : days;
  final most = last.fold(0, (a, d) => d.$2 > a ? d.$2 : a);
  return (
    bars: [for (final (_, n) in last) most == 0 ? 0 : n / most],
    letters: [for (final (d, _) in last) _days[d.weekday - 1]],
    best: most == 0 ? -1 : last.indexWhere((d) => d.$2 == most),
    most: most,
  );
}

/// How seven days share the views. The fourth day is the best one.
const _week = [.25, .42, .61, 1.0, .87, .77, .68];
const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _barOnGreen = Color(0xFF74D94E);

/// The pale green tile.
Color pale(BuildContext c) => Theme.brightnessOf(c) == Brightness.dark
    ? c.k.tintStrong
    : const Color(0xFFE3F9DA);

/// A photo with who made it, a status and, for videos, a play button.
class EarnCover extends StatelessWidget implements KeepsStill {
  const EarnCover({
    super.key,
    required this.photo,
    required this.title,
    required this.person,
    required this.status,
    this.tone = Tone.good,
    this.playTitle,
    this.link = '',
  });

  final String photo, title, status;

  /// Where the video was posted.
  final String link;
  final Person person;
  final Tone tone;

  /// Set for videos: what the player says.
  final String? playTitle;

  @override
  Widget build(BuildContext context) => Photo(
    photo,
    blank: KIcons.briefcase,
    height: 330,
    radius: 40,
    shade: Shades.cover,
    padding: const EdgeInsets.all(18),
    child: Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 8,
              children: [
                Photo.round(person.photo, 36),
                Expanded(
                  child: Row(
                    spacing: 4,
                    children: [
                      Flexible(
                        child: KText(
                          person.name,
                          b(14),
                          color: Colors.white,
                          max: 1,
                        ),
                      ),
                      if (person.verified)
                        const KIcon(
                          KIcons.verifiedFill,
                          size: 16,
                          color: Brand.green,
                        ),
                    ],
                  ),
                ),
                GlassBadge(status, tone: tone),
              ],
            ),
            const Spacer(),
            KText(title, h(28), color: Colors.white, max: 2),
          ],
        ),
        if (playTitle != null)
          Center(
            child: PlayDot(
              size: 72,
              onTap: () =>
                  playEarn(context, photo, title: playTitle!, link: link),
            ),
          ),
      ],
    ),
  );
}

class PlayDot extends StatelessWidget {
  const PlayDot({super.key, required this.onTap, this.size = 44});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Tap(
    label: 'Play video',
    onTap: onTap,
    child: Glass.photo(
      radius: size / 2,
      width: size,
      height: size,
      color: const Color(0x66000000),
      child: Center(
        child: KIcon(KIcons.playFill, size: size * .4, color: Colors.white),
      ),
    ),
  );
}

/// Green card with a very large number and seven rounded bars.
class ViewsHero extends StatelessWidget {
  const ViewsHero({
    super.key,
    required this.big,
    required this.lines,
    required this.views,
    this.days,
  });

  final String big;

  /// The last line is bold when there is more than one.
  final List<String> lines;
  final int views;

  /// Views for each day, or null for the made-up week.
  final EarnDays? days;

  @override
  Widget build(BuildContext context) {
    final (:bars, :letters, :best, :most) = _bars(views, days);
    final day = days == null || best < 0
        ? 'Thursday'
        : _weekdays[days![days!.length - bars.length + best].$1.weekday - 1];
    return KCard(color: Brand.green, radius: 36, gap: 18, [
      VStack(2, align: CrossAxisAlignment.start, [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: KText(big, h(60), color: Colors.black),
        ),
        const Gap(2),
        for (final (i, l) in lines.indexed)
          KText(
            l,
            i > 0 && i == lines.length - 1 ? b(14) : r(14),
            color: Colors.black,
          ),
      ]),
      if (best >= 0)
        Semantics(
          label: 'Views by day. $day was best with ${groupDigits(most)}',
          child: ExcludeSemantics(
            child: SizedBox(
              height: 240,
              child: Fill(
                (t) => Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 8,
                  children: [
                    for (final (i, x) in bars.indexed)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (i == best) ...[
                              SizedBox(
                                height: 34,
                                child: OverflowBox(
                                  maxWidth: 120,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: KText(
                                      groupDigits(most),
                                      b(13),
                                      color: Colors.white,
                                      max: 1,
                                    ),
                                  ),
                                ),
                              ),
                              const Gap(8),
                            ],
                            Container(
                              height: 36 + (166 - 36) * x * t,
                              alignment: Alignment.topCenter,
                              padding: const EdgeInsets.only(top: 12),
                              decoration: BoxDecoration(
                                color: i == best ? Colors.black : _barOnGreen,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: i == best
                                  ? const DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                      ),
                                      child: SizedBox.square(dimension: 12),
                                    )
                                  : null,
                            ),
                            const Gap(8),
                            SizedBox(
                              height: 20,
                              child: KText(
                                letters[i],
                                i == best ? b(13) : r(13),
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// The small bars on the green card that opens the analytics.
class MiniBars extends StatelessWidget {
  const MiniBars(this.days, {super.key});

  final EarnDays? days;

  @override
  Widget build(BuildContext context) {
    final (:bars, letters: _, :best, most: _) = _bars(0, days);
    if (best < 0) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 5,
        children: [
          for (final (i, x) in bars.indexed)
            Container(
              width: 12,
              height: 12 + 72 * x,
              decoration: BoxDecoration(
                color: i == best ? Colors.black : _barOnGreen,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
        ],
      ),
    );
  }
}

/// Two tiles of the same height.
class TilePair extends StatelessWidget {
  const TilePair(this.a, this.b, {super.key});

  final Widget a, b;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Expanded(child: a),
        Expanded(child: b),
      ],
    ),
  );
}

/// A number, what it means, and one line at the bottom.
class NumberTile extends StatelessWidget {
  const NumberTile(
    this.value,
    this.label,
    this.foot, {
    super.key,
    this.color,
    this.fg,
    this.footColor,
    this.pill = false,
    this.onTap,
  });

  final String value, label, foot;
  final Color? color, fg, footColor;
  final bool pill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Tile(
    color: color ?? context.k.card,
    onTap: onTap,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: KText(value, h(38), color: fg),
      ),
      const Gap(8),
      KText(label, r(14), color: fg ?? context.k.muted),
      const Spacer(),
      const Gap(12),
      if (pill)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Skeleton.of(context) ? null : Brand.green,
            borderRadius: BorderRadius.circular(20),
          ),
          child: KText(
            foot,
            b(12),
            color: Colors.black,
            align: TextAlign.center,
          ),
        )
      else
        KText(foot, b(13), color: footColor ?? fg),
    ],
  );
}

class RingTile extends StatelessWidget {
  const RingTile(this.percent, this.label, {super.key, this.plain = false});

  final int percent;
  final String label;

  /// Black instead of dark green.
  final bool plain;

  @override
  Widget build(BuildContext context) => _Tile(
    gradient: plain ? null : Brand.money,
    color: plain ? const Color(0xFF000000) : null,
    align: CrossAxisAlignment.center,
    children: [
      Donut(
        [
          (percent.clamp(1, 100).toDouble(), Brand.green),
          if (percent < 100)
            ((100 - percent).toDouble(), const Color(0x26FFFFFF)),
        ],
        size: 104,
        stroke: 9,
        child: KText('$percent%', h(26), color: Colors.white),
      ),
      const Spacer(),
      const Gap(10),
      KText(label, r(14), color: Colors.white, align: TextAlign.center),
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.children,
    this.color,
    this.gradient,
    this.onTap,
    this.align = CrossAxisAlignment.stretch,
  });

  final List<Widget> children;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 172),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Skeleton.of(context) ? Skeleton.tone(context) : color,
        gradient: Skeleton.of(context) ? null : gradient,
        borderRadius: BorderRadius.circular(34),
        border: gradient != null || color == const Color(0xFF000000)
            ? Border.all(color: const Color(0x14FFFFFF))
            : null,
      ),
      child: Opacity(
        opacity: Skeleton.of(context) ? 0 : 1,
        child: Column(crossAxisAlignment: align, children: children),
      ),
    ),
  );
}

/// Share of viewers who reacted, against the average.
class ReactedTile extends StatelessWidget {
  const ReactedTile(this.video, {super.key});

  final EarnVideo video;

  @override
  Widget build(BuildContext context) {
    final usual = video.average?.reacted;
    final by = video.reacted - (usual ?? 0);
    return NumberTile(
      '${video.reacted.toStringAsFixed(1)}%',
      'liked, commented or shared',
      usual == null
          ? 'of ${groupDigits(video.views)} views'
          : '${by < 0 ? '−' : '+'}${by.abs().toStringAsFixed(1)} vs average',
      pill: usual != null,
    );
  }
}

/// Three circles that touch: where viewers are, their age and one more.
class WhoWatched extends StatelessWidget {
  const WhoWatched(this.third, {super.key});

  final String third;

  @override
  Widget build(BuildContext context) => KCard(radius: 36, gap: 12, [
    KText('Who watched', h(24)),
    LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        Widget dot(
          double size,
          String value,
          String label,
          double text, {
          Color? color,
          Gradient? gradient,
          Color fg = Colors.black,
        }) => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          padding: EdgeInsets.all(size * .1),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Skeleton.of(context) ? Skeleton.tone(context) : color,
            gradient: Skeleton.of(context) ? null : gradient,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                KText(value, h(text), color: fg),
                const Gap(3),
                KText(label, r(12), color: fg),
              ],
            ),
          ),
        );
        return SizedBox(
          height: w * .82,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: w * .05,
                child: dot(
                  w * .58,
                  '82%',
                  'in Tanzania',
                  42,
                  color: Brand.green,
                ),
              ),
              Positioned(
                right: w * .09,
                top: 0,
                child: dot(
                  w * .34,
                  '64%',
                  third,
                  26,
                  color: const Color(0xFFE3F9DA),
                ),
              ),
              Positioned(
                right: 0,
                top: w * .32,
                child: dot(
                  w * .46,
                  '71%',
                  'aged 18 to 34',
                  32,
                  gradient: Brand.money,
                  fg: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    ),
    KText('Dar es Salaam, Arusha, Mwanza', r(14), color: context.k.muted),
  ]);
}

/// The comment most people liked, on the video itself.
class TopComment extends StatelessWidget {
  const TopComment(this.photo, this.video, {super.key});

  final String photo;
  final EarnVideo video;

  @override
  Widget build(BuildContext context) => Photo(
    photo,
    height: 300,
    radius: 36,
    padding: const EdgeInsets.all(14),
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Glass.photo(
        radius: 28,
        color: const Color(0x80000000),
        padding: const EdgeInsets.all(18),
        child: VStack(8, [
          KText('“${video.topComment}”', h(20), color: Colors.white),
          KText(
            'Top comment, ${video.topLikes} likes',
            r(13),
            color: Colors.white,
          ),
        ]),
      ),
    ),
  );
}

/// Real views over the ones nobody pays for.
class RealViews extends StatelessWidget {
  const RealViews(this.video, {super.key, required this.unpaid});

  final EarnVideo video;
  final String unpaid;

  @override
  Widget build(BuildContext context) {
    final skeleton = Skeleton.of(context);
    return Container(
      decoration: BoxDecoration(
        color: skeleton ? Skeleton.tone(context) : const Color(0xFF000000),
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      child: VStack(0, [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: skeleton ? null : Brand.green,
            borderRadius: BorderRadius.circular(36),
          ),
          child: VStack(18, align: CrossAxisAlignment.stretch, [
            KText('98%', h(54), color: Colors.black),
            Row(
              children: [
                Expanded(
                  child: KText('real views', r(14), color: Colors.black),
                ),
                KText(groupDigits(video.views), b(14), color: Colors.black),
              ],
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            spacing: 18,
            children: [
              KText('2%', h(34), color: Colors.white),
              Expanded(child: KText(unpaid, r(14), color: Colors.white)),
              KText(groupDigits(video.fake), b(14), color: Colors.white),
            ],
          ),
        ),
      ]),
    );
  }
}

/// Views, likes, comments and shares.
StatRow videoStats(EarnVideo v) => StatRow([
  (v.counting ? '–' : groupDigits(v.views), 'Views'),
  (groupDigits(v.likes), 'Likes'),
  (groupDigits(v.comments), 'Comments'),
  (groupDigits(v.shares), 'Shares'),
]);

/// The facts everyone checks before a campaign goes live.
List<Widget> earnFacts(EarnCampaign c) => [
  Fact('Views', groupDigits(c.views)),
  Fact('Creators', '${c.creators}'),
  Fact('Each creator', 'Up to ${tsh(c.each)}'),
  Fact('Where they post', platformsOf(c)),
  Fact('Who can join', whoCanJoin(c)),
  Fact(
    'What they make',
    c.categories.isEmpty ? 'Anything' : c.categories.join(', '),
  ),
  Fact('Closes', longDay(c.closes)),
];

String creatorLine(EarnVideo v) =>
    '${v.creator.verified ? 'Verified creator' : 'Creator'}, ${followersOf(v.creator)} followers.';
