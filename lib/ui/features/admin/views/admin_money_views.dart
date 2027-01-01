import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_admin.dart';
import '../../../../data/services/sample_admin_numbers.dart';
import '../../../../domain/models/admin.dart';
import '../../../../domain/models/admin_numbers.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/admin_repository.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../../account/views/invite_views.dart';
import '../../money/views/unused_money_views.dart';
import 'admin_kit.dart';

AdminRepository _repo(BuildContext c) => c.read<AdminRepository>();

int _sum(Iterable<int> x) => x.fold(0, (a, b) => a + b);

typedef _Split = ({int fee, int receives, String percent});

/// What was really kept, or what today’s fee would keep.
_Split _split(ProjectFund f) {
  final fee = f.fee ?? CreatorSplit(f.amount).fee;
  return (
    fee: fee,
    receives: f.amount - fee,
    percent: plainPercent(
      f.fee == null || f.amount == 0
          ? CreatorSplit.percent
          : fee * 100 / f.amount,
    ),
  );
}

class FundsView extends StatelessWidget {
  const FundsView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<ProjectFund>(
    title: 'Project funds',
    what: 'Projects',
    load: _repo(context).funds,
    placeholder: SampleAdmin.funds,
    asks: const {
      'Held': {'stage': 'held'},
      'Released': {'stage': 'released'},
      'Disputed': {'stage': 'disputed'},
    },
    chips: {
      'Held': (f) =>
          f.stage == FundStage.waiting || f.stage == FundStage.progress,
      'Released': (f) => f.stage == FundStage.released,
      'Disputed': (f) => f.stage == FundStage.disputed,
    },
    group: (f) => switch (f.stage) {
      FundStage.waiting => 'Waiting for approval',
      FundStage.progress => 'Work in progress',
      FundStage.disputed => 'Needs a decision',
      FundStage.released =>
        isSample(context)
            ? 'December'
            : f.closed.isEmpty
            ? 'Released'
            : f.closed,
    },
    wallet: (context, all) {
      int of(FundStage s) => all.sum(
        s.name,
        (all) => _sum(all.where((f) => f.stage == s).map((f) => f.amount)),
      );
      return [
        BalanceBlock(
          'Held by Krietas now',
          isSample(context)
              ? 8400000
              : of(FundStage.waiting) +
                    of(FundStage.progress) +
                    of(FundStage.disputed),
          size: 40,
        ),
        Row(
          spacing: 8,
          children: [
            WalletTile(KIcons.clock, tsh(of(FundStage.waiting)), 'To release'),
            WalletTile(KIcons.flag, tsh(of(FundStage.disputed)), 'Disputed'),
          ],
        ),
      ];
    },
    row: (context, f) => LinkRow(
      f.title,
      small: true,
      sub: '${f.brand} → ${f.creator}',
      photo: f.photo,
      trailing: RowEnd(tsh(f.amount), switch (f.stage) {
        FundStage.disputed => const StatusBadge('Disputed', Tone.bad),
        FundStage.released => const StatusBadge('Released', Tone.quiet),
        _ => const StatusBadge('Held', Tone.good),
      }),
      onTap: () => context.push('/a/funds/${f.id}'),
    ),
  );
}

