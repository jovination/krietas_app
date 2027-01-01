import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/public_website.dart';
import '../../../../data/services/sample_admin.dart';
import '../../../../data/services/sample_admin_numbers.dart';
import '../../../../domain/models/admin.dart';
import '../../../../domain/models/admin_numbers.dart';
import '../../../../domain/models/admin_page.dart';
import '../../../../domain/models/brand.dart';
import '../../../../domain/models/earn.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/admin_repository.dart';
import '../../../core/kit.dart';
import '../../account/views/verification_views.dart';
import '../../brand/views/manage_views.dart';
import '../../earn/views/earn_campaign_views.dart';
import '../../earn/widgets/earn_parts.dart';
import '../../money/views/money_views.dart';
import '../view_models/pages.dart';
import 'admin_kit.dart';
import 'admin_numbers_views.dart';

AdminRepository _repo(BuildContext c) => c.read<AdminRepository>();

/// What is left after a decision. Null when it didn't load: the decision counts.
Future<AdminWaiting?> _stillWaiting(BuildContext context) async {
  try {
    return await _repo(context).waiting();
  } on Exception {
    return null;
  }
}

typedef _Board = ({AdminWaiting waiting, PlatformNumbers numbers});

class AdminHomeView extends StatelessWidget {
  const AdminHomeView({super.key});

