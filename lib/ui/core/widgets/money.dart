import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../theme/icons.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import 'basics.dart';
import 'controls.dart';
import 'pages.dart';

/// "TSH" in a lighter shade, then the amount. Amounts are always whole shillings.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.value, {
    super.key,
    this.size = 46,
    this.color,
    this.hidden = false,
  });

  final int value;
  final double size;
  final Color? color;
  final bool hidden;

  static String group(int v) => v.abs().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white;
    return Semantics(
      label: hidden ? 'Balance hidden' : 'TSH ${group(value)}',
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Skeleton.of(context)
              ? KText('TSH ${group(value)}', amount(size), color: c)
              : AnimatedSwitcher(
                  duration: Motion.of(context, Motion.quick),
                  // The old number is gone before the new one is readable.
                  reverseDuration: Motion.of(
                    context,
                    const Duration(milliseconds: 60),
                  ),
                  switchInCurve: Motion.smooth,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, .35),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: Text.rich(
                    key: ValueKey(hidden ? null : value),
                    TextSpan(
                      style: amount(size).copyWith(color: c),
                      children: [
                        TextSpan(
                          text: 'TSH ',
                          style: TextStyle(color: c.withValues(alpha: .55)),
                        ),
                        TextSpan(text: hidden ? '••••••' : group(value)),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Green page with a money summary on top and a sheet of details below it.
class MoneyPage extends StatelessWidget {
  const MoneyPage({
    super.key,
    required this.title,
    required this.wallet,
    required this.sheet,
    this.action,
    this.close = false,
    this.footer = const [],
    this.onRefresh,
  });

  final String title;
  final List<Widget> wallet, sheet, footer;
  final Widget? action;
  final bool close;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final page = LayoutBuilder(
      builder: (context, box) => CustomScrollView(
        physics: onRefresh == null
            ? null
            : const AlwaysScrollableScrollPhysics(parent: TopBounce()),
        slivers: [
          if (onRefresh != null) PullRefresh(onRefresh!, color: Colors.white),
          SliverToBoxAdapter(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
                      child: Column(
                        spacing: 18,
                        children: [
                          for (final (i, w) in wallet.indexed)
                            OnDark(
                              child: Reveal(index: i, child: w),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Container(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          12,
                          20,
                          footer.isEmpty ? bottomInset(context) : 12,
                        ),
                        decoration: BoxDecoration(
                          color: k.sheet,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 44,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: k.quietStrong,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                            for (final (i, w) in sheet.indexed) ...[
                              const Gap(16),
                              Reveal(index: i + 2, child: w),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    // The green right under the title. The buttons below take about 116.
    final tall = MediaQuery.sizeOf(context).height - (footer.isEmpty ? 0 : 116);
    final edge = Color.lerp(
      Brand.money.colors[0],
      Brand.money.colors[1],
      ((topInset(context) + 44) / (tall * Brand.money.stops![1])).clamp(0, 1),
    )!;
    return LightStatusBar(
      backdrop: const BoxDecoration(gradient: Brand.money),
      child: Scaffold(
        backgroundColor: k.sheet,
        body: Column(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: Brand.money),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: kContentWidth),
                    child: Column(
                      children: [
                        // The title stays while the page moves under it.
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            topInset(context),
                            20,
                            0,
                          ),
                          child: TopBar(
                            title,
                            close: close,
                            action: action,
                            onDark: true,
                          ),
                        ),
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              page,
                              SoftEdge(edge, 16),
                              if (footer.isNotEmpty)
                                SoftEdge(k.sheet, 12, bottom: true),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Stays in reach however long the sheet is.
            if (footer.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kContentWidth),
                child: Footer(footer),
              ),
          ],
        ),
      ),
    );
  }
}

/// Label, big amount and an optional green note under it.
class BalanceBlock extends StatelessWidget {
  const BalanceBlock(
    this.label,
    this.value, {
    super.key,
    this.note,
    this.size = 46,
    this.hidden = false,
    this.onToggle,
  });

  final String label;
  final int value;
  final String? note;
  final double size;
  final bool hidden;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      Tap(
        onTap: onToggle,
        label: hidden ? 'Show balance' : 'Hide balance',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            KText(label, r(14), color: const Color(0xB3FFFFFF)),
            if (onToggle != null)
              const KIcon(KIcons.eye, size: 16, color: Colors.white),
          ],
        ),
      ),
      MoneyText(value, size: size, hidden: hidden),
      if (note != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0x298FF466),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              const KIcon(KIcons.arrowDownLeft, size: 14, color: Brand.green),
              KText(note!, b(12), color: Brand.green),
            ],
          ),
        ),
    ],
  );
}

/// Round shortcuts under a balance.
class QuickActions extends StatelessWidget {
  const QuickActions(this.items, {super.key});

  final List<(KIcons, String, VoidCallback)> items;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, x) in items.indexed)
        Expanded(
          child: Tap(
            onTap: x.$3,
            label: x.$2,
            child: ExcludeSemantics(
              child: Column(
                spacing: 8,
                children: [
                  IconDot(
                    x.$1,
                    size: 58,
                    bg: i == 0 ? Brand.green : const Color(0x24FFFFFF),
                    fg: i == 0 ? Colors.black : Colors.white,
                  ),
                  KText(x.$2, m(12), color: Colors.white),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// Small glass box with an amount on the green background.
class WalletTile extends StatelessWidget {
  const WalletTile(this.icon, this.value, this.label, {super.key, this.onTap});

  final KIcons icon;
  final String value, label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Tap(
      onTap: onTap,
      label: '$label, $value',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Skeleton.of(context) ? null : const Color(0x1AFFFFFF),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          spacing: 10,
          children: [
            IconDot(
              icon,
              size: 34,
              iconSize: 18,
              bg: const Color(0x24FFFFFF),
              fg: Colors.white,
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: TitleSub(
                  value,
                  label,
                  size: 14,
                  subSize: 12,
                  color: Colors.white,
                  subColor: const Color(0x99FFFFFF),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "From" and "To" boxes joined by a green arrow.
class FromTo extends StatelessWidget {
  const FromTo({super.key, required this.from, required this.to});

  final Widget from, to;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      VStack(6, [from, to]),
      const IconDot(
        KIcons.arrowDown,
        size: 34,
        iconSize: 18,
        bg: Brand.green,
        fg: Colors.black,
      ),
    ],
  );
}

class Party extends StatelessWidget {
  const Party(
    this.icon,
    this.label,
    this.name, {
    super.key,
    this.trailing,
    this.photo,
  });

  final KIcons icon;
  final String label, name;
  final String? photo;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    height: 68,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: Skeleton.of(context) ? null : const Color(0x1AFFFFFF),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Row(
      spacing: 12,
      children: [
        photo != null
            ? Photo.round(photo!, 42)
            : IconDot(
                icon,
                size: 42,
                iconSize: 20,
                bg: const Color(0x24FFFFFF),
                fg: Colors.white,
              ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 1,
            children: [
              KText(label, r(12), color: const Color(0x99FFFFFF)),
              KText(name, b(15), color: Colors.white, max: 1),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// An amount to type, shaped like [Party] for pages with a light background.
class AmountParty extends StatelessWidget {
  const AmountParty(
    this.label,
    this.hint, {
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final String label, hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final style = b(17).copyWith(color: k.ink);
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: k.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: k.line),
      ),
      child: Row(
        spacing: 12,
        children: [
          IconDot(KIcons.wallet, size: 42, iconSize: 20, bg: k.quiet),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                ExcludeSemantics(child: KText(label, r(12), color: k.muted)),
                Semantics(
                  label: '$label, $hint in TSH',
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                    ],
                    style: style,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      prefixText: 'TSH ',
                      prefixStyle: style,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ExcludeSemantics(child: KText(hint, r(14), color: k.muted)),
        ],
      ),
    );
  }
}

/// Photo or icon with a small arrow showing money in or out.
class MoneyIcon extends StatelessWidget {
  const MoneyIcon({
    super.key,
    this.photo,
    this.icon = KIcons.mobile,
    this.incoming,
    this.failed = false,
  });

  final String? photo;
  final KIcons icon;
  final bool? incoming;
  final bool failed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 46,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        photo != null ? Photo.round(photo!, 46) : IconDot(icon, iconSize: 22),
        if (incoming != null && !Skeleton.of(context))
          Positioned(
            right: -3,
            bottom: -2,
            child: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: failed
                    ? context.k.quiet
                    : incoming!
                    ? Brand.green
                    : context.k.inkFill,
                border: Border.all(color: context.k.card, width: 2),
              ),
              child: KIcon(
                failed
                    ? KIcons.x
                    : incoming!
                    ? KIcons.arrowDownLeft
                    : KIcons.arrowUpRight,
                size: 11,
                color: failed
                    ? context.k.ink
                    : incoming!
                    ? Colors.black
                    : context.k.onInk,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Green result page: ringed icon, amount, ticket and buttons.
class MoneyResult extends StatelessWidget {
  const MoneyResult({
    super.key,
    this.icon = KIcons.check,
    this.mark,
    this.statusLine,
    this.good = true,
    this.value,
    this.title,
    required this.sub,
    this.ticketLabel,
    this.ticketTitle,
    this.rows = const [],
    this.chip,
    this.onClose,
    required this.buttons,
  });

  /// Shows an X on the top right.
  final VoidCallback? onClose;

  final KIcons icon;
  final bool good;
  final Widget? mark, statusLine;
  final int? value;
  final String? title, ticketLabel, ticketTitle;
  final String sub;
  final List<(String, String)> rows;
  final Widget? chip;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    return LightStatusBar(
      backdrop: const BoxDecoration(gradient: Brand.money),
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: Brand.money),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kContentWidth),
              child: Stack(
                children: [
                  Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            topInset(context) + 17,
                            20,
                            12,
                          ),
                          child: Column(
                            spacing: 22,
                            children: [
                              mark ?? RingMark(icon, good: good),
                              Column(
                                spacing: 8,
                                children: [
                                  if (value != null)
                                    MoneyText(value!, size: 32),
                                  if (title != null)
                                    KText(
                                      title!,
                                      h(32),
                                      color: Colors.white,
                                      align: TextAlign.center,
                                    ),
                                  KText(
                                    sub,
                                    r(15),
                                    color: const Color(0xB3FFFFFF),
                                    align: TextAlign.center,
                                  ),
                                  ?statusLine,
                                ],
                              ),
                              ?chip,
                              if (ticketTitle != null)
                                _Ticket(ticketLabel!, ticketTitle!, rows)
                              else if (rows.isNotEmpty)
                                KCard(color: const Color(0x1AFFFFFF), [
                                  for (final (a, v) in rows)
                                    Fact(a, v, onDark: true),
                                ]),
                            ],
                          ),
                        ),
                      ),
                      Footer(buttons),
                    ],
                  ),
                  if (onClose != null)
                    Positioned(
                      top: topInset(context),
                      right: 20,
                      child: RoundBtn(
                        KIcons.x,
                        onClose!,
                        label: 'Close',
                        bg: Brand.glassOnDark,
                        fg: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket(this.label, this.title, this.rows);

  final String label, title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _Notch(),
    child: Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
      child: Column(
        children: [
          SizedBox(
            height: 54,
            child: Column(
              spacing: 5,
              children: [
                KText(label, r(13), color: Brand.paperMuted),
                KText(title, m(24), color: Colors.black, max: 1),
              ],
            ),
          ),
          const Gap(26),
          Row(
            spacing: 6,
            children: [
              for (var i = 0; i < 26; i++)
                Expanded(
                  child: Container(height: 2, color: const Color(0xFFDDDDDD)),
                ),
            ],
          ),
          const Gap(26),
          for (final (i, (a, v)) in rows.indexed) ...[
            if (i > 0) const Gap(14),
            Row(
              spacing: 12,
              children: [
                KText(a, r(15), color: Brand.paperMuted),
                Expanded(
                  child: KText(
                    v,
                    b(15),
                    color: Colors.black,
                    align: TextAlign.end,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

class _Notch extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path.combine(
    PathOperation.difference,
    Path()..addRRect(
      RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(32)),
    ),
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(0, 105), radius: 12))
      ..addOval(Rect.fromCircle(center: Offset(s.width, 105), radius: 12)),
  );

  @override
  bool shouldReclip(_Notch old) => false;
}

/// Icon inside three soft rings.
class RingMark extends StatelessWidget {
  const RingMark(this.icon, {super.key, this.good = true});

  final KIcons icon;
  final bool good;

  @override
  Widget build(BuildContext context) {
    Widget ring(double s, double a, Widget c) => Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: (good ? Brand.green : Colors.white).withValues(alpha: a),
      ),
      child: c,
    );
    return Burst(
      on: good,
      child: Pop(
        good: good,
        child: ring(
          132,
          good ? .14 : .08,
          Pop(
            wait: .12,
            child: ring(
              104,
              good ? .28 : .12,
              Pop(
                wait: .24,
                child: ring(
                  76,
                  good ? 1 : .9,
                  KIcon(icon, size: 34, color: Colors.black),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark green card with a ringed icon, used at the top of security pages.
class MarkHero extends StatelessWidget {
  const MarkHero(this.icon, this.title, this.sub, {super.key});

  final KIcons icon;
  final String title, sub;

  @override
  Widget build(BuildContext context) => KCard(
    radius: 36,
    gradient: Brand.money,
    padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
    [
      Center(child: RingMark(icon)),
      Center(
        child: KText(
          title,
          h(32),
          color: Colors.white,
          align: TextAlign.center,
        ),
      ),
      Center(
        child: KText(
          sub,
          r(15),
          color: const Color(0xB3FFFFFF),
          align: TextAlign.center,
        ),
      ),
    ],
  );
}

/// Time remaining on the request, independent of animation and reduced motion.
class PaymentTimeLeft extends StatelessWidget {
  const PaymentTimeLeft(this.seconds, {super.key});
  final int seconds;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0x1FFFFFFF),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        const KIcon(KIcons.clock, size: 16, color: Brand.green),
        KText(
          '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} left',
          b(13),
          color: Colors.white,
        ),
      ],
    ),
  );
}