class FundView extends StatelessWidget {
  const FundView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<ProjectFund>(
    load: () async => [?await _repo(context).oneFund(id)],
    placeholder: SampleAdmin.funds.first,
    find: (f) => f.id == id,
    builder: (context, f, _) {
      final split = _split(f);
      final total = FundingTotal(f.amount);
      final released = f.stage == FundStage.released;
      final ready = f.canRelease;
      return MoneyPage(
        title: 'Project fund',
        wallet: [
          FromTo(
            from: Party(
              KIcons.wallet,
              'Paid by',
              f.brand,
              trailing: Photo.round(f.brandPhoto, 42),
            ),
            to: Party(
              KIcons.wallet,
              'For',
              f.creator,
              trailing: Photo.round(f.creatorPhoto, 42),
            ),
          ),
          Center(child: MoneyText(f.amount)),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x298FF466),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  KIcon(
                    released ? KIcons.check : KIcons.shieldTick,
                    size: 14,
                    color: Brand.green,
                  ),
                  KText(
                    released ? 'Paid to the creator' : 'Held by Krietas',
                    b(12),
                    color: Brand.green,
                  ),
                ],
              ),
            ),
          ),
        ],
        sheet: [
          KCard(title: released ? 'What was paid' : 'If you release now', [
            Fact('${f.creator} receives', tsh(split.receives)),
            Fact('Platform fee (${split.percent})', tsh(split.fee)),
          ]),
          if (f.paid != 0)
            KCard(title: 'Paid by the brand', [
              Fact('Project price', tsh(f.amount)),
              Fact(
                'Project funding fee',
                tsh(f.fundingFee ?? total.fundingFee),
              ),
              Fact('Checkout fee', tsh(f.checkoutFee ?? total.checkoutFee)),
              Fact('Total', tsh(f.paid ?? total.total)),
            ]),
          Timeline([
            (Stage.done, 'Funded', f.funded),
            if (f.submitted.isEmpty)
              (Stage.now, 'Work submitted', 'Not sent yet')
            else
              (Stage.done, 'Work submitted', f.submitted),
            (
              released
                  ? Stage.done
                  : ready
                  ? Stage.now
                  : Stage.later,
              'Release',
              switch (f.stage) {
                FundStage.waiting => 'Waiting for approval',
                FundStage.progress => 'After the work is approved',
                FundStage.disputed => 'Needs a decision',
                FundStage.released => 'Released',
              },
            ),
          ]),
        ],
        footer: [
          if (ready)
            Btn('Release payout', () => _release(context, f, split))
          else
            Btn(
              'Message ${f.creator}',
              () => context.push(
                '/a/chats/${f.creatorId.isEmpty ? f.creator.toLowerCase() : f.creatorId}',
              ),
              kind: BtnKind.light,
            ),
        ],
      );
    },
  );

  Future<void> _release(
    BuildContext context,
    ProjectFund f,
    _Split split,
  ) async {
    final disputed = f.stage == FundStage.disputed;
    var decision = '';
    final yes = await showSheet<bool>(
      context,
      'Release ${tsh(split.receives)}?',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            disputed
                ? 'This is disputed. ${f.brand} can’t get the money back.'
                : 'It goes to ${f.creator}’s balance. This can’t be undone.',
            r(14),
            color: sheet.k.muted,
          ),
          KCard([
            Fact('Project funds', tsh(f.amount)),
            Fact('Platform fee (${split.percent})', '− ${tsh(split.fee)}'),
            Fact('${f.creator} receives', tsh(split.receives)),
          ]),
          if (disputed)
            Field(
              'Your decision',
              lines: 3,
              hint: 'The work matches the brief after the second version.',
              onChanged: (v) => set(() => decision = v.trim()),
            ),
          Btn(
            'Release payout',
            () => Navigator.pop(sheet, true),
            enabled: !disputed || decision.length > 2,
          ),
          Btn('Cancel', () => Navigator.pop(sheet), kind: BtnKind.light),
        ]),
      ),
    );
    if (yes != true || !context.mounted) return;
    try {
      await _repo(context)
          .saveFund(f.at(FundStage.released, decision: decision));
    } on StateError {
      if (context.mounted) {
        toast(context, 'Not released. This project has changed.');
      }
      return;
    } on ApiException {
      return;
    } on OfflineException {
      return;
    }
    if (context.mounted) context.pushReplacement('/a/funds/${f.id}/released');
  }
}