  Future<_Board> Function() _load(AdminRepository repo) => () async {
    final waiting = repo.waiting(), numbers = repo.numbers();
    await Future.wait<Object>([waiting, numbers]);
    return (waiting: await waiting, numbers: await numbers);
  };

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.admin,
    index: 1,
    child: LoadPage<_Board>(
      keep: true,
      load: _load(_repo(context)),
      placeholder: (
        waiting: SampleNumbers.waiting,
        numbers: SampleNumbers.platform,
      ),
      builder: (context, v, loader) {
        final (waiting: w, numbers: n) = v;
        final rows = [
          if (w.checks > 0)
            (
              KIcons.shieldTick,
              'Verifications',
              w.checks == 1 ? '1 person waiting' : '${w.checks} people waiting',
              '/a/reviews',
            ),
          if (w.campaigns > 0)
            (
              KIcons.folder,
              'Campaigns',
              '${w.campaigns} to approve, creators are waiting',
              '/a/campaigns',
            ),
          if (earnWaiting(w.earnCampaigns, w.earnVideos) case final waiting?)
            (KIcons.camera, 'Create and earn', waiting, '/a/earn'),
          if (w.funds > 0)
            (
              KIcons.wallet,
              'Project funds',
              '${w.funds} to release · ${tsh(w.fundsAmount)}',
              '/a/funds',
            ),
          if (w.payouts > 0)
            (
              KIcons.moneySend,
              'Withdrawals',
              '${w.payouts} to approve · ${tsh(w.payoutsAmount)}',
              '/a/withdrawals',
            ),
          if (w.reports > 0)
            (KIcons.flag, 'Reports', '${w.reports} open', '/a/reports'),
        ];
        return KPage(
          glow: true,
          bottomSpace: Room.bar,
          top: const HomeBar(Role.admin),
          onRefresh: loader.load,
          children: [
            Semantics(header: true, child: KText('Overview', h(32))),
            KCard(
              gradient: Brand.money,
              gap: 14,
              onTap: () => context.push('/a/earnings'),
              [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          KText(
                            'Platform earnings',
                            r(14),
                            color: const Color(0xE6FFFFFF),
                          ),
                          if (n.earned.isEmpty)
                            KText(
                              'Couldn’t load. Pull down to try again.',
                              r(14),
                              color: Colors.white,
                            )
                          else
                            ShortMoney(n.earned.last.$2, currencyOpacity: .8),
                        ],
                      ),
                    ),
                    const GoDot(),
                  ],
                ),
                if (n.earned.isNotEmpty)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 8,
                    children: [
                      for (final (i, (label, _)) in n.earned.indexed)
                        Expanded(
                          child: Column(
                            spacing: 6,
                            children: [
                              Container(
                                height: math.max(
                                  6,
                                  barHeights(n.earned)[i] * 54,
                                ),
                                decoration: BoxDecoration(
                                  color: Skeleton.of(context)
                                      ? context.k.quiet
                                      : i == n.earned.length - 1
                                      ? Brand.green
                                      : const Color(0x808FF466),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              KText(
                                label,
                                i == n.earned.length - 1 ? b(12) : r(12),
                                color: i == n.earned.length - 1
                                    ? Colors.white
                                    : const Color(0xCCFFFFFF),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            KCard(title: 'Needs you', [
              if (rows.isEmpty)
                KText(
                  'You’re up to date. New work shows here.',
                  r(14),
                  color: context.k.muted,
                ),
              for (final (icon, title, sub, to) in rows)
                Tap(
                  label: '$title, $sub',
                  onTap: () =>
                      to == '/a/reviews' ? context.go(to) : context.push(to),
                  child: Row(
                    spacing: 14,
                    children: [
                      IconDot(icon, iconSize: 22),
                      Expanded(child: TitleSub(title, sub, subSize: 13)),
                      if (to == '/a/reviews') Faces(w.checkFaces),
                      const KIcon(KIcons.chevronRight, size: 20),
                    ],
                  ),
                ),
            ]),
            KCard(
              color: Brand.green,
              gap: 6,
              onTap: () => context.push('/a/funds'),
              [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          KText(
                            'Held for projects',
                            m(14),
                            color: Colors.black,
                          ),
                          ShortMoney(n.held, size: 40, color: Colors.black),
                        ],
                      ),
                    ),
                    const GoDot(dark: true),
                  ],
                ),
                if (n.heldAt.length > 1)
                  CurveChart(
                    [
                      for (final (i, (month, _)) in n.heldAt.indexed)
                        (month, barHeights(n.heldAt)[i] * .9),
                    ],
                    short(n.heldAt.last.$2),
                    height: 90,
                    labels: false,
                  ),
              ],
            ),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: KCard(
                    radius: 30,
                    gap: 10,
                    onTap: () => context.push('/a/users'),
                    [
                      SizedBox(
                        height: 40,
                        child: Row(
                          children: [
                            Expanded(
                              child: KText(
                                'Users',
                                m(14),
                                color: context.k.muted,
                              ),
                            ),
                            Faces(n.faces),
                          ],
                        ),
                      ),
                      KText(groupDigits(n.users), h(32)),
                    ],
                  ),
                ),
                Expanded(
                  child: KCard(
                    radius: 30,
                    gap: 10,
                    onTap: () => context.push('/a/campaigns'),
                    [
                      SizedBox(
                        height: 40,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: KText(
                            'Open campaigns',
                            m(14),
                            color: context.k.muted,
                          ),
                        ),
                      ),
                      KText('${n.openCampaigns}', h(32)),
                    ],
                  ),
                ),
              ],
            ),
            if (n.joined.any((x) => x.$2 > 0))
              KCard(gap: 16, onTap: () => context.push('/a/users'), [
                Row(
                  children: [
                    Expanded(child: KText('New people', b(18))),
                    KText(
                      '${groupDigits(n.joined.last.$2)} this month',
                      r(13),
                      color: context.k.muted,
                    ),
                  ],
                ),
                _MonthBars(n.joined),
              ]),
            if (n.payments case (:final done, :final pending, :final failed)
                when done + pending + failed > 0)
              KCard(
                title: 'Payments',
                gap: 16,
                onTap: () => context.push('/a/transactions'),
                [
                  Row(
                    spacing: 4,
                    children: [
                      for (final (count, color) in [
                        (done, Brand.green),
                        (pending, const Color(0xFFFFD666)),
                        (failed, const Color(0xFFD0CDCD)),
                      ])
                        if (count > 0)
                          Expanded(
                            flex: count,
                            child: Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: Skeleton.of(context)
                                    ? Skeleton.tone(context)
                                    : color,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                    ],
                  ),
                  Row(
                    children: [
                      for (final (count, label) in [
                        (done, 'Completed'),
                        (pending, 'Pending'),
                        (failed, 'Failed'),
                      ])
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              KText(groupDigits(count), b(22)),
                              KText(label, r(13), color: context.k.muted),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            Row(
              spacing: 10,
              children: [
                for (final (label, value, to) in [
                  ('Work to check', '${n.toCheck}', '/a/deliverables'),
                  ('Accepted proposals', '${n.accepted}%', '/a/applications'),
                ])
                  Expanded(
                    child: KCard(
                      radius: 30,
                      gap: 10,
                      onTap: () => context.push(to),
                      [
                        KText(label, m(14), color: context.k.muted, max: 1),
                        KText(value, h(32)),
                      ],
                    ),
                  ),
              ],
            ),
            KCard(
              gradient: Brand.money,
              onTap: () => context.push('/a/transactions'),
              [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          KText(
                            'Paid to creators',
                            r(14),
                            color: const Color(0xB3FFFFFF),
                          ),
                          ShortMoney(n.paidOut),
                        ],
                      ),
                    ),
                    const GoDot(),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

/// One bar for each month with its number on top, the newest in green.
class _MonthBars extends StatelessWidget {
  const _MonthBars(this.bars);

  final List<Bar> bars;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 8,
    children: [
      for (final (i, (label, count)) in bars.indexed)
        Expanded(
          child: Column(
            spacing: 6,
            children: [
              KText('$count', r(12), color: context.k.muted),
              Container(
                height: math.max(6, barHeights(bars)[i] * 84),
                decoration: BoxDecoration(
                  color: Skeleton.of(context)
                      ? Skeleton.tone(context)
                      : i == bars.length - 1
                      ? Brand.green
                      : context.k.quiet,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              KText(label, i == bars.length - 1 ? b(12) : r(12)),
            ],
          ),
        ),
    ],
  );
}

StatusBadge userBadge(AdminUser u) => u.suspended
    ? const StatusBadge('Suspended', Tone.bad)
    : switch (u.kyc) {
        Kyc.approved => const StatusBadge('Verified', Tone.good),
        Kyc.review => const StatusBadge('In review', Tone.wait),
        Kyc.declined => const StatusBadge('Rejected', Tone.quiet),
        Kyc.none => const StatusBadge('Not started', Tone.quiet),
      };

class UsersView extends StatelessWidget {
  const UsersView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<AdminUser>(
    title: 'Users',
    what: 'People',
    load: _repo(context).users,
    placeholder: SampleAdmin.users,
    hint: 'Name, email or phone',
    text: (u) => '${u.name} ${u.username} ${u.email} ${u.phone}',
    chips: {
      'All': (_) => true,
      'Creators': (u) => !u.brand,
      'Brands': (u) => u.brand,
      'Suspended': (u) => u.suspended,
    },
    sorts: {
      'Most followers': (a, z) {
        // Creators by followers, then brands by what they spent.
        if (a.brand != z.brand) return a.brand ? 1 : -1;
        final n = a.brand
            ? z.spent.compareTo(a.spent)
            : z.followers.compareTo(a.followers);
        return n != 0
            ? n
            : a.name.toLowerCase().compareTo(z.name.toLowerCase());
      },
      'Newest': (a, z) =>
          (z.joined ?? DateTime(0)).compareTo(a.joined ?? DateTime(0)),
    },
    asks: const {
      'Creators': {'role': 'creator'},
      'Brands': {'role': 'brand'},
      'Suspended': {'suspended': true},
      'Active': {'suspended': false},
      'Verified': {'verification': 'verified'},
      'Waiting': {'verification': 'waiting'},
      'Newest': {'sort': 'newest'},
    },
    filterAction: 'Show users',
    filters: {
      'Type': [
        anyOf('All'),
        only('Creators', (u) => !u.brand),
        only('Brands', (u) => u.brand),
      ],
      'Status': [
        anyOf('Any'),
        only('Active', (u) => !u.suspended),
        only('Suspended', (u) => u.suspended),
      ],
      'Verification': [
        anyOf('Any'),
        only('Verified', (u) => u.kyc == Kyc.approved),
        only('Waiting', (u) => u.kyc == Kyc.review),
      ],
    },
    row: (context, u) => LinkRow(
      u.name,
      sub: u.brand
          ? 'Brand · ${u.count} ${u.count == '1' ? 'campaign' : 'campaigns'}'
          : u.followers == 0
          ? 'Creator · no accounts yet'
          : 'Creator · ${readable(u.followers)} followers',
      photo: u.photo,
      size: 50,
      trailing: userBadge(u),
      onTap: () => context.push('/a/users/${u.id}'),
    ),
  );
}

class UserView extends StatefulWidget {
  const UserView(this.id, {super.key});

  final String id;

  @override
  State<UserView> createState() => _UserViewState();
}

class _UserViewState extends State<UserView> {
  int _tab = 0;
  Future<List<LogEntry>>? _log;

  @override
  Widget build(BuildContext context) => AdminOne<AdminUser>(
    load: () async => [?await _repo(context).user(widget.id)],
    placeholder: SampleAdmin.users.first,
    find: (u) => u.id == widget.id,
    builder: (context, u, _) => KPage(
      title: 'User',
      onBack: () => goBack(context, '/a/users'),
      footer: [
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Btn(
                'Message',
                () => context.push('/a/chats/${u.id}'),
                kind: BtnKind.outline,
              ),
            ),
            Expanded(
              child: Btn(
                'More actions',
                () => userActions(context, u),
                kind: BtnKind.dark,
              ),
            ),
          ],
        ),
      ],
      children: [
        KCard(padding: const EdgeInsets.all(18), [
          LinkRow(
            u.name,
            sub: [
              u.brand ? 'Brand' : 'Creator',
              if (u.city.isNotEmpty) u.city,
            ].join(' · '),
            photo: u.photo,
            size: 50,
            trailing: u.suspended
                ? const StatusBadge('Suspended', Tone.bad)
                : const StatusBadge('Active', Tone.good),
          ),
        ]),
        GlassTabs(
          const ['Overview', 'Activity', 'Social'],
          _tab,
          (i) => setState(() => _tab = i),
        ),
        Arrive(
          _tab,
          VStack(16, switch (_tab) {
            0 => [
              StatRow(size: 16, [
                (u.earned, u.brand ? 'Lifetime spend' : 'Lifetime earnings'),
                (u.balance, u.brand ? 'Held for projects' : 'Balance'),
              ]),
              StatRow([
                (u.count, u.brand ? 'Campaigns' : 'Finished gigs'),
                // Nobody keeps track of when brands pay.
                if (!u.brand || isSample(context))
                  (u.rate, u.brand ? 'Paid on time' : 'Success rate'),
              ]),
              KCard([
                KText('Compliance and trust', b(16)),
                Fact('Verification', switch (u.kyc) {
                  Kyc.approved => 'Approved',
                  Kyc.review => 'Under review',
                  Kyc.declined => 'Rejected',
                  Kyc.none => 'Not started',
                }),
                Fact('Verified badge', u.badge ? 'Active' : 'Not active'),
                Fact('Risk flags', switch (isSample(context)
                    ? (u.suspended ? 1 : 0)
                    : u.reports) {
                  0 => 'None',
                  1 => '1 report',
                  final n => '$n reports',
                }),
                if (isSample(context))
                  const Fact('Last login', 'Today, 08:51')
                else
                  Fact(
                    'Last login',
                    u.lastLogin.isEmpty ? 'Never' : u.lastLogin,
                  ),
              ]),
              if (!u.brand)
                Btn(
                  'View public profile',
                  () => context.push('/a/users/${u.id}/public-profile'),
                  kind: BtnKind.outline,
                )
              else if (u.id == 'azania' || !isSample(context))
                RowsCard([
                  LinkRow(
                    'View public profile',
                    icon: KIcons.eye,
                    onTap: () =>
                        context.push('/a/users/${u.id}/public-profile'),
                  ),
                ]),
            ],
            1 => [
              FutureBuilder(
                future: _log ??= Skeleton.of(context)
                    ? null
                    : _repo(context).userLog(u),
                builder: (context, log) => switch (log) {
                  AsyncSnapshot(hasError: true) => KCard([
                    KText('We couldn’t load this. Please try again.', r(14)),
                  ]),
                  AsyncSnapshot(data: []) => KCard(
                    padding: const EdgeInsets.symmetric(vertical: 56),
                    [Center(child: KText('Nothing yet', b(18)))],
                  ),
                  AsyncSnapshot(:final data?) => RowsCard([
                    for (final e in data) logRow(context, e),
                  ]),
                  _ => const Skeleton(
                    active: true,
                    child: RowsCard([
                      LinkRow('Signed in', sub: 'Today, 08:51'),
                      LinkRow('Sent work', sub: 'Today, 08:51'),
                    ]),
                  ),
                },
              ),
            ],
            _ => [
              if (u.socials.isEmpty)
                KCard(padding: const EdgeInsets.symmetric(vertical: 56), [
                  Center(child: KText('No accounts connected', b(18))),
                ])
              else
                RowsCard([
                  for (final (p, n) in u.socials)
                    LinkRow(
                      p.label,
                      sub: isSample(context) ? '@${u.id} · $n' : n,
                      icon: p.icon,
                      onTap: () => _social(context, u, p, n),
                    ),
                ]),
            ],
          }),
        ),
      ],
    ),
  );
}

Future<void> _feature(BuildContext context, AdminUser u) => _change(
  context,
  u,
  (x) => x.copyWith(featured: !u.featured),
  u.featured ? 'No longer featured' : 'Featured',
);

void userActions(BuildContext context, AdminUser u) {
  Future<void> save(AdminUser Function(AdminUser) next, String done) =>
      _change(context, u, next, done);

  showActions(context, u.name, [
    if (!u.brand)
      (
        KIcons.star,
        u.featured ? 'Remove from Discover' : 'Feature on Discover',
        u.featured ? 'Back to the normal place' : 'Shown higher in search',
        () => _feature(context, u),
      ),
    (
      KIcons.edit2,
      'Edit profile',
      null,
      () => context.push('/a/users/${u.id}/edit'),
    ),
    (KIcons.verified, 'Verified badge', null, () => _badge(context, u)),
    if (u.socials.isNotEmpty)
      (
        KIcons.instagram,
        'Social accounts',
        null,
        () => _social(context, u, u.socials.first.$1, u.socials.first.$2),
      ),
    if (u.suspended)
      (
        KIcons.refresh,
        'Activate user',
        'Full access again',
        () async {
          final yes = await confirm(
            context,
            title: 'Activate ${u.name}?',
            sub: 'They get full access to their account again.',
            action: 'Activate',
          );
          if (yes) {
            await save(
              (x) => x.copyWith(suspended: false),
              'User is active again',
            );
          }
        },
      )
    else
      (
        KIcons.lock,
        'Suspend user',
        'Block campaigns and proposals',
        () => suspendUser(context, u),
      ),
    (
      KIcons.trash2,
      'Delete user',
      'Removes the account and history',
      () async {
        final yes = await confirm(
          context,
          title: 'Delete ${u.name}?',
          sub: 'This can’t be undone.',
          action: 'Delete',
          quiet: true,
        );
        if (!yes) return;
        if (!context.mounted) return;
        final done = await worked(_repo(context).deleteUser(u.id));
        if (!done || !context.mounted) return;
        toast(context, 'User deleted');
        context.go('/a/users');
      },
    ),
  ]);
}

/// Changes the newest copy of an account. A list may hold only a part of it.
Future<bool> _change(
  BuildContext context,
  AdminUser u,
  AdminUser Function(AdminUser) next,
  String done,
) async {
  final repo = _repo(context);
  final ok = await worked(() async {
    await repo.saveUser(next(await repo.user(u.id) ?? u));
  }());
  if (ok && context.mounted) toast(context, done);
  return ok;
}

Future<void> suspendUser(BuildContext context, AdminUser u) async {
  final yes = await confirm(
    context,
    title: 'Suspend ${u.name}?',
    sub: 'They can’t apply, post or get paid.',
    action: 'Suspend',
    quiet: true,
  );
  if (!yes || !context.mounted) return;
  await _change(
    context,
    u,
    (u) => u.copyWith(suspended: true),
    'User suspended',
  );
}

void _badge(BuildContext context, AdminUser u) {
  var on = u.badge;
  showSheet(
    context,
    'Verified badge',
    (sheet) => StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        KText(
          isSample(context)
              ? u.badge
                    ? '${u.name} paid for the badge on 18 Dec.'
                    : '${u.name} has not paid for the badge.'
              : u.badge
              ? '${u.name} has the badge.'
              : '${u.name} does not have the badge.',
          r(14),
          color: sheet.k.muted,
        ),
        KCard([
          Row(
            spacing: 12,
            children: [
              const Expanded(
                child: TitleSub(
                  'Show the badge',
                  'People see it on the profile and in search',
                  subSize: 13,
                ),
              ),
              KSwitch(
                on,
                (v) => set(() => on = v),
                label: 'Show the badge',
                inactiveTrack: sheet.darkTrack,
              ),
            ],
          ),
        ]),
        Btn('Save', () async {
          Navigator.pop(sheet);
          await _change(context, u, (u) => u.copyWith(badge: on), 'Saved');
        }),
      ]),
    ),
  );
}

