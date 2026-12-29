import 'dart:async';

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
      blank: KIcons.briefcase,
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
          KText(campaign.title, h(28), color: Colors.white, max: 2),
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
            Photo(
              campaign.photo,
              width: 56,
              height: 56,
              radius: 18,
              blank: KIcons.briefcase,
            ),
            Expanded(
              child: TitleSub(
                campaign.title,
                sub ?? '${campaign.brand.name} · ${campaign.dueText}',
                brief: true,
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
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => PlayerControls(
          title: widget.title,
          playing: _c.isAnimating,
          now: 38 * _c.value,
          length: 38,
          onToggle: _toggle,
          onSeek: (part) => setState(() {
            final going = _c.isAnimating;
            _c.value = part;
            if (going) _c.repeat();
          }),
        ),
      ),
    ),
  );
}

/// What stands on a video: the way back at the top right, always, and play or
/// pause with the progress below. Those hide while it plays. A tap brings them
/// back for a moment.
class PlayerControls extends StatefulWidget {
  const PlayerControls({
    super.key,
    required this.playing,
    required this.now,
    required this.length,
    required this.onToggle,
    required this.onSeek,
    this.title,
    this.shown = true,
  });

  final String? title;
  final bool playing;

  /// Off while there is no video yet. Then only the way back is there.
  final bool shown;

  /// In seconds.
  final double now, length;
  final VoidCallback onToggle;

  /// Gets the part of the video to go to, from 0 to 1.
  final ValueChanged<double> onSeek;

  /// How long the controls stay after the last touch.
  static const stay = Duration(milliseconds: 2500);

  @override
  State<PlayerControls> createState() => _PlayerControlsState();
}

class _PlayerControlsState extends State<PlayerControls> {
  Timer? _leave;

  /// Whether a touch brought the controls. A video that waits to be started
  /// begins with them.
  late bool _called = !widget.playing && widget.shown;

  @override
  void didUpdateWidget(PlayerControls old) {
    super.didUpdateWidget(old);
    // A paused video keeps them until the next touch.
    if (old.playing != widget.playing && _called) _stay();
  }

  void _stay() {
    _leave?.cancel();
    if (widget.playing) _leave = Timer(PlayerControls.stay, _hide);
  }

  @override
  void dispose() {
    _leave?.cancel();
    super.dispose();
  }

  void _call() {
    _stay();
    if (!_called) setState(() => _called = true);
  }

  void _hide() {
    _leave?.cancel();
    if (mounted && _called) setState(() => _called = false);
  }

  void _toggle() {
    _call();
    widget.onToggle();
  }

  void _go(double part) {
    _call();
    widget.onSeek(part.clamp(0, 1).toDouble());
  }

  static String _time(double seconds) {
    final s = seconds.floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    // A screen reader needs something to find.
    final seen = _called || MediaQuery.accessibleNavigationOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.shown)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _called ? _hide : _call,
          ),
        // Taken away when unseen, so that nothing is drawn over the video.
        AnimatedSwitcher(
          duration: Motion.of(context, Motion.quick),
          layoutBuilder: (now, before) =>
              Stack(fit: StackFit.expand, children: [...before, ?now]),
          child: seen && widget.shown
              ? _controls(context)
              : const SizedBox.shrink(key: ValueKey('none')),
        ),
        // Always there. Without the blur of our glass, which would have to be
        // worked out again for every frame of the video.
        Positioned(
          top: topInset(context),
          right: 20,
          child: Tap(
            label: 'Close',
            onTap: () => Navigator.pop(context),
            child: Container(
              width: Room.round,
              height: Room.round,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x66000000),
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: const KIcon(KIcons.x, size: 26, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _controls(BuildContext context) => Stack(
    key: const ValueKey('controls'),
    fit: StackFit.expand,
    children: [
      const Align(
        alignment: Alignment.bottomCenter,
        child: IgnorePointer(
          child: SizedBox(
            height: 200,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x99000000)],
                ),
              ),
            ),
          ),
        ),
      ),
      Center(
        child: Tap(
          onTap: _toggle,
          label: widget.playing ? 'Pause' : 'Play',
          child: Glass.photo(
            radius: 40,
            width: 80,
            height: 80,
            child: Center(
              child: widget.playing
                  ? const _PauseBars()
                  : const KIcon(KIcons.playFill, size: 32, color: Colors.white),
            ),
          ),
        ),
      ),
      Positioned(
        left: 20,
        right: 20,
        bottom: bottomInset(context),
        child: VStack(0, [
          if (widget.title case final t? when t.isNotEmpty)
            IgnorePointer(child: KText(t, b(16), color: Colors.white)),
          LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _go(d.localPosition.dx / box.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _go(d.localPosition.dx / box.maxWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Track(
                  widget.length > 0
                      ? (widget.now / widget.length).clamp(0, 1).toDouble()
                      : 0,
                  height: 4,
                  bg: const Color(0x59FFFFFF),
                  slow: false,
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                KText(_time(widget.now), b(12), color: Colors.white),
                KText(_time(widget.length), b(12), color: Colors.white),
              ],
            ),
          ),
        ]),
      ),
    ],
  );
}