class FundReleasedView extends StatelessWidget {
  const FundReleasedView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<ProjectFund>(
    load: () async {
      final repo = _repo(context);
      return [
        ?await repo.oneFund(id),
        ...await repo.funds((ask: const {'stage': 'waiting'}, page: 1)),
      ];
    },
    placeholder: SampleAdmin.funds.first,
    find: (f) => f.id == id,
    builder: (context, f, all) {
      if (f.stage != FundStage.released) {
        return NotDoneYet(
          title: 'Not released yet',
          sub: 'The money for this project is still held by Krietas.',
          action: 'See the project fund',
          route: '/a/funds/$id',
        );
      }
      final split = _split(f);
      final next = all
          .where((x) => x.id != id && x.stage == FundStage.waiting)
          .firstOrNull;
      return MoneyResult(
        value: split.receives,
        sub: 'Now in ${f.creator}’s balance',
        ticketLabel: 'To',
        ticketTitle: f.creator,
        rows: [
          ('Project funds', tsh(f.amount)),
          ('Platform fee (${split.percent})', '− ${tsh(split.fee)}'),
          ('Campaign', f.title),
          if (f.decision.isNotEmpty) ('Decision', f.decision),
          if (isSample(context))
            ('Date', '27 Dec 2026, 16:30')
          else if (f.closed.isNotEmpty)
            ('Date', f.closed),
        ],
        buttons: [
          Btn(
            next == null ? 'See project funds' : 'Next project fund',
            () => context.pushReplacement(
              next == null ? '/a/funds' : '/a/funds/${next.id}',
            ),
          ),
          Btn('Done', () => context.go('/a'), kind: BtnKind.onDark),
        ],
      );
    },
  );
}

class PayoutsView extends StatelessWidget {
  const PayoutsView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<PayoutRequest>(
    title: 'Withdrawals',
    what: 'Withdrawals',
    load: _repo(context).payouts,
    placeholder: SampleAdmin.payouts,
    asks: const {
      'Pending': {'status': 'pending'},
      'Paid': {'status': 'done'},
      'Rejected': {'status': 'failed'},
    },
    chips: {
      'Pending': (p) => p.status == MoveStatus.pending,
      'Paid': (p) => p.status == MoveStatus.done,
      'Rejected': (p) => p.status == MoveStatus.rejected,
      'All': (_) => true,
    },
    group: (p) => p.day,
    wallet: (context, all) {
      Iterable<PayoutRequest> open(List<PayoutRequest> all) =>
          all.where((p) => p.status == MoveStatus.pending);
      final waiting = all.sum('waiting', (all) => open(all).length);
      return [
        BalanceBlock(
          'Waiting for you',
          all.sum(
            'waiting_amount',
            (all) => _sum(open(all).map((p) => p.amount)),
          ),
          size: 40,
        ),
        Row(
          spacing: 8,
          children: [
            WalletTile(
              KIcons.clock,
              waiting == 1 ? '1 request' : '$waiting requests',
              'To review',
            ),
            WalletTile(
              KIcons.wallet,
              'Our wallet',
              'Unused money',
              onTap: () => context.push(unusedRoute(Role.admin)),
            ),
          ],
        ),
      ];
    },
    row: (context, p) => Tap(
      label: '${p.name}, ${tsh(p.amount)}',
      onTap: () => context.push('/a/withdrawals/${p.id}'),
      child: Row(
        spacing: 12,
        children: [
          MoneyIcon(
            photo: p.photo,
            incoming: false,
            failed: p.status == MoveStatus.rejected,
          ),
          Expanded(
            child: TitleSub(
              p.name,
              p.time.isEmpty ? p.network : '${p.network} · ${p.time}',
              size: 15,
              subSize: 12,
              brief: true,
            ),
          ),
          RowEnd(tsh(p.amount), switch (p.status) {
            MoveStatus.pending => const StatusBadge('Pending', Tone.wait),
            MoveStatus.rejected => const StatusBadge('Rejected', Tone.quiet),
            _ => const StatusBadge('Paid', Tone.good),
          }),
        ],
      ),
    ),
  );
}

