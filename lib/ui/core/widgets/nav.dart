import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/session.dart';
import '../../../domain/models/models.dart';
import '../../../domain/repositories/repositories.dart';
import '../kit.dart';
import 'glass_lens.dart';

typedef NavEntry = ({String label, KIcons icon, KIcons filled, String route});

const _home = (
  label: 'Home',
  icon: KIcons.homeSmile2,
  filled: KIcons.homeSmile2Fill,
  route: '',
);

/// The three places in the floating bar for each kind of account.
List<NavEntry> navFor(Role role) {
  final p = switch (role) {
    Role.creator => '/c',
    Role.brand => '/b',
    Role.admin => '/a',
  };
  return [
    (
      label: 'Chats',
      icon: KIcons.chatRoundDots,
      filled: KIcons.chatRoundDotsFill,
      route: '$p/chats',
    ),
    (label: _home.label, icon: _home.icon, filled: _home.filled, route: p),
    (
      label: 'Profile',
      icon: KIcons.profile,
      filled: KIcons.profileFill,
      route: role == Role.admin ? '/a/platform' : '$p/profile',
    ),
  ];
}

typedef MenuEntry = (KIcons, String, String, int Function(Counts)?);

List<MenuEntry> menuFor(Role role) => switch (role) {
  Role.creator => [
    (KIcons.homeSmile2, 'Home', '/c', null),
    (KIcons.compass2, 'Browse campaigns', '/c/campaigns', null),
    (KIcons.briefcase, 'My work', '/c/applications', (c) => c.work + c.toFix),
    (KIcons.camera, 'Create and earn', '/c/earn', null),
    (KIcons.shieldTick, 'Verification', '/c/verification', null),
    (KIcons.chartBar, 'Insights', '/c/insights', null),
    (KIcons.wallet, 'Earnings', '/c/earnings', null),
    (KIcons.moneySend, 'Withdrawals', '/c/withdrawals', null),
    (KIcons.receipt, 'Payments', '/c/payments', null),
    (KIcons.gift, 'Invite & earn', '/c/invite', null),
    (KIcons.gear, 'Settings', '/c/settings', null),
  ],
  Role.brand => [
    (KIcons.homeSmile2, 'Home', '/b', null),
    (KIcons.compass2, 'Discover creators', '/b/discover', null),
    (KIcons.briefcase, 'My campaigns', '/b/campaigns', (c) => c.work),
    (KIcons.folder, 'Deliverables', '/b/deliverables', (c) => c.toFix),
    (KIcons.users, 'Hired creators', '/b/hired', null),
    (KIcons.shieldTick, 'Verification', '/b/verification', null),
    (KIcons.chartBar, 'Analytics', '/b/analytics', null),
    (KIcons.card, 'Billing', '/b/billing', null),
    (KIcons.receipt, 'Payments', '/b/payments', null),
    (KIcons.gift, 'Invite & earn', '/b/invite', null),
    (KIcons.gear, 'Settings', '/b/settings', null),
  ],
  Role.admin => [
    (KIcons.homeSmile2, 'Overview', '/a', null),
    (KIcons.receipt, 'Earnings', '/a/earnings', null),
    (KIcons.users, 'Users', '/a/users', null),
    (KIcons.compass2, 'Discover', '/a/discover', null),
    (KIcons.shieldTick, 'Verification reviews', '/a/reviews', (c) => c.work),
    (KIcons.folder, 'Campaign reviews', '/a/campaigns', (c) => c.toFix),
    (KIcons.camera, 'Create and earn', '/a/earn', null),
    (KIcons.wallet, 'Project funds', '/a/funds', null),
    (KIcons.moneySend, 'Withdrawals', '/a/withdrawals', (c) => c.payouts),
    (KIcons.receipt, 'Transactions', '/a/transactions', null),
    (KIcons.flag, 'Reports', '/a/reports', (c) => c.reports),
    (KIcons.gift, 'Referrals', '/a/referrals', null),
    (KIcons.chartBar, 'Analytics', '/a/analytics', null),
    (KIcons.gear, 'Platform settings', '/a/platform', null),
    (KIcons.folder, 'Applications', '/a/applications', null),
    (KIcons.checklist, 'Deliverables', '/a/deliverables', null),
    (KIcons.chatRoundDots, 'Chats', '/a/chats', null),
    (KIcons.chatRoundDots, 'Contact messages', '/a/messages', null),
    (KIcons.star, 'FRIDAY', '/a/friday', null),
    (KIcons.send, 'Email centre', '/a/email', null),
    (KIcons.users, 'Social insights', '/a/insights', null),
    (KIcons.clock, 'Activity log', '/a/activity', null),
    (KIcons.userAdd, 'Invite an admin', '/a/admins', null),
    (KIcons.card, 'Payment provider', '/a/provider', null),
    (KIcons.wallet, 'Service budgets', '/a/budgets', null),
  ],
};

bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 900;

/// Keeps the menu open beside the page on tablets, desktop and web.
class RoleShell extends StatelessWidget {
  const RoleShell({super.key, required this.role, required this.child});