void _social(BuildContext context, AdminUser u, Platform p, String n) =>
    showSheet(context, p.label, (sheet) {
      var count = n.split(' ').first;
      Future<void> done(List<(Platform, String)> socials, String text) async {
        Navigator.pop(sheet);
        await _change(context, u, (u) => u.copyWith(socials: socials), text);
      }

      return VStack(18, [
        if (isSample(context)) ...[
          KText('@${u.id} · $n · synced 2 h ago', r(14), color: sheet.k.muted),
          Field('Username', value: u.id),
        ] else
          KText(n, r(14), color: sheet.k.muted),
        Field('Followers', value: count, onChanged: (v) => count = v),
        Btn(
          'Save changes',
          () => done([
            for (final s in u.socials) s.$1 == p ? (p, '$count followers') : s,
          ], 'Saved'),
        ),
        Btn('Refresh now', () async {
          Navigator.pop(sheet);
          final ok = await worked(_repo(context).syncSocial(u, p));
          if (ok && context.mounted) toast(context, 'Account refreshed');
        }, kind: BtnKind.light),
        Btn(
          'Disconnect',
          () => done(
            u.socials.where((s) => s.$1 != p).toList(),
            'Account disconnected',
          ),
          kind: BtnKind.danger,
        ),
      ]);
    });