class PayoutView extends StatelessWidget {
  const PayoutView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<PayoutRequest>(
    load: () async => [?await _repo(context).onePayout(id)],
    placeholder: SampleAdmin.payouts.first,
    find: (p) => p.id == id,
    builder: (context, p, _) {
      final open = p.status == MoveStatus.pending;
      final when = p.time.isEmpty ? p.day : '${p.day}, ${p.time}';
      return MoneyPage(
        title: 'Withdrawal',
        wallet: [
          FromTo(
            from: Party(
              KIcons.wallet,
              'From',
              p.name,
              trailing: Photo.round(p.photo, 42),
            ),
            to: Party(KIcons.mobile, 'To ${p.network}', p.phone),
          ),
          Center(child: MoneyText(p.amount)),
          if (open && p.left != null)
            Center(
              child: KText(
                p.left == 0
                    ? 'This is the full balance'
                    : '${tsh(p.left!)} stays in the balance',
                r(13),
                color: const Color(0xA6FFFFFF),
              ),
            ),
        ],
        sheet: [
          Timeline([
            (Stage.done, 'Requested', when),
            (Stage.done, 'Identity checked', p.checked),
            switch (p.status) {
              MoveStatus.pending when !p.canDecide => (
                Stage.now,
                'Sending',
                'Snippe is sending the money',
              ),
              MoveStatus.pending when p.agreed => (
                Stage.now,
                'Send the money',
                'Approved, not paid yet',
              ),
              MoveStatus.pending => (
                Stage.now,
                'Approve payout',
                'Waiting for you',
              ),
              MoveStatus.rejected => (
                Stage.now,
                'Rejected',
                'The money went back to the balance',
              ),
              _ => (Stage.done, 'Paid', p.closed.isEmpty ? when : p.closed),
            },
          ]),
        ],
        footer: [
          if (open && p.canDecide)
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Btn(
                    'Reject',
                    () => _reject(context, p),
                    kind: BtnKind.danger,
                  ),
                ),
                Expanded(
                  child: p.agreed
                      ? Btn('Mark as paid', () => _markPaid(context, p))
                      : Btn('Approve payout', () => _approve(context, p)),
                ),
              ],
            ),
        ],
      );
    },
  );

  void _reject(BuildContext context, PayoutRequest p) => askText(
    context,
    title: 'Reject this withdrawal?',
    sub: 'The ${tsh(p.amount)} goes back to ${p.name}’s balance.',
    label: 'Reason they will see',
    hint: 'The name on this ${p.network} number does not match your NIDA name.',
    action: 'Reject',
    onDone: (reason) => _end(
      context,
      _repo(context).savePayout(p.at(MoveStatus.rejected), reason: reason),
      'Withdrawal rejected',
    ),
  );

  Future<void> _end(
    BuildContext context,
    Future<void> work,
    String done,
  ) async {
    if (!await worked(work) || !context.mounted) return;
    toast(context, done);
    goBack(context, '/a/withdrawals');
  }

  void _approve(BuildContext context, PayoutRequest p) => showSheet(
    context,
    'Approve ${tsh(p.amount)}?',
    (sheet) => VStack(18, [
      KText(
        'To ${p.name}, ${p.network} ${p.phone}.',
        r(14),
        color: sheet.k.muted,
      ),
      KCard([
        Fact('Amount', tsh(p.amount)),
        const Fact('Payout fee', 'TZS 0'),
        Fact('${p.name} receives', tsh(p.amount)),
      ]),
      if (isSample(context))
        Btn('Send with Snippe', () async {
          Navigator.pop(sheet);
          await _repo(context).savePayout(p.at(MoveStatus.done));
          if (context.mounted) {
            context.pushReplacement('/a/withdrawals/${p.id}/sent');
          }
        })
      else ...[
        KText(
          'No money moves yet. Another admin sends it.',
          r(14),
          color: sheet.k.muted,
        ),
        Btn('Approve', () async {
          Navigator.pop(sheet);
          final done = await worked(
            _repo(context).savePayout(p.at(MoveStatus.done)),
          );
          if (done && context.mounted) {
            toast(context, 'Approved. Another admin can pay it now');
          }
        }),
      ],
      if (isSample(context))
        Btn('I paid it myself', () {
          Navigator.pop(sheet);
          _markPaid(context, p);
        }, kind: BtnKind.dark),
      Btn('Cancel', () => Navigator.pop(sheet), kind: BtnKind.light),
    ]),
  );

  void _markPaid(BuildContext context, PayoutRequest p) {
    var reference = '', note = '';
    showSheet(
      context,
      'Mark as paid',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText('Add the payment reference.', r(14), color: sheet.k.muted),
          Field(
            'Payment reference',
            hint: 'RKL8M2Q7XT',
            onChanged: (v) => set(() => reference = v),
          ),
          Field(
            'Note for the team (optional)',
            lines: 3,
            hint: 'Paid from the ${p.network} business line.',
            onChanged: (v) => note = v,
          ),
          Btn('Mark as paid', () {
            Navigator.pop(sheet);
            _end(
              context,
              _repo(context).markPaid(p, reference.trim(), note.trim()),
              'Marked as paid',
            );
          }, enabled: reference.trim().length > 3),
        ]),
      ),
    );
  }
}

