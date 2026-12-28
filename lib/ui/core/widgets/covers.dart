import 'package:material_ui/material_ui.dart';

import '../../../domain/models/models.dart';
import '../kit.dart';

/// Large photo with the brand, a status badge and the campaign title.
class CampaignCover extends StatelessWidget implements KeepsStill {
  const CampaignCover(
    this.campaign,
    this.status, {
    super.key,
    this.tone = Tone.good,
  });

  final Campaign campaign;
  final String status;
  final Tone tone;

  @override
  Widget build(BuildContext context) => ZoomCover(
    height: 330,
    radius: 40,
    child: Photo(
      campaign.photo,
      pull: true,
      height: 330,
      radius: 40,
      shade: Shades.cover,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 8,
            children: [
              Photo.round(campaign.brand.photo, 36),
              Expanded(
                child: Row(
                  spacing: 4,
                  children: [
                    Flexible(
                      child: KText(
                        campaign.brand.name,
                        b(14),
                        color: Colors.white,
                        max: 1,
                      ),
                    ),
                    if (campaign.brand.verified)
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
          KText(campaign.title, h(32), color: Colors.white),
        ],
      ),
    ),
  );
}

/// Small card repeating which campaign a form is about.
class CampaignMini extends StatelessWidget {
  const CampaignMini(this.campaign, {super.key, this.sub});

  final Campaign campaign;
  final String? sub;

  @override
  Widget build(BuildContext context) =>
      KCard(padding: const EdgeInsets.all(18), [
        Row(
          spacing: 12,
          children: [
            Photo(campaign.photo, width: 56, height: 56, radius: 18),
            Expanded(
              child: TitleSub(
                campaign.title,
                sub ?? '${campaign.brand.name} · due ${campaign.closes}',
              ),
            ),
          ],
        ),
      ]);
}

enum Stage { done, now, later }

/// Where a project stands, from top to bottom.
class Timeline extends StatelessWidget {
  const Timeline(this.steps, {super.key});

  final List<(Stage, String, String)> steps;

  @override
  Widget build(BuildContext context) => KCard(gap: 16, [
    for (final (state, title, sub) in steps)
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          if (Skeleton.of(context))
            const Gap(28)
          else
            switch (state) {
              Stage.done => const IconDot(
                KIcons.check,
                size: 28,
                iconSize: 16,
                bg: Brand.green,
                fg: Colors.black,
              ),
              _ => Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: state == Stage.now && !Skeleton.of(context)
                      ? context.k.inkFill
                      : context.k.quiet,
                ),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: state == Stage.now
                        ? context.k.accentOnInk
                        : context.k.card,
                  ),
                ),
              ),
            },
          Expanded(
            child: VStack(2, align: CrossAxisAlignment.start, [
              KText(
                title,
                state == Stage.later ? m(16) : b(16),
                color: state == Stage.later ? context.k.muted : null,
              ),
              KText(sub, r(14), color: context.k.muted),
            ]),
          ),
        ],
      ),
  ]);
}

/// Green tick with a line of text.
class TickLine extends StatelessWidget {
  const TickLine(this.text, {super.key, this.on = true});

  final String text;
  final bool on;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      CheckDot(size: 24, on: on),
      Expanded(child: KText(text, b(14))),
    ],
  );
}

/// Photo card for picking categories, past work and similar.
class PhotoTile extends StatelessWidget {
  const PhotoTile(
    this.photo,
    this.label,
    this.on,
    this.onTap, {
    super.key,
    this.height = 112,
  });

  final String photo, label;
  final bool on;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) => Tap(
    label: label,
    selected: on,
    onTap: onTap,
    child: Photo(
      photo,
      height: height,
      radius: 24,
      border: on ? Border.all(color: Brand.green, width: 3) : null,
      padding: const EdgeInsets.all(8),
      child: Stack(
        children: [
          if (on)
            const Align(
              alignment: Alignment.topRight,
              child: CheckDot(size: 24),
            ),
          Align(
            alignment: Alignment.bottomLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: GlassBadge(label, dot: false),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Icon tile for a small set of choices.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, this.label, this.on, this.onTap, {super.key});

  final KIcons icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Tap(
      label: label,
      selected: on,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.quick,
        curve: Motion.smooth,
        height: 88,
        decoration: BoxDecoration(
          color: on ? k.inkFill : k.card,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            KIcon(icon, size: 24, color: on ? k.onInk : k.ink),
            KText(label, b(14), color: on ? k.onInk : k.ink, max: 1),
          ],
        ),
      ),
    );
  }
}

/// Lays tiles out in equal columns.
class TileRow extends StatelessWidget {
  const TileRow(this.tiles, {super.key, this.columns = 3});

  final List<Widget> tiles;
  final int columns;

  @override
  Widget build(BuildContext context) => MoreList(gap: 8, [
    for (var i = 0; i < tiles.length; i += columns)
      Row(
        spacing: 8,
        children: [
          for (var j = i; j < i + columns; j++)
            Expanded(child: j < tiles.length ? tiles[j] : const SizedBox()),
        ],
      ),
  ]);
}

/// Video frame with a glass play button and the file name.
class VideoBox extends StatelessWidget {
  const VideoBox(
    this.photo,
    this.file,
    this.onTap, {
    super.key,
    this.height = 300,
  });

  final String photo, file;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    label: 'Play $file',
    onTap: onTap,
    child: Photo(
      photo,
      height: height,
      radius: 32,
      padding: const EdgeInsets.all(14),
      child: Stack(
        children: [
          const Center(
            child: Glass.photo(
              lens: true,
              radius: 32,
              width: 64,
              height: 64,
              color: Color(0x4D000000),
              line: Brand.glassBadgeLine,
              child: Center(
                child: KIcon(KIcons.playFill, size: 26, color: Colors.white),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomLeft,
            child: GlassBadge(file, dot: false),
          ),
        ],
      ),
    ),
  );
}

/// Full screen player used for submitted videos.
class VideoPreview extends StatefulWidget {
  const VideoPreview(this.photo, {super.key, this.title});