class EditUserView extends StatelessWidget {
  const EditUserView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<AdminUser>(
    load: () async => [?await _repo(context).user(id)],
    placeholder: SampleAdmin.users.first,
    find: (u) => u.id == id,
    builder: (context, u, _) {
      var name = u.name, bio = u.bio, followers = groupDigits(u.followers);
      var username = u.username.isEmpty ? u.id : u.username;
      return KPage(
        key: ValueKey(Skeleton.of(context)),
        title: 'Edit user',
        footer: [
          Btn('Save changes', () async {
            if (name.trim().isEmpty) return;
            final done = await _change(
              context,
              u,
              (u) => u.copyWith(
                name: name.trim(),
                username: username.trim(),
                bio: bio.trim(),
                followers: int.tryParse(
                  followers.replaceAll(RegExp(r'\D'), ''),
                ),
              ),
              'Saved',
            );
            if (!done || !context.mounted) return;
            goBack(context, '/a/users/$id');
          }),
        ],
        children: [
          Center(child: Photo.round(u.photo, 80)),
          KText(
            u.brand ? 'Brand profile' : 'Creator profile',
            m(14),
            color: context.k.muted,
            align: TextAlign.center,
          ),
          Field('Display name', value: name, onChanged: (v) => name = v),
          if (!u.brand || isSample(context))
            Field('Username', value: username, onChanged: (v) => username = v),
          Field('Bio', value: bio, onChanged: (v) => bio = v),
          // The API counts followers for each social account.
          if (!u.brand && isSample(context)) ...[
            Field(
              'Followers',
              value: followers,
              keyboard: TextInputType.number,
              onChanged: (v) => followers = v,
            ),
            KText(
              'Only change followers if the sync keeps returning 0.',
              r(13),
              color: context.k.muted,
            ),
          ],
        ],
      );
    },
  );
}

StatusBadge _checkBadge(Kyc k) => switch (k) {
  Kyc.approved => const StatusBadge('Verified', Tone.good),
  Kyc.declined => const StatusBadge('Rejected', Tone.quiet),
  _ => const StatusBadge('Pending', Tone.wait),
};

class ChecksView extends StatelessWidget {
  ChecksView({super.key});

  /// The newest who wait. They stay above the list while others are looked at.
  final _newest = ValueNotifier<List<IdentityCheck>>(const []);

  @override
  Widget build(BuildContext context) => AdminList<IdentityCheck>(
    title: 'Verifications',
    what: 'Checks',
    load: _repo(context).checks,
    placeholder: SampleAdmin.checks,
    hint: 'Search name, email or document',
    text: (c) => '${c.name} ${c.number} ${c.contact.first.$2}',
    asks: const {
      'Pending': {'status': 'pending'},
      'Verified': {'status': 'verified'},
      'Rejected': {'status': 'rejected'},
    },
    chips: {
      'Pending': (c) => c.kyc == Kyc.review,
      'Verified': (c) => c.kyc == Kyc.approved,
      'Rejected': (c) => c.kyc == Kyc.declined,
      'All': (_) => true,
    },
    group: (c) => c.day,
    header: (context, all) {
      int n(Kyc kyc, String name) =>
          all.sum(name, (all) => all.where((c) => c.kyc == kyc).length);
      final waiting = n(Kyc.review, 'pending');
      final here = all.where((c) => c.kyc == Kyc.review).toList();
      if (here.isNotEmpty || waiting == 0) _newest.value = here;
      final faces = _newest.value;
      return [
        KCard(
          color: Brand.green,
          onTap: faces.isEmpty
              ? null
              : () => context.push('/a/reviews/${faces.first.userId}'),
          [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      KText('Waiting for review', m(14), color: Colors.black),
                      KText(
                        waiting == 1 ? '1 person' : '$waiting people',
                        h(40),
                        color: Colors.black,
                      ),
                    ],
                  ),
                ),
                Faces([
                  for (final c in faces.take(3)) c.photo,
                ], ring: Colors.white),
              ],
            ),
          ],
        ),
        NumberCards([
          (
            'Verified',
            isSample(context)
                ? '1,846'
                : groupDigits(n(Kyc.approved, 'verified')),
          ),
          (
            'Rejected',
            isSample(context) ? '92' : groupDigits(n(Kyc.declined, 'rejected')),
          ),
        ]),
      ];
    },
    row: (context, c) => LinkRow(
      c.name,
      sub:
          '${c.number} · ${c.files.length == 1 ? '1 file' : '${c.files.length} files'}',
      photo: c.photo,
      small: true,
      trailing: RowEnd(c.when, _checkBadge(c.kyc)),
      onTap: () => context.push('/a/reviews/${c.userId}'),
    ),
  );
}

/// White boxes side by side, each with a small label and a number.
class NumberCards extends StatelessWidget {
  const NumberCards(this.items, {super.key, this.hot = false});

  final List<(String, String)> items;

  /// The first box is green.
  final bool hot;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      for (final (i, (label, value)) in items.indexed)
        Expanded(
          child: KCard(
            radius: 28,
            gap: 4,
            color: hot && i == 0 ? Brand.green : null,
            padding: const EdgeInsets.all(16),
            [
              KText(
                label,
                r(12),
                color: hot && i == 0 ? Colors.black : context.k.muted,
              ),
              KText(value, b(20), color: hot && i == 0 ? Colors.black : null),
            ],
          ),
        ),
    ],
  );
}

class CheckView extends StatefulWidget {
  const CheckView(this.id, {super.key});

  final String id;

  @override
  State<CheckView> createState() => _CheckViewState();
}

class _CheckViewState extends State<CheckView> {
  final _seen = <int>{};