class PayoutSentView extends StatelessWidget {
  const PayoutSentView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<PayoutRequest>(
    load: () async {
      final repo = _repo(context);
      return [
        ?await repo.onePayout(id),
        ...await repo.payouts((ask: const {'status': 'pending'}, page: 1)),
      ];
    },
    placeholder: SampleAdmin.payouts.first,
    find: (p) => p.id == id,
    builder: (context, p, all) {
      if (p.status != MoveStatus.done) {
        return NotDoneYet(
          title: 'Not sent',
          sub: 'No money left Krietas for this withdrawal.',
          action: 'See the withdrawal',
          route: '/a/withdrawals/$id',
        );
      }
      final next = all
          .where((x) => x.id != id && x.status == MoveStatus.pending)
          .firstOrNull;
      return MoneyResult(
        value: p.amount,
        sub: 'On its way to ${p.name} now',
        ticketLabel: 'To',
        ticketTitle: p.name,
        rows: [
          ('Sent to', '${p.network} ${p.phone}'),
          ('Payout fee', 'TZS 0'),
          if (isSample(context))
            ('Date', '27 Dec 2026, 09:30')
          else if (p.closed.isNotEmpty)
            ('Date', p.closed),
          ('Status', 'Sent'),
        ],
        buttons: [
          Btn(
            next == null ? 'See withdrawals' : 'Next withdrawal',
            () => context.pushReplacement(
              next == null ? '/a/withdrawals' : '/a/withdrawals/${next.id}',
            ),
          ),
          Btn('Done', () => context.go('/a'), kind: BtnKind.onDark),
        ],
      );
    },
  );
}

class PlatformMovesView extends StatelessWidget {
  PlatformMovesView({super.key});

  /// Null until the server has said them.
  final _figures = ValueNotifier<PlatformNumbers?>(null);

  static bool _within(PlatformMove m, int days) =>
      m.at == null || DateTime.now().difference(m.at!).inDays < days;