  final Role role;
  final Widget child;

  @override
  Widget build(BuildContext context) => !isWide(context)
      ? child
      : Row(
          children: [
            SizedBox(
              width: 300,
              child: Material(child: MenuPanel(role: role, pinned: true)),
            ),
            Expanded(child: ClipRect(child: child)),
          ],
        );
}

/// A main page with the floating glass bar.
class TabPage extends StatelessWidget {
  const TabPage({
    super.key,
    required this.role,
    required this.index,
    required this.child,
  });

  final Role role;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Stack(
      children: [
        Positioned.fill(child: child),
        if (!isWide(context))
          Positioned(
            left: 0,
            right: 0,
            bottom: 15,
            child: Center(
              child: NavBar(role: role, index: index),
            ),
          ),
      ],
    ),
  );
}

/// The floating bar. The open item grows and the one left behind closes.
class NavBar extends StatefulWidget {
  const NavBar({super.key, required this.role, required this.index});

  final Role role;
  final int index;

  @override
  State<NavBar> createState() => _NavBarState();
}

class _NavBarState extends State<NavBar>
    with SingleTickerProviderStateMixin, Glides {
  late int _from = Glide.from(bar, place);

  @override
  Object get bar => ('nav', widget.role);
  @override
  int get place => widget.index;

  @override
  void initState() {
    super.initState();
    if (_from != place) glide.forward(from: 0);
  }

  @override
  void arriveFrom(int index) {
    _from = index;
    glide.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: glide, builder: (context, _) => _bar(context));

  Widget _bar(BuildContext context) {
    final role = widget.role, index = widget.index;
    final admin = role == Role.admin;
    final t = Motion.smooth.transform(glide.value);
    final k = context.k;
    final items = navFor(role);
    final unread = context.watch<Session>().counts.chats;

    final barWidth = (MediaQuery.sizeOf(context).width - 20).clamp(0.0, 440.0);
    // Leave room for the other three 55-point controls at large text sizes.
    final labelRoom = (barWidth - 22 - 3 * 55 - 1 - 65).clamp(0.0, barWidth);

    Widget item(int i) {
      final e = items[i];
      final on = i == index;
      final open = admin && labelRoom < 26
          ? 0.0
          : (i == _from ? 1 - t : 0.0) + (on ? t : 0.0);
      return Tap(
        label: admin && i == 0 && unread > 0
            ? 'Chats, $unread unread'
            : e.label,
        selected: on,
        dim: false,
        onTap: on
            ? () {}
            : () {
                Glide.leave(bar, index, i);
                context.go(e.route);
              },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 55,
              constraints: BoxConstraints(
                minWidth: admin ? 55 + 49 * open : 55,
              ),
              padding: EdgeInsets.only(left: 14 * open, right: 18 * open),
              decoration: BoxDecoration(
                color: k.inkFill,
                borderRadius: BorderRadius.circular(70),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 7 * open,
                children: [
                  KIcon(
                    on || (admin && i == 1) ? e.filled : e.icon,
                    size: 26,
                    color: k.onInk,
                  ),
                  if (open > 0)
                    ExcludeSemantics(
                      child: ClipRect(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: open,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: admin ? labelRoom : double.infinity,
                            ),
                            child: Opacity(
                              opacity: open,
                              child: Text(
                                e.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: r(14).copyWith(color: k.onInk),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (i == 0 && unread > 0)
              Positioned(
                left: admin ? null : 37,
                right: admin ? -2 : null,
                top: -3,
                child: Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Brand.green,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: k.onInk,
                      width: 2,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                  child: admin
                      ? ExcludeSemantics(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              unread > 99 ? '99+' : '$unread',
                              style: b(11).copyWith(color: Colors.black),
                            ),
                          ),
                        )
                      : Text(
                          '$unread',
                          style: b(11).copyWith(color: Colors.black),
                        ),
                ),
              ),
          ],
        ),
      );
    }

    final controls = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        item(0),
        Row(
          spacing: 1,
          children: [
            item(1),
            if (admin)
              RoundBtn(
                KIcons.shieldTick,
                () => context.push('/a/reviews'),
                label: 'Verification reviews',
                size: 55,
                iconSize: 24,
                bg: Brand.green,
                fg: Colors.black,
              )
            else
              RoundBtn(
                KIcons.plus,
                () => context.push('${items[1].route}/create'),
                label: 'Create',
                size: 55,
                iconSize: 24,
                bg: Brand.green,
                fg: Colors.black,
              ),
          ],
        ),
        if (admin)
          RoundBtn(
            items[2].icon,
            () => context.push(items[2].route),
            label: 'Profile, platform settings',
            size: 55,
            iconSize: 26,
            bg: k.inkFill,
            fg: k.onInk,
          )
        else
          item(2),
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: barWidth),
      child: admin
          ? GlassLens(
              radius: 90,
              frost: 18,
              child: Container(
                height: 90,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                color: const Color(0x1AFFFFFF),
                child: controls,
              ),
            )
          : Glass(
              radius: 45,
              height: 90,
              blur: 18,
              color: k.glassBar.withValues(alpha: k.glassBar.a * .45),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: controls,
            ),
    );
  }
}