  @override
  Widget build(BuildContext context) => AdminOne<IdentityCheck>(
    load: () async => [?await _repo(context).oneCheck(widget.id)],
    placeholder: SampleAdmin.checks.first,
    find: (c) => c.userId == widget.id,
    builder: (context, c, _) {
      final open = c.kyc == Kyc.review;
      final kind = c.brand ? 'Brand' : 'Creator';
      return KPage(
        title: 'Verification',
        onBack: () => goBack(context, '/a/reviews'),
        action: RoundBtn(
          KIcons.moreH,
          () => _more(context, c),
          label: 'More',
          glass: true,
        ),
        footer: [
          if (open)
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Btn(
                    'Reject',
                    () => _reject(context, c),
                    kind: BtnKind.danger,
                  ),
                ),
                Expanded(child: Btn('Approve', () => _approve(context, c))),
              ],
            ),
        ],
        children: [
          KCard(padding: const EdgeInsets.all(18), [
            LinkRow(
              c.name,
              sub: isSample(context)
                  ? '$kind · sent ${open ? 'today, ${c.when}' : c.when}'
                  : '$kind · sent ${c.day.toLowerCase()}, ${c.when}',
              photo: c.photo,
              size: 50,
              trailing: _checkBadge(c.kyc),
            ),
          ]),
          KCard([
            KText('Documents', b(16)),
            for (final (t, f) in c.files)
              LinkRow(
                t,
                sub: shortFile(f),
                icon: KIcons.document,
                onTap: () => showDocument(context, f),
              ),
          ]),
          CheckCard(
            c.brand ? 'Business and identity' : 'Identity (NIDA)',
            true,
            c.identity,
          ),
          CheckCard('Contact information', true, c.contact),
          if (c.socials.isNotEmpty)
            CheckCard('Social media', true, [
              ('Synced accounts', '${c.socials.length} synced'),
              ...c.socials,
            ]),
          if (open)
            KCard([
              KText('Before you approve', b(16)),
              for (final (i, t) in [
                'Name and number match the document',
                'Phone and email are valid',
                c.brand
                    ? 'The business is real and active'
                    : 'Social accounts are live',
              ].indexed)
                Tap(
                  label: t,
                  selected: _seen.contains(i),
                  onTap: () => setState(
                    () => _seen.contains(i) ? _seen.remove(i) : _seen.add(i),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32),
                    child: Row(
                      spacing: 12,
                      children: [
                        CheckDot(size: 24, on: _seen.contains(i)),
                        Expanded(child: KText(t, b(14))),
                      ],
                    ),
                  ),
                ),
            ])
          else
            KCard([
              KText('Review', b(16)),
              Fact('Submitted', c.when),
              Fact('Reviewed', c.reviewed),
              if (c.reason.isNotEmpty) Fact('Reason', c.reason),
              if (isSample(context)) const Fact('Reviewer', 'Krietas team'),
            ]),
        ],
      );
    },
  );

  Future<void> _approve(BuildContext context, IdentityCheck c) async {
    final yes = await confirm(
      context,
      title: 'Approve ${c.name}?',
      sub: c.brand
          ? 'They can then post and fund campaigns.'
          : 'This turns on payouts and withdrawals.',
      action: 'Approve',
    );
    if (!yes || !context.mounted) return;
    final done = await worked(_repo(context).decideCheck(c, approve: true));
    if (!done || !context.mounted) return;
    final left = (await _stillWaiting(context))?.checks;
    if (!context.mounted) return;
    await showDone(
      context,
      title: '${c.name} is verified',
      sub:
          '${c.brand ? '${c.name} can post campaigns now.' : '${c.name} can withdraw now.'}${switch (left) {
            null => '',
            0 => ' Nobody else is waiting.',
            1 => ' 1 person is still waiting.',
            _ => ' $left people are still waiting.',
          }}',
      action: 'See who is waiting',
      onAction: () => context.go('/a/reviews'),
    );
  }

  void _reject(BuildContext context, IdentityCheck c) => askText(
    context,
    title: 'What needs to be fixed?',
    sub: '${c.name} sees this and can send the details again.',
    topics: const ['Photo', 'Name', 'Document'],
    label: 'Reason',
    hint: 'The photo of your NIDA card is blurry. Please take it again in good light.',
    action: 'Reject',
    onDone: (reason) async {
      final done = await worked(
        _repo(context).decideCheck(c, approve: false, reason: reason),
      );
      if (!done || !context.mounted) return;
      toast(context, 'Verification rejected');
      context.go('/a/reviews');
    },
  );

  void _more(BuildContext context, IdentityCheck c) =>
      showActions(context, 'More actions', [
        (
          KIcons.profile,
          'View user',
          null,
          () => context.push('/a/users/${c.userId}'),
        ),
        (
          KIcons.trash2,
          'Delete submission',
          'So they can apply again',
          () async {
            final yes = await confirm(
              context,
              title: 'Delete this submission?',
              sub: 'They can apply again. This can’t be undone.',
              action: 'Delete',
              quiet: true,
            );
            if (!yes || !context.mounted) return;
            final done = await worked(_repo(context).deleteCheck(c));
            if (!done || !context.mounted) return;
            toast(context, 'Submission deleted');
            context.go('/a/reviews');
          },
        ),
      ]);
}

extension on AnyCampaign {
  String get title => hire?.campaign.title ?? earn!.title;
  String get brand => hire?.campaign.brand.name ?? earn!.brand.name;
  String get photo => hire?.campaign.photo ?? earn!.photo;
  int get budget => hire?.campaign.max ?? earn!.budget;
  List<Platform> get platforms => hire?.campaign.platforms ?? earn!.platforms;
  bool about(String category) =>
      hire?.campaign.category == category ||
      (earn?.categories.contains(category) ?? false);
  bool at(CampaignStage a, EarnStage b) => hire?.stage == a || earn?.stage == b;
  (String, Tone) get badge =>
      hire == null ? earnStage(earn!.stage) : stageBadge(hire!.stage);
}

class AdminCampaignsView extends StatelessWidget {
  const AdminCampaignsView({super.key});

  static const _categories = ['Food', 'Tech', 'Beauty', 'Travel', 'Fashion'];

  @override
  Widget build(BuildContext context) => AdminList<AnyCampaign>(
    title: 'Campaigns',
    what: 'Campaigns',
    load: _repo(context).campaigns,
    placeholder: [for (final c in SampleAdmin.campaigns) (hire: c, earn: null)],
    hint: 'Search campaigns or brands',
    text: (c) => '${c.title} ${c.brand}',
    cards: true,
    action: RoundBtn(
      KIcons.plus,
      () => context.push('/a/earn/new'),
      label: 'New Create and earn',
      glass: true,
    ),
    chips: {
      'All': (_) => true,
      'Create and earn': (c) => c.earn != null,
      'In review': (c) => c.at(CampaignStage.review, EarnStage.review),
      'Open': (c) => c.at(CampaignStage.open, EarnStage.open),
      'Closed': (c) => c.at(CampaignStage.closed, EarnStage.closed),
    },
    filters: {
      'Category': [
        anyOf('All'),
        for (final x in _categories) only(x, (c) => c.about(x)),
      ],
      'Platform': [
        anyOf('Any'),
        for (final p in Platform.values)
          only(p.label, (c) => c.platforms.contains(p)),
      ],
    },
    asks: {
      'Create and earn': const {'kind': 'earn'},
      'In review': const {'stage': 'review'},
      'Open': const {'stage': 'open'},
      'Closed': const {'stage': 'closed'},
      for (final x in _categories) x: {'topic': x},
      for (final p in Platform.values) p.label: {'platform': p.name},
    },
    campaignBudget: (c) => c.budget,
    row: (context, c) => StatusCard(
      photo: c.photo,
      title: c.title,
      sub: c.earn == null ? c.brand : '${c.brand} · Create and earn',
      status: c.badge.$1,
      tone: c.badge.$2,
      left: 'Budget',
      right: tsh(c.budget),
      onTap: () => context.push(
        c.hire != null
            ? '/a/campaigns/${c.hire!.id}'
            : c.earn!.stage == EarnStage.draft
            ? '/a/earn/new?from=${c.earn!.id}'
            : '/a/earn/${c.earn!.id}',
      ),
    ),
  );
}