  @override
  Widget build(BuildContext context) => AdminList<PlatformMove>(
    title: 'Transactions',
    what: 'Transactions',
    load: (search) async {
      // The figures on top come with the list.
      final repo = _repo(context);
      if (_figures.value == null || search.ask.isEmpty && search.page == 1) {
        try {
          _figures.value = await repo.numbers();
        } on Exception {
          // The list is what matters here.
        }
      }
      return repo.moves(search);
    },
    placeholder: SampleAdmin.moves,
    hint: 'User, campaign, phone or reference',
    text: (m) => '${m.name} ${m.campaign} ${m.phone} ${m.id}',
    group: (m) => m.day,
    asks: const {
      'Completed': {'status': 'done'},
      'Pending': {'status': 'pending'},
      'Failed': {'status': 'failed'},
      'Funding': {'kind': 'funding'},
      'Payouts': {'kind': 'payout'},
      'Badges': {'kind': 'badge'},
      'Create and earn': {'kind': 'earn'},
      'M-Pesa': {'network': 'mpesa'},
      'Mixx': {'network': 'mixx'},
      'Airtel': {'network': 'airtel'},
      'Today': {'days': 1},
      'This week': {'days': 7},
      'This month': {'days': 31},
    },
    chips: {
      'All': (_) => true,
      'Completed': (m) => m.status == MoveStatus.done,
      'Pending': (m) => m.status == MoveStatus.pending,
      'Failed': (m) => m.status == MoveStatus.rejected,
    },
    filters: {
      'Type': [
        anyOf('All'),
        only('Funding', (m) => m.type == MoneyType.funding),
        only('Payouts', (m) => m.type == MoneyType.payout),
        only('Badges', (m) => m.type == MoneyType.badge),
        only('Create and earn', (m) => m.type == MoneyType.earn),
      ],
      'Method': [
        anyOf('Any'),
        for (final n in const ['M-Pesa', 'Mixx', 'Airtel'])
          only(n, (m) => m.network.startsWith(n)),
      ],
      'When': [
        anyOf('Any time'),
        only('Today', (m) => m.day == 'Today'),
        only('This week', (m) => _within(m, 7)),
        only('This month', (m) => _within(m, 31)),
      ],
    },
    action: RoundBtn(
      KIcons.download,
      () async {
        final repo = _repo(context);
        final moves = <PlatformMove>[];
        try {
          for (var page = 1; ; page++) {
            final next = await repo.moves((
              ask: const {'limit': 100},
              page: page,
            ));
            moves.addAll(next);
            if (!next.more) break;
          }
        } on Exception {
          // Half a statement would look like all of it.
          if (context.mounted) toast(context, 'That didn’t load. Try again.');
          return;
        }
        if (!context.mounted) return;
        await savePdf(
          context,
          file: 'krietas-transactions.pdf',
          title: 'Transactions',
          subtitle: 'All ${moves.length} transactions on record',
          rows: [
            for (final m in moves)
              (
                '${m.date} · ${m.name} · ${m.what}',
                '${tsh(m.amount)} · ${_said(m.status)}',
              ),
          ],
          done: 'Downloaded',
        );
      },
      label: 'Download',
      glass: true,
      bg: Brand.glassOnDark,
      fg: Colors.white,
    ),
    wallet: (context, all) {
      final n =
          _figures.value ??
          (Skeleton.of(context) ? SampleNumbers.platform : null);
      if (n == null) {
        return [
          KText(
            'The totals didn’t load. Pull down to try again.',
            r(14),
            color: Colors.white,
            align: TextAlign.center,
          ),
        ];
      }
      final now = n.moved.lastOrNull?.$2 ?? 0;
      final heights = barHeights(n.moved);
      return [
        BalanceBlock('Moved this month', now, size: 40),
        if (n.moved.length > 1)
          CurveChart(
            [
              for (final (i, (month, _)) in n.moved.indexed)
                (month, heights[i] * .92),
            ],
            'TZS ${short(now)}',
            color: Brand.green,
            dot: Colors.white,
          ),
        Row(
          spacing: 8,
          children: [
            WalletTile(
              KIcons.arrowDownLeft,
              'TZS ${short(n.movedIn)}',
              'Money in',
            ),
            WalletTile(
              KIcons.arrowUpRight,
              'TZS ${short(n.movedOut)}',
              'Money out',
            ),
          ],
        ),
      ];
    },
    row: (context, m) {
      final failed = m.status == MoveStatus.rejected;
      final incoming = m.type != MoneyType.payout;
      return Tap(
        label: '${m.name}, ${tsh(m.amount)}',
        onTap: () => showPlatformMove(context, m),
        child: Row(
          spacing: 12,
          children: [
            MoneyIcon(photo: m.photo, incoming: incoming, failed: failed),
            Expanded(
              child: TitleSub(
                m.name,
                '${m.what} · ${m.network}',
                size: 15,
                subSize: 12,
                brief: true,
              ),
            ),
            if (failed)
              RowEnd(
                groupDigits(m.amount),
                const StatusBadge('Failed', Tone.bad),
              )
            else if (m.status == MoveStatus.pending)
              RowEnd(
                groupDigits(m.amount),
                const StatusBadge('Pending', Tone.wait),
              )
            else
              Row(
                spacing: 8,
                children: [
                  KText(
                    '${incoming ? '+' : '−'} ${groupDigits(m.amount)}',
                    b(15),
                    color: incoming ? context.k.tintText : null,
                  ),
                  const CheckDot(),
                ],
              ),
          ],
        ),
      );
    },
  );
}