  final String photo;
  final String? title;

  static Future<void> open(
    BuildContext context,
    String photo, {
    String? title,
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => VideoPreview(photo, title: title),
    ),
  );

  @override
  State<VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<VideoPreview>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 38),
  )..value = widget.title == null ? .3 : 0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _toggle() => setState(() => _c.isAnimating ? _c.stop() : _c.repeat());

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Photo(
      widget.photo,
      shade: Shades.post,
      padding: EdgeInsets.fromLTRB(
        20,
        topInset(context),
        20,
        bottomInset(context) + 10,
      ),
      child: SizedBox.expand(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: RoundBtn(
                KIcons.x,
                () => Navigator.pop(context),
                label: 'Close',
                onPhoto: true,
              ),
            ),
            Expanded(
              child: Tap(
                onTap: _toggle,
                label: _c.isAnimating ? 'Pause' : 'Play',
                child: Center(
                  child: AnimatedOpacity(
                    duration: Motion.quick,
                    curve: Motion.smooth,
                    opacity: _c.isAnimating ? 0 : 1,
                    child: const Glass.photo(
                      radius: 40,
                      width: 80,
                      height: 80,
                      child: Center(
                        child: KIcon(
                          KIcons.playFill,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _c,
              builder: (context, _) => VStack(8, [
                if (widget.title != null)
                  KText(widget.title!, b(16), color: Colors.white),
                Track(
                  _c.value,
                  height: 4,
                  bg: const Color(0x59FFFFFF),
                  slow: false,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    KText(
                      '0:${(38 * _c.value).round().toString().padLeft(2, '0')}',
                      b(12),
                      color: Colors.white,
                    ),
                    KText('0:38', b(12), color: Colors.white),
                  ],
                ),
              ]),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Small photo, title and status, with one line of facts below. The one that
/// needs attention first is green.
class StatusCard extends StatelessWidget {
  const StatusCard({
    super.key,
    required this.photo,
    required this.title,
    this.sub,
    required this.status,
    required this.tone,
    this.left,
    this.right,
    this.hot = false,
    required this.onTap,
    this.round = false,
  });

  final String photo, title, status;
  final String? sub, left, right;
  final Tone tone;
  final bool hot, round;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final green = hot && !Skeleton.of(context);
    final fg = green ? Colors.black : null;
    return KCard(
      gap: 12,
      padding: const EdgeInsets.all(12),
      color: green ? Brand.green : null,
      onTap: onTap,
      [
        Row(
          spacing: 14,
          children: [
            round
                ? Photo.round(photo, 72)
                : Photo(photo, width: 72, height: 72, radius: 24),
            Expanded(
              child: VStack(4, align: CrossAxisAlignment.start, [
                KText(title, b(16), color: fg),
                if (sub != null)
                  KText(sub!, r(14), color: fg ?? context.k.muted),
                green
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEFFE5),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: KText(status, b(12), color: Brand.forest),
                      )
                    : StatusBadge(status, tone),
              ]),
            ),
            KIcon(KIcons.chevronRight, size: 20, color: fg),
          ],
        ),
        if (left != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Expanded(
                  child: KText(left!, r(14), color: fg ?? context.k.muted),
                ),
                if (right != null) KText(right!, b(14), color: fg),
              ],
            ),
          ),
      ],
    );
  }
}

/// Month where one day can be chosen. Days that have passed are off.
class Calendar extends StatefulWidget {
  const Calendar(this.value, this.onChanged, {super.key});

  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  State<Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<Calendar> {
  late DateTime _month = DateTime(widget.value.year, widget.value.month);

  void _move(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month);
    final blanks = _month.weekday - 1;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    Widget cell(int i) {
      final n = i - blanks + 1;
      if (n < 1 || n > days) return const SizedBox(height: 42);
      final d = DateTime(_month.year, _month.month, n);
      final on = d == DateUtils.dateOnly(widget.value);
      final past = !d.isAfter(now);
      return Tap(
        label: longDay(d),
        selected: on,
        onTap: past ? null : () => widget.onChanged(d),
        child: SizedBox(
          height: 42,
          child: Center(
            child: Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? Brand.green : null,
              ),
              child: KText(
                '$n',
                on ? b(14) : r(14),
                color: on
                    ? Colors.black
                    : past
                    ? context.k.quietStrong
                    : null,
              ),
            ),
          ),
        ),
      );
    }

    return VStack(12, [
      Row(
        children: [
          Expanded(child: KText(monthName(_month), b(20))),
          KText(shortDay(widget.value), b(15), color: context.k.tintText),
        ],
      ),
      GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -100) _move(1);
          if (v > 100 && _month.isAfter(first)) _move(-1);
        },
        child: KCard(gap: 4, padding: const EdgeInsets.all(14), [
          Row(
            children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: SizedBox(
                    height: 32,
                    child: Center(
                      child: KText(d, r(14), color: context.k.muted),
                    ),
                  ),
                ),
            ],
          ),
          for (var w = 0; w * 7 < blanks + days; w++)
            Row(
              children: [
                for (var i = 0; i < 7; i++) Expanded(child: cell(w * 7 + i)),
              ],
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (_month.isAfter(first))
                RoundBtn(
                  KIcons.chevronLeft,
                  () => _move(-1),
                  label: 'Month before',
                ),
              RoundBtn(
                KIcons.chevronRight,
                () => _move(1),
                label: 'Next month',
              ),
            ],
          ),
        ]),
      ),
    ]);
  }
}