class CampaignReviewView extends StatelessWidget {
  const CampaignReviewView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<BrandCampaign>(
    load: () async => [?await _repo(context).oneCampaign(id)],
    placeholder: SampleAdmin.campaigns.first,
    find: (c) => c.id == id,
    builder: (context, c, all) {
      final x = c.campaign;
      final (label, tone) = stageBadge(c.stage);
      final open = c.stage == CampaignStage.review;
      return KPage(
        title: open ? 'Campaign review' : 'Campaign',
        onBack: () => goBack(context, '/a/campaigns'),
        footer: [
          if (open)
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Btn(
                    'Send back',
                    () => askText(
                      context,
                      title: 'What should the brand change?',
                      sub: 'They can edit and send it again.',
                      label: 'Message to the brand',
                      hint: 'Please say how many videos you need and where they will be posted.',
                      action: 'Send back',
                      quiet: false,
                      onDone: (t) async {
                        await _repo(context).decideCampaign(
                          c.copyWith(note: t),
                          CampaignStage.changes,
                        );
                        if (!context.mounted) return;
                        toast(context, 'Sent back to the brand');
                        context.go('/a/campaigns');
                      },
                    ),
                    kind: BtnKind.outline,
                  ),
                ),
                Expanded(
                  child: Btn('Approve', () async {
                    await _repo(context).decideCampaign(c, CampaignStage.open);
                    if (!context.mounted) return;
                    final left = (await _stillWaiting(context))?.campaigns;
                    if (!context.mounted) return;
                    await showDone(
                      context,
                      title: '${x.title} is live',
                      sub:
                          'Creators can apply now.${switch (left) {
                            null => '',
                            0 => ' Nothing else is waiting.',
                            1 => ' 1 campaign is still waiting.',
                            _ => ' $left campaigns are still waiting.',
                          }}',
                      action: 'See what is waiting',
                      onAction: () => context.go('/a/campaigns'),
                    );
                  }),
                ),
              ],
            )
          else if (c.stage == CampaignStage.open)
            Btn(
              'Close campaign',
              () => closeCampaign(context, c),
              kind: BtnKind.danger,
            ),
        ],
        children: [
          CampaignCover(x, label, tone: tone),
          KCard([
            Fact('Budget', 'TZS ${short(x.min)} – ${short(x.max)}'),
            Fact('Deadline', x.lastDay),
            Fact('Creators needed', '${c.places}'),
          ]),
          if (c.stage == CampaignStage.changes && c.note.isNotEmpty)
            KCard(title: 'Message to the brand', [KText(c.note, r(14))]),
          if (x.brief.isNotEmpty)
            KCard([KText('The brief', b(16)), LongText(x.brief, r(14))]),
          if (x.needs.isNotEmpty)
            KCard([
              KText('Requirements', b(16)),
              for (final n in x.needs) TickLine(n),
            ]),
        ],
      );
    },
  );
}

Future<void> closeCampaign(BuildContext context, BrandCampaign c) async {
  final yes = await confirm(
    context,
    title: 'Close ${c.campaign.title}?',
    sub: 'No new creators can apply. Funded projects continue.',
    action: 'Close campaign',
    quiet: true,
  );
  if (!yes || !context.mounted) return;
  final done = await worked(
    _repo(context).decideCampaign(c, CampaignStage.closed),
  );
  if (done && context.mounted) toast(context, 'Campaign closed');
}

class AdminApplicationsView extends StatelessWidget {
  const AdminApplicationsView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<AdminApplication>(
    title: 'Applications',
    what: 'Applications',
    load: _repo(context).applications,
    placeholder: SampleAdmin.applications,
    hint: 'Creator, campaign or brand',
    text: (a) => '${a.name} ${a.campaign}',
    cards: true,
    chips: {
      'All': (_) => true,
      'Pending': (a) => a.stage == ProposalStage.pending,
      'Accepted': (a) => a.stage == ProposalStage.accepted,
      'Rejected': (a) => a.stage == ProposalStage.rejected,
    },
    asks: const {
      'Pending': {'status': 'PENDING'},
      'Accepted': {'status': 'ACCEPTED'},
      'Rejected': {'status': 'REJECTED'},
      'Verified only': {'verified': true},
      'Today': {'today': true},
      'Lowest first': {'sort': 'lowest'},
      'Highest first': {'sort': 'highest'},
    },
    filterAction: 'Show applications',
    filters: {
      'Creator': [anyOf('All'), only('Verified only', (a) => a.verified)],
      'Sent': [anyOf('Any time'), only('Today', (a) => a.today)],
      'Price': [
        anyOf('Any'),
        sorted('Lowest first', (a, z) => a.price.compareTo(z.price)),
        sorted('Highest first', (a, z) => z.price.compareTo(a.price)),
      ],
    },
    row: (context, a) => StatusCard(
      photo: a.photo,
      round: true,
      title: a.name,
      sub: a.campaign,
      status: switch (a.stage) {
        ProposalStage.pending => 'Pending',
        ProposalStage.rejected => 'Rejected',
        _ => 'Accepted',
      },
      tone: switch (a.stage) {
        ProposalStage.pending => Tone.wait,
        ProposalStage.rejected => Tone.quiet,
        _ => Tone.good,
      },
      left: 'Price',
      right: tsh(a.price),
      onTap: () => _actions(context, a),
    ),
  );

  void _actions(BuildContext context, AdminApplication a) {
    Future<void> set(ProposalStage s, String done) async {
      final ok = await worked(_repo(context).saveApplication(a.at(s)));
      if (ok && context.mounted) toast(context, done);
    }

    showActions(context, a.name, [
      if (a.stage == ProposalStage.pending) ...[
        (
          KIcons.check,
          'Accept proposal',
          'Creates a project waiting for funds',
          () => set(ProposalStage.accepted, 'Proposal accepted'),
        ),
        (
          KIcons.closeCircle,
          'Reject proposal',
          'Closes this application',
          () => set(ProposalStage.rejected, 'Proposal rejected'),
        ),
      ],
      (
        KIcons.profile,
        'View creator',
        null,
        () => context.push('/a/users/${a.userId}'),
      ),
      (
        KIcons.folder,
        'View campaign',
        null,
        () => context.push('/a/campaigns/${a.campaignId}'),
      ),
    ]);
  }
}

class AdminWorkView extends StatelessWidget {
  const AdminWorkView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<ProjectFund>(
    title: 'Deliverables',
    what: 'Work',
    load: _repo(context).funds,
    placeholder: SampleAdmin.funds,
    cards: true,
    asks: const {
      'All': {'work': 'any'},
      'Submitted': {'work': 'SUBMITTED'},
      'Revision': {'work': 'REVISION_REQUESTED'},
      'Approved': {'work': 'APPROVED'},
    },
    chips: {
      'All': (f) => f.work != JobStatus.accepted,
      'Submitted': (f) => f.work == JobStatus.review,
      'Revision': (f) => f.work == JobStatus.revision,
      'Approved': (f) => f.work == JobStatus.approved,
    },
    row: (context, f) => StatusCard(
      photo: f.id == 'ramadan' ? Photos.reach : f.photo,
      title: f.title,
      sub: '${f.creator} for ${f.brand}',
      status: switch (f.work) {
        JobStatus.revision => 'Revision requested',
        JobStatus.approved => 'Approved',
        _ => 'Under review',
      },
      tone: switch (f.work) {
        JobStatus.revision => Tone.wait,
        JobStatus.approved => Tone.good,
        _ => Tone.info,
      },
      onTap: () => context.push('/a/funds/${f.id}'),
    ),
  );
}