void showPlatformMove(BuildContext context, PlatformMove m) {
  showSheet(context, null, (sheet) {
    void leave(VoidCallback run) {
      Navigator.pop(sheet);
      run();
    }

    return VStack(18, [
      Row(
        children: [
          Expanded(child: KText(tsh(m.amount), h(32))),
          switch (m.status) {
            MoveStatus.rejected => const StatusBadge('Failed', Tone.bad),
            MoveStatus.pending => const StatusBadge('Pending', Tone.wait),
            MoveStatus.done => const CheckDot(),
          },
        ],
      ),
      KCard([
        Fact('User', m.name),
        if (m.campaign.isNotEmpty) Fact('Campaign', m.campaign),
        Fact('For', m.what),
        Fact('Phone', m.phone),
        Fact('Method', m.network),
        const Fact('Provider', 'Snippe'),
        Fact(switch (m.status) {
          MoveStatus.rejected => 'Tried',
          MoveStatus.pending => 'Started',
          MoveStatus.done => 'Paid',
        }, m.date),
      ]),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: Btn(
              'Receipt',
              () => leave(() => _receipt(context, m)),
              kind: BtnKind.outline,
            ),
          ),
          Expanded(
            child: Btn(
              'Full record',
              () => leave(() => context.push(m.record)),
              kind: BtnKind.dark,
            ),
          ),
        ],
      ),
      Btn(
        'Delete record',
        () => leave(() async {
          final yes = await confirm(
            context,
            title: 'Delete this record?',
            sub: 'No money moves. This can’t be undone.',
            action: 'Delete',
            quiet: true,
          );
          if (!yes || !context.mounted) return;
          final done = await worked(_repo(context).deleteMove(m.id));
          if (done && context.mounted) toast(context, 'Record deleted');
        }),
        kind: BtnKind.danger,
      ),
    ]);
  });
}

String _said(MoveStatus s) => switch (s) {
  MoveStatus.pending => 'Pending',
  MoveStatus.rejected => 'Failed',
  _ => 'Completed',
};

void _receipt(BuildContext context, PlatformMove m) => showSheet(
  context,
  null,
  (sheet) => VStack(18, [
    KText(tsh(m.amount), h(40)),
    KCard([
      Fact(m.type == MoneyType.payout ? 'Paid to' : 'Paid by', m.name),
      Fact('For', m.what),
      Fact('Paid with', m.network),
      Fact('Date', m.date),
    ]),
    Btn('Download PDF', () {
      Navigator.pop(sheet);
      savePdf(
        context,
        file: 'krietas-receipt-${m.id}.pdf',
        title: 'Receipt',
        subtitle: tsh(m.amount),
        rows: [
          (m.type == MoneyType.payout ? 'Paid to' : 'Paid by', m.name),
          ('For', m.what),
          ('Paid with', m.network),
          ('Date', m.date),
          ('Status', _said(m.status)),
        ],
        done: 'Receipt saved',
      );
    }),
  ]),
);

/// A small icon, words and a value at the end. Used inside number cards.
class ValueRow extends StatelessWidget {
  const ValueRow(this.icon, this.title, this.sub, this.value, {super.key});

  final KIcons icon;
  final String title, sub, value;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      RowIcon(icon, height: 36),
      Expanded(child: TitleSub(title, sub, subSize: 13)),
      KText(value, b(15)),
    ],
  );
}

/// Green card with ten bars and the dates under it.
class BarsCard extends StatelessWidget {
  const BarsCard(
    this.title,
    this.value,
    this.bars,
    this.tip,
    this.from, {
    super.key,
    this.below,
  });

  final String title, tip, from;
  final Widget value;
  final List<double> bars;
  final Widget? below;

  @override
  Widget build(BuildContext context) => KCard(color: Brand.green, [
    VStack(2, align: CrossAxisAlignment.start, [
      KText(title, r(14), color: Colors.black),
      value,
    ]),
    SmallBars(bars, tip),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        KText(from, r(12), color: Colors.black),
        KText(
          isSample(context) ? '27 Dec' : shortDay(DateTime.now()),
          r(12),
          color: Colors.black,
        ),
      ],
    ),
    ?below,
  ]);
}

class PlatformEarningsView extends StatefulWidget {
  const PlatformEarningsView({super.key});

  @override
  State<PlatformEarningsView> createState() => _PlatformEarningsViewState();
}

class _PlatformEarningsViewState extends State<PlatformEarningsView> {
  int _i = 0;

  static (KIcons, String, String) _about(Fee fee) => switch (fee) {
    Fee.funding => (
      KIcons.wallet,
      'Project funding fee',
      '${plainPercent(FundingTotal.percent)} paid by brands',
    ),
    Fee.platform => (
      KIcons.moneySend,
      'Platform fee',
      '${plainPercent(CreatorSplit.percent)} of creator payouts',
    ),
    Fee.badge => (KIcons.verified, 'Verified badge', 'Creators and brands'),
    Fee.checkout => (
      KIcons.card,
      'Platform checkout fee',
      Fees.now.checkoutPercent == 0 && Fees.now.checkoutFixed == 0
          ? 'Off right now'
          : 'On every payment',
    ),
    Fee.earn => (
      KIcons.eye,
      'Create and earn',
      '${plainPercent(FundingTotal.percent)} when views are paid for',
    ),
  };