/// Dark green menu: a full page on phones, a side panel on wide screens.
class MenuPanel extends StatelessWidget {
  const MenuPanel({super.key, required this.role, this.pinned = false});

  final Role role;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    void open(String route) {
      final home = navFor(role)[1].route;
      if (pinned || route == home) return context.go(route);
      context.pop();
      context.push(route);
    }

    // The numbers on the menu come with the name, so both are fresh.
    final me = context.read<ProfileRepository>().ownerProfile(role);
    final here = pinned ? GoRouterState.of(context).uri.path : '';
    final menu = ColoredBox(
      color: Brand.forest,
      child: UnderTitle(
        color: Brand.forest,
        bar: SizedBox(
          height: Room.round,
          child: Row(
            children: [
              const Wordmark(height: 30, color: Colors.white),
              const Spacer(),
              if (!pinned)
                // A small circle that is still easy to hit.
                Tap(
                  label: 'Close',
                  dim: false,
                  onTap: () => context.pop(),
                  child: const SizedBox.square(
                    dimension: Room.round,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: RoundBtn(
                        KIcons.x,
                        null,
                        label: 'Close',
                        size: 36,
                        iconSize: 21,
                        glass: true,
                        bg: Color(0x99FFFFFF),
                        fg: Colors.black,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        list: ListView(
          padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset(context)),
          children: [
            Tap(
              label: 'My profile',
              onTap: () => role == Role.admin
                  ? open('/a/settings')
                  : context.go(navFor(role)[2].route),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0x1AFFFFFF),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Row(
                  spacing: 14,
                  children: [
                    Photo.round(me.photo, 56),
                    Expanded(
                      child: TitleSub(
                        me.name,
                        role == Role.admin
                            ? (isSample(context) ? 'Owner' : 'Admin')
                            : me.handle,
                        color: Colors.white,
                        subColor: Brand.green,
                        verified: role == Role.admin || me.verified,
                      ),
                    ),
                    const KIcon(
                      KIcons.chevronRight,
                      size: 20,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
            const Gap(16),
            for (final (icon, name, route, count) in menuFor(role))
              _item(
                icon,
                name,
                () => open(route),
                count: count?.call(session.counts) ?? 0,
                on: here == route,
              ),
            const Gap(16),
            _item(KIcons.logout, 'Log out', () => logOut(context)),
          ],
        ),
      ),
    );
    return pinned ? menu : LightStatusBar(child: menu);
  }

  Widget _item(
    KIcons icon,
    String name,
    VoidCallback run, {
    int count = 0,
    bool on = false,
  }) => Tap(
    label: count > 0 ? '$name, $count' : name,
    selected: on,
    onTap: run,
    child: Container(
      height: 44,
      padding: EdgeInsets.symmetric(horizontal: pinned ? 12 : 0),
      decoration: BoxDecoration(
        color: on ? const Color(0x1AFFFFFF) : null,
        borderRadius: BorderRadius.circular(22),
      ),
      child: ExcludeSemantics(
        child: Row(
          spacing: 14,
          children: [
            KIcon(icon, size: 24, color: on ? Brand.green : Colors.white),
            Expanded(child: KText(name, m(18), color: Colors.white, max: 1)),
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Brand.green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: KText('$count', b(12), color: Colors.black),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Menu, wordmark, bell and search on the main pages.
class HomeBar extends StatelessWidget {
  const HomeBar(this.role, {super.key});

  static const _size = Room.round, _icon = 28.0;

  final Role role;

  @override
  Widget build(BuildContext context) {
    final base = navFor(role)[1].route;
    final notices = context.watch<Session>().counts.notices;
    return Skeleton(
      active: false,
      child: SizedBox(
        height: _size,
        child: Row(
          children: [
            if (!isWide(context))
              RoundBtn(
                KIcons.menu4,
                () => context.push('$base/menu'),
                label: 'Menu',
                size: _size,
                iconSize: _icon,
                glass: true,
              ),
            const Spacer(),
            Tap(
              label: 'Notifications, $notices new',
              onTap: () => context.push('$base/notifications'),
              child: Glass(
                lens: true,
                radius: _size / 2,
                height: _size,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    const KIcon(KIcons.bell, size: _icon),
                    if (notices > 0) ...[
                      KText('$notices', m(16)),
                      const Gap(0),
                    ],
                  ],
                ),
              ),
            ),
            const Gap(6),
            RoundBtn(
              KIcons.search,
              () => context.push('$base/search'),
              label: 'Search',
              size: _size,
              iconSize: _icon,
              glass: true,
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> logOut(BuildContext context) async {
  final yes = await confirm(
    context,
    title: 'Log out?',
    sub: 'You can log in again any time.',
    action: 'Log out',
    quiet: true,
  );
  if (!yes || !context.mounted) return;
  LoadPage.forget(context.read<DataChanges>());
  await context.read<Session>().signOut();
}