(String, Tone) _reportBadge(ReportStage s) => switch (s) {
  ReportStage.open => ('Open', Tone.bad),
  ReportStage.reviewing => ('Reviewing', Tone.wait),
  ReportStage.resolved => ('Resolved', Tone.good),
  ReportStage.dismissed => ('Dismissed', Tone.quiet),
};

class ReportsView extends StatelessWidget {
  const ReportsView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<Report>(
    title: 'Reports',
    what: 'Reports',
    load: _repo(context).reports,
    placeholder: SampleAdmin.reports,
    group: (x) => x.day,
    asks: const {
      'Open': {'status': 'open'},
      'Reviewing': {'status': 'reviewing'},
      'Resolved': {'status': 'resolved'},
      'Dismissed': {'status': 'dismissed'},
    },
    chips: {
      'Open': (x) => x.stage == ReportStage.open,
      'Reviewing': (x) => x.stage == ReportStage.reviewing,
      'Resolved': (x) => x.stage == ReportStage.resolved,
      'Dismissed': (x) => x.stage == ReportStage.dismissed,
    },
    header: (context, all) {
      int n(ReportStage s) =>
          all.sum(s.name, (all) => all.where((x) => x.stage == s).length);
      return [
        NumberCards(hot: true, [
          ('Open', '${n(ReportStage.open)}'),
          ('Reviewing', '${n(ReportStage.reviewing)}'),
          ('Resolved', '${n(ReportStage.resolved)}'),
        ]),
      ];
    },
    row: (context, x) => LinkRow(
      x.name,
      small: true,
      sub: x.reason,
      photo: x.photo,
      trailing: RowEnd(
        x.when,
        StatusBadge(_reportBadge(x.stage).$1, _reportBadge(x.stage).$2),
      ),
      onTap: () => context.push('/a/reports/${x.id}'),
    ),
  );
}

class ReportView extends StatelessWidget {
  const ReportView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<Report>(
    load: () async => [?await _repo(context).oneReport(id)],
    placeholder: SampleAdmin.reports.first,
    find: (x) => x.id == id,
    builder: (context, x, _) {
      final (label, tone) = _reportBadge(x.stage);
      final open =
          x.stage == ReportStage.open || x.stage == ReportStage.reviewing;
      return KPage(
        title: 'Report',
        onBack: () => goBack(context, '/a/reports'),
        footer: [
          if (open) ...[
            Btn(
              x.userId == null ? 'Close campaign' : 'Suspend account',
              () => _stop(context, x),
              kind: BtnKind.danger,
            ),
            Btn(
              'Close report',
              () => _close(context, x),
              kind: BtnKind.outline,
            ),
          ],
        ],
        children: [
          KCard(padding: const EdgeInsets.all(18), [
            LinkRow(
              x.name,
              sub: 'Reported by ${x.by}',
              photo: x.photo,
              size: 50,
              trailing: StatusBadge(label, tone),
              onTap: () => context.push(
                x.userId != null
                    ? '/a/users/${x.userId}'
                    : '/a/campaigns/${x.campaignId}',
              ),
            ),
          ]),
          KCard([KText(x.reason, b(16)), KText(x.words, r(14))]),
          if (x.outcome.isNotEmpty)
            KCard([KText('Outcome', b(16)), KText(x.outcome, r(14))]),
          if (x.evidence.isNotEmpty) KText('Evidence', b(18)),
          if (x.evidence.isNotEmpty)
            TileRow(columns: 2, [
              for (final p in x.evidence)
                Tap(
                  label: 'Open photo',
                  onTap: () => VideoPreview.open(context, p),
                  child: Photo(p, height: 170, radius: 28),
                ),
            ]),
        ],
      );
    },
  );

  Future<void> _stop(BuildContext context, Report x) async {
    final repo = _repo(context);
    if (x.userId != null) {
      final u = await repo.user(x.userId!);
      if (u != null && context.mounted) await suspendUser(context, u);
    } else {
      final c = await repo.oneCampaign(x.campaignId!);
      if (c != null && context.mounted) await closeCampaign(context, c);
    }
  }

  Future<void> _close(BuildContext context, Report x) async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    var text = '';
    var chosen = false;
    final stage = await showSheet<ReportStage>(context, 'How does this end?', (
      sheet,
    ) {
      void choose(ReportStage stage) {
        if (chosen || ModalRoute.of(sheet)?.isCurrent != true) return;
        chosen = true;
        Navigator.pop(sheet, stage);
      }

      return StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'Write down what you found. Only the team sees it.',
            r(14),
            color: sheet.k.muted,
          ),
          Field(
            'What you found',
            lines: 4,
            hint: 'Describe the outcome',
            onChanged: (v) => set(() => text = v),
          ),
          Btn(
            'Mark as resolved',
            () => choose(ReportStage.resolved),
            enabled: text.trim().length > 2,
          ),
          Btn(
            'Dismiss, nothing wrong',
            () => choose(ReportStage.dismissed),
            kind: BtnKind.light,
          ),
          // A repeat tap at the detail footer must be harmless.
          Btn('Cancel', () => Navigator.pop(sheet), kind: BtnKind.outline),
        ]),
      );
    });
    if (stage == null || !context.mounted) return;
    if (stage == ReportStage.dismissed &&
        !await confirm(
          context,
          title: 'Dismiss this report?',
          sub: x.name,
          action: 'Dismiss report',
        )) {
      return;
    }
    if (!context.mounted) return;
    final done = await worked(
      _repo(context).saveReport(x.at(stage, outcome: text.trim())),
    );
    if (!done || !context.mounted) return;
    toast(
      context,
      stage == ReportStage.resolved ? 'Report closed' : 'Report dismissed',
    );
    context.go('/a/reports');
  }
}