  @override
  Widget build(
    BuildContext context,
  ) => LoadPage<(PlatformNumbers, List<PlatformMove>)>(
    load: () async {
      final repo = _repo(context);
      final n = await repo.numbers();
      if (n.earnings.isEmpty) {
        throw const ApiException('The earnings didn’t load.');
      }
      final moves = await Future.wait([
        for (final x in n.latest)
          if (x.moveId case final id?) repo.oneMove(id),
      ]);
      return (n, moves.nonNulls.toList());
    },
    placeholder: (SampleNumbers.platform, SampleAdmin.moves),
    builder: (context, v, loader) {
      final (n, moves) = v;
      final names = n.earnings.keys.toList();
      final p = n.earnings[names[_i]]!;
      PlatformMove? find(String? id) =>
          id == null ? null : moves.where((m) => m.id == id).firstOrNull;
      final (projects, projectFees) = n.notFunded;
      final (people, badgeFees) = n.noBadge;
      return KPage(
        title: 'Platform earnings',
        onBack: () => goBack(context, '/a'),
        onRefresh: loader.load,
        children: [
          Pills(
            names,
            _i,
            (i) => setState(() => _i = i),
            offBg: context.k.card,
          ),
          BarsCard(
            'Platform earnings',
            MoneyText(p.total, size: 40, color: Colors.black),
            barHeights(p.bars),
            short(p.bars.lastOrNull?.$2 ?? 0),
            p.from,
          ),
          KCard(title: 'Where it comes from', gap: 16, [
            for (final fee in Fee.values)
              if (_about(fee) case (final icon, final name, final sub))
                ValueRow(icon, name, sub, tsh(p.parts[fee] ?? 0)),
          ]),
          if (projects + people > 0)
            RowsCard(title: 'Waiting to be earned', lines: false, [
              if (projects > 0)
                LinkRow(
                  projects == 1
                      ? '1 project not funded'
                      : '$projects projects not funded',
                  sub: 'Accepted by brands · ${tsh(projectFees)} in fees',
                  icon: KIcons.wallet,
                  onTap: () => context.push('/a/applications'),
                ),
              if (people > 0)
                LinkRow(
                  people == 1
                      ? '1 person without the badge'
                      : '$people people without the badge',
                  sub: 'Identity approved · ${tsh(badgeFees)}',
                  icon: KIcons.verified,
                  onTap: () => context.push('/a/users'),
                ),
            ]),
          KCard(gap: 16, [
            SectionTitle(
              'Latest',
              onAll: () => context.push('/a/transactions'),
            ),
            if (n.latest.isEmpty)
              KText('No fees yet', r(14), color: context.k.muted),
            for (final x in n.latest)
              Tap(
                label: x.title,
                onTap: find(x.moveId) == null
                    ? null
                    : () => showPlatformMove(context, find(x.moveId)!),
                child: Row(
                  spacing: 12,
                  children: [
                    // It is money of Krietas, so it shows its logo.
                    const MoneyIcon(photo: Photos.krietasMark, incoming: true),
                    Expanded(
                      child: TitleSub(
                        x.title,
                        '${_about(x.fee).$2} · ${x.who}',
                        size: 15,
                        subSize: 12,
                        brief: true,
                      ),
                    ),
                    KText(
                      '+ ${groupDigits(x.amount)}',
                      b(15),
                      color: context.k.tintText,
                    ),
                  ],
                ),
              ),
          ]),
          KCard(title: 'Not counted yet', [
            Fact('Platform fee on held projects', tsh(n.pendingFees)),
            Fact('Held for projects', tsh(n.held)),
            if (n.heldEarn > 0)
              Fact('Held for Create and earn', tsh(n.heldEarn)),
            KText(
              'Fees count when a payout is released.',
              r(13),
              color: context.k.muted,
            ),
          ]),
          RowsCard([
            LinkRow(
              'Fees',
              icon: KIcons.gear,
              onTap: () => context.push('/a/platform/fees'),
            ),
          ]),
        ],
      );
    },
  );
}