class _PauseBars extends StatelessWidget {
  const _PauseBars();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 7,
    children: [
      for (var i = 0; i < 2; i++)
        Container(
          width: 7,
          height: 26,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(2.5),
          ),
        ),
    ],
  );
}

/// A card with a square photo that reaches from its top to its bottom, and
/// the status on the photo.
class SideCard extends StatelessWidget {
  const SideCard({
    super.key,
    required this.photo,
    this.badge,
    this.mark,
    required this.top,
    this.bottom = const [],
    required this.onTap,
    this.person = false,
  });

  /// The photo is of someone, not of a campaign.
  final bool person;

  final String photo;
  final Widget? badge;

  /// A small icon in the top right corner, instead of a badge.
  final Widget? mark;
  final List<Widget> top, bottom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Larger letters need a larger card. The photo stays square.
    final side = MediaQuery.textScalerOf(context)
        .scale(152)
        .clamp(152.0, 230.0);
    return Tap(
      onTap: onTap,
      child: Container(
        height: side,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.k.card,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: [
            Photo(
              photo,
              blank: person ? KIcons.profile : KIcons.briefcase,
              width: side,
              height: side,
              padding: const EdgeInsets.all(10),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: badge == null
                    ? null
                    : FittedBox(fit: BoxFit.scaleDown, child: badge),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: bottom.isEmpty
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    if (mark case final mark?)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          Expanded(child: VStack(2, top)),
                          mark,
                        ],
                      )
                    else
                      VStack(2, top),
                    if (bottom.isNotEmpty) VStack(2, bottom),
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

/// How many of the steps of a project are done.
class StepBars extends StatelessWidget {
  const StepBars(this.done, {super.key, this.waiting = false});

  final int done;

  /// The next step needs a change first.
  final bool waiting;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step $done of 4',
    child: Row(
      spacing: 4,
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: i < done
                    ? Brand.green
                    : i == done && waiting
                    ? const Color(0xFFFFD666)
                    : context.k.page,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    ),
  );
}

/// How many of the places are taken.
class PlacesBar extends StatelessWidget {
  const PlacesBar(this.taken, this.places, {super.key});

  final int taken, places;

  @override
  Widget build(BuildContext context) => Container(
    height: 6,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: context.k.page,
      borderRadius: BorderRadius.circular(3),
    ),
    child: FractionallySizedBox(
      widthFactor: places == 0 ? 0 : (taken / places).clamp(0, 1).toDouble(),
      child: Container(
        height: 6,
        decoration: BoxDecoration(
          color: Brand.green,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    ),
  );
}

/// The green tick of something that is approved.
class DoneMark extends StatelessWidget {
  const DoneMark(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: const IconDot(
      KIcons.check,
      size: 26,
      iconSize: 14,
      bg: Brand.green,
      fg: Colors.black,
    ),
  );
}

/// The bin in the corner of a draft's card.
class DeleteMark extends StatelessWidget {
  const DeleteMark(this.onTap, {super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    label: 'Delete draft',
    onTap: onTap,
    child: SizedBox(
      width: 44,
      height: 44,
      child: Align(
        alignment: Alignment.topRight,
        child: KIcon(KIcons.trash2, size: 22, color: context.k.muted),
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
                : Photo(
                    photo,
                    width: 72,
                    height: 72,
                    radius: 24,
                    blank: KIcons.briefcase,
                  ),
            Expanded(
              child: VStack(4, align: CrossAxisAlignment.start, [
                KText(title, b(16), color: fg, max: 1),
                if (sub != null)
                  KText(sub!, r(14), color: fg ?? context.k.muted, max: 1),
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