class ContactNotesView extends StatelessWidget {
  const ContactNotesView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<ContactNote>(
    title: 'Contact messages',
    what: 'Messages',
    load: (_) => _repo(context).contactNotes(),
    placeholder: SampleAdmin.notes,
    cards: true,
    chips: {
      'New': (n) => n.stage == ContactStage.fresh,
      'In progress': (n) => n.stage == ContactStage.progress,
      'Resolved': (n) => n.stage == ContactStage.resolved,
    },
    row: (context, n) => KCard(onTap: () => _open(context, n), [
      Row(
        children: [
          Expanded(child: KText(n.name, b(16))),
          KText(n.when, r(12), color: context.k.muted),
        ],
      ),
      KText(n.text, r(14)),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: Btn(
              'Spam',
              () => _set(context, n, ContactStage.spam, 'Marked as spam'),
              kind: BtnKind.light,
            ),
          ),
          Expanded(
            child: Btn('Reply', () => _reply(context, n), kind: BtnKind.dark),
          ),
        ],
      ),
    ]),
  );

  /// People who write from the website may have no account, so the reply goes
  /// out from this phone's own mail app.
  Future<void> _reply(BuildContext context, ContactNote n) async {
    if (isSample(context)) {
      context.push('/a/email/new?to=${Uri.encodeComponent(n.name)}');
      return;
    }
    final open = context.read<OpenWebsite>();
    var opened = false;
    try {
      opened = await open(
        Uri(
          scheme: 'mailto',
          path: n.email,
          query: 'subject=${Uri.encodeComponent('Your message to Krietas')}',
        ),
      );
    } on PlatformException {
      // Copies the address below.
    }
    if (!opened && context.mounted) {
      copyText(context, n.email, 'No mail app here. Email address copied');
    }
  }

  Future<void> _set(
    BuildContext context,
    ContactNote n,
    ContactStage s,
    String done,
  ) async {
    final ok = await worked(_repo(context).saveContactNote(n.at(s)));
    if (ok && context.mounted) toast(context, done);
  }

  void _open(BuildContext context, ContactNote n) => showSheet(
    context,
    n.name,
    (sheet) {
      Btn act(String label, BtnKind kind, VoidCallback run) => Btn(label, () {
        Navigator.pop(sheet);
        run();
      }, kind: kind);
      return VStack(14, [
        KText(
          '${n.email} · ${n.when}${isSample(context) ? ' ago' : ''}',
          r(14),
          color: sheet.k.muted,
        ),
        KCard(radius: 24, [KText(n.text, r(15))]),
        act('Reply', BtnKind.primary, () => _reply(context, n)),
        if (n.stage == ContactStage.fresh)
          act(
            'In progress',
            BtnKind.light,
            () =>
                _set(context, n, ContactStage.progress, 'Moved to In progress'),
          ),
        if (n.stage != ContactStage.resolved)
          act(
            'Resolved',
            BtnKind.light,
            () => _set(context, n, ContactStage.resolved, 'Marked as resolved'),
          ),
        act(
          'Mark as spam',
          BtnKind.danger,
          () => _set(context, n, ContactStage.spam, 'Marked as spam'),
        ),
      ]);
    },
  );
}

class AdminDiscoverView extends StatefulWidget {
  const AdminDiscoverView({super.key});

  @override
  State<AdminDiscoverView> createState() => _AdminDiscoverViewState();
}

class _AdminDiscoverViewState extends State<AdminDiscoverView> {
  static const _all = 'Trending';
  static const _sorts = ['Trust score', 'Followers', 'ER'];
  String _topic = _all, _sort = _sorts.first, _q = '';

  late final _pages = Pages<AdminUser>(_load, _ask);
  Loader<(AdminPage<AdminUser>, List<String>)>? _loader;

  Map<String, Object> _ask() => {
    'role': 'creator',
    'suspended': false,
    'sort': switch (_sort) {
      'Followers' => 'followers',
      'ER' => 'engagement',
      _ => 'trust',
    },
    if (_topic != _all) 'topic': _topic,
    if (_q.isNotEmpty) 'search': _q,
  };

  Future<List<AdminUser>> _load(AdminSearch search) =>
      _repo(context).users(search);

  Future<(AdminPage<AdminUser>, List<String>)> _first() async {
    final topics = _repo(context).topics();
    final page = _pages.first();
    await Future.wait<Object>([topics, page]);
    return (await page, await topics);
  }

  void _change(VoidCallback change, {bool typing = false}) {
    setState(change);
    if (_loader case final loader?) _pages.look(loader.load, typing: typing);
  }

  Future<void> _next() async {
    final done = await _pages.next();
    if (!done && mounted) toast(context, 'That didn’t load. Try again.');
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  int _order(AdminUser a, AdminUser z) => switch (_sort) {
    'Followers' => z.followers.compareTo(a.followers),
    'ER' => z.er.compareTo(a.er),
    _ =>
      z.trust != a.trust
          ? z.trust.compareTo(a.trust)
          : (z.featured ? 1 : 0).compareTo(a.featured ? 1 : 0),
  };

  void _filter() => showSheet(
    context,
    'Sort by',
    (sheet) => ChipWrap(_sorts, (s) => s == _sort, (s) {
      Navigator.pop(sheet);
      _change(() => _sort = s);
    }),
  );

  /// Looks like the Discover page of creators. The star features someone.
  @override
  Widget build(BuildContext context) =>
      LoadPage<(AdminPage<AdminUser>, List<String>)>(
        quick: true,
        load: _first,
        placeholder: (AdminPage.whole(SampleAdmin.users), const []),
        builder: (context, v, loader) {
          _loader = loader;
          return ListenableBuilder(
            listenable: _pages,
            builder: (context, _) => _page(context, v.$1, v.$2, loader),
          );
        },
      );

  Widget _page(
    BuildContext context,
    AdminPage<AdminUser> first,
    List<String> topics,
    Loader<Object?> loader,
  ) {
    final ready = _pages.ready, q = _q.toLowerCase();
    final shown = _pages.rows(first);
    // Until the API answers, those already here that fit are shown.
    if (first.whole || !ready) {
      shown
        ..removeWhere(
          (u) =>
              u.brand ||
              u.suspended ||
              (_topic != _all && !u.topics.contains(_topic)) ||
              !'${u.name} ${u.username}'.toLowerCase().contains(q),
        )
        ..sort(_order);
    }
    return KPage(
      title: 'Discover',
      glow: true,
      onBack: () => goBack(context, '/a'),
      onRefresh: loader.load,
      children: [
        SearchField(
          'Search creators',
          onChanged: (v) => _change(() => _q = v.trim(), typing: true),
          button: KIcons.filter,
          buttonLabel: 'Sort creators',
          onButton: _filter,
        ),
        if (topics.length > 1)
          ChipRow(
            items: [_all, ...topics],
            value: _topic,
            label: (s) => s,
            onChanged: (s) => _change(() => _topic = s),
          ),
        if (_pages.failed)
          Center(
            child: SmallBtn(
              'That didn’t load. Try again',
              () => _change(() {}),
              kind: BtnKind.light,
            ),
          ),
        if (shown.isEmpty && ready)
          const NothingCard('Creators')
        else if (shown.isNotEmpty)
          CoverGrid(
            key: ValueKey((_topic, _sort, _q)),
            shown.length,
            (i, height) => _tile(shown[i], height),
            onMore: _pages.more ? _next : null,
          ),
      ],
    );
  }

  Widget _tile(AdminUser u, double height) => CreatorTile(
    photo: u.id == 'jovination' ? Photos.reach : u.photo,
    name: u.name,
    sub: dots([
      if (u.followers > 0) readable(u.followers) else 'No accounts yet',
      u.city.replaceFirst(' es Salaam', ''),
    ]),
    er: u.er > 0 ? plainPercent(u.er) : null,
    verified: u.badge,
    height: height,
    onTap: () => userActions(context, u),
    button: RoundBtn(
      u.featured ? KIcons.starFill : KIcons.star,
      () => _feature(context, u),
      label: u.featured
          ? 'Remove ${u.name} from Discover'
          : 'Feature ${u.name} on Discover',
      onPhoto: true,
      fg: u.featured ? Brand.green : null,
      iconSize: 20,
    ),
  );
}

/// 34200 becomes 34.2K.
String readable(int v) => v < 1000
    ? '$v'
    : '${(v / 1000).toStringAsFixed(1).replaceFirst('.0', '')}K';
