import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_admin.dart';
import '../../../../domain/models/admin.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/admin_repository.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../../account/views/invite_views.dart';
import 'admin_kit.dart';

AdminRepository _repo(BuildContext c) => c.read<AdminRepository>();

int _sum(Iterable<int> x) => x.fold(0, (a, b) => a + b);

class FundsView extends StatelessWidget {
  const FundsView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<ProjectFund>(
    title: 'Project funds',
    what: 'Projects',
    load: _repo(context).funds,
    placeholder: SampleAdmin.funds,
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
      FundStage.released => 'December',
    },
    wallet: (context, all) {
      int of(FundStage s) =>
          _sum(all.where((f) => f.stage == s).map((f) => f.amount));
      return [
        const BalanceBlock('Held by Krietas now', 8400000, size: 40),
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
    load: _repo(context).funds,
    placeholder: SampleAdmin.funds.first,
    find: (f) => f.id == id,
    builder: (context, f, _) {
      final split = CreatorSplit(f.amount);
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
            Fact('Platform fee (5%)', tsh(split.fee)),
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
              () => context.push('/a/chats/${f.creator.toLowerCase()}'),
              kind: BtnKind.light,
            ),
        ],
      );
    },
  );

  Future<void> _release(
    BuildContext context,
    ProjectFund f,
    CreatorSplit split,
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
                ? 'This project is disputed. Releasing settles it for ${f.creator} and ${f.brand} can’t get the money back.'
                : 'It goes to ${f.creator}’s balance. This can’t be undone.',
            r(14),
            color: sheet.k.muted,
          ),
          KCard([
            Fact('Project funds', tsh(f.amount)),
            Fact('Platform fee (5%)', '− ${tsh(split.fee)}'),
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
    }
    if (context.mounted) context.pushReplacement('/a/funds/${f.id}/released');
  }
}

class FundReleasedView extends StatelessWidget {
  const FundReleasedView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<ProjectFund>(
    load: _repo(context).funds,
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
      final split = CreatorSplit(f.amount);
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
          ('Platform fee (5%)', '− ${tsh(split.fee)}'),
          ('Campaign', f.title),
          if (f.decision.isNotEmpty) ('Decision', f.decision),
          ('Date', '27 Dec 2026, 16:30'),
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
    chips: {
      'Pending': (p) => p.status == MoveStatus.pending,
      'Paid': (p) => p.status == MoveStatus.done,
      'Rejected': (p) => p.status == MoveStatus.rejected,
      'All': (_) => true,
    },
    group: (p) => p.day,
    wallet: (context, all) {
      final open = all.where((p) => p.status == MoveStatus.pending);
      return [
        BalanceBlock(
          'Waiting for you',
          _sum(open.map((p) => p.amount)),
          size: 40,
        ),
        Row(
          spacing: 8,
          children: [
            WalletTile(
              KIcons.clock,
              open.length == 1 ? '1 request' : '${open.length} requests',
              'To review',
            ),
            const WalletTile(KIcons.check, 'TSH 21M', 'Paid out'),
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
    load: _repo(context).payouts,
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
          if (open)
            Center(
              child: KText(
                p.left == 0
                    ? 'This is the full balance'
                    : '${tsh(p.left)} stays in the balance',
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
              _ => (Stage.done, 'Paid', when),
            },
          ]),
        ],
        footer: [
          if (open)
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
                  child: Btn('Approve payout', () => _approve(context, p)),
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
    label: 'Reason shown to the creator',
    hint: 'The name on this ${p.network} number does not match your NIDA name.',
    action: 'Reject',
    onDone: (_) =>
        _end(context, p.at(MoveStatus.rejected), 'Withdrawal rejected'),
  );

  Future<void> _end(BuildContext context, PayoutRequest p, String done) async {
    await _repo(context).savePayout(p);
    if (!context.mounted) return;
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
        const Fact('Payout fee', 'TSH 0'),
        Fact('${p.name} receives', tsh(p.amount)),
      ]),
      Btn('Send with Snippe', () async {
        Navigator.pop(sheet);
        await _repo(context).savePayout(p.at(MoveStatus.done));
        if (context.mounted) {
          context.pushReplacement('/a/withdrawals/${p.id}/sent');
        }
      }),
      Btn('I paid it myself', () {
        Navigator.pop(sheet);
        _markPaid(context, p);
      }, kind: BtnKind.dark),
      Btn('Cancel', () => Navigator.pop(sheet), kind: BtnKind.light),
    ]),
  );

  void _markPaid(BuildContext context, PayoutRequest p) {
    var reference = '';
    showSheet(
      context,
      'Mark as paid',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'Add the reference from the mobile money message or the bank.',
            r(14),
            color: sheet.k.muted,
          ),
          Field(
            'Payment reference',
            hint: 'RKL8M2Q7XT',
            onChanged: (v) => set(() => reference = v),
          ),
          Field(
            'Note for the team (optional)',
            lines: 3,
            hint: 'Paid from the ${p.network} business line.',
          ),
          Btn('Mark as paid', () {
            Navigator.pop(sheet);
            _end(context, p.at(MoveStatus.done), 'Marked as paid');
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
    load: _repo(context).payouts,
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
          ('Payout fee', 'TSH 0'),
          ('Date', '27 Dec 2026, 09:30'),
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
  const PlatformMovesView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<PlatformMove>(
    title: 'Transactions',
    what: 'Transactions',
    load: _repo(context).moves,
    placeholder: SampleAdmin.moves,
    hint: 'User, campaign, phone or reference',
    text: (m) => '${m.name} ${m.campaign} ${m.phone} ${m.id}',
    group: (m) => m.day,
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
      ],
      'Method': [
        anyOf('Any'),
        for (final n in const ['M-Pesa', 'Mixx', 'Airtel'])
          only(n, (m) => m.network == n),
      ],
      'When': [
        anyOf('This month'),
        only('Today', (m) => m.day == 'Today'),
        anyOf('This week'),
      ],
    },
    action: RoundBtn(
      KIcons.download,
      () async {
        final moves = await _repo(context).moves();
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
    wallet: (context, all) => const [
      BalanceBlock('Moved this month', 31000000, size: 40),
      CurveChart(
        [
          ('Jul', .2),
          ('Aug', .34),
          ('Sep', .3),
          ('Oct', .52),
          ('Nov', .64),
          ('Dec', .92),
        ],
        'TSH 31M',
        color: Brand.green,
        dot: Colors.white,
      ),
      Row(
        spacing: 8,
        children: [
          WalletTile(KIcons.arrowDownLeft, 'TSH 19.6M', 'Money in'),
          WalletTile(KIcons.arrowUpRight, 'TSH 11.4M', 'Money out'),
        ],
      ),
    ],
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
              ),
            ),
            if (failed)
              RowEnd(
                groupDigits(m.amount),
                const StatusBadge('Failed', Tone.bad),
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
  final failed = m.status == MoveStatus.rejected;
  showSheet(context, null, (sheet) {
    void leave(VoidCallback run) {
      Navigator.pop(sheet);
      run();
    }

    return VStack(18, [
      Row(
        children: [
          Expanded(child: KText(tsh(m.amount), h(32))),
          failed ? const StatusBadge('Failed', Tone.bad) : const CheckDot(),
        ],
      ),
      KCard([
        Fact('User', m.name),
        if (m.campaign.isNotEmpty) Fact('Campaign', m.campaign),
        Fact('For', m.what),
        Fact('Phone', m.phone),
        Fact('Method', m.network),
        const Fact('Provider', 'Snippe'),
        Fact(failed ? 'Tried' : 'Paid', m.date),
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
        'Check with Snippe',
        () => leave(
          () => toast(
            context,
            'Payment checked: ${failed ? 'failed' : 'completed'}',
          ),
        ),
        kind: BtnKind.light,
      ),
      Btn(
        'Delete record',
        () => leave(() async {
          final yes = await confirm(
            context,
            title: 'Delete this record?',
            sub: 'Only the record goes. No money moves. This can’t be undone.',
            action: 'Delete',
            quiet: true,
          );
          if (!yes || !context.mounted) return;
          await _repo(context).deleteMove(m.id);
          if (context.mounted) toast(context, 'Record deleted');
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
    const Center(child: Wordmark(height: 26)),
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
    SmallBars(
      bars,
      tip,
      inactiveOutline: Theme.brightnessOf(context) == Brightness.dark
          ? Brand.leaf
          : null,
    ),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        KText(from, r(12), color: Colors.black),
        KText('27 Dec', r(12), color: Colors.black),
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

  static const _periods = [
    (
      total: 1385000,
      bars: [.55, .75, .9, .82, 1.0],
      tip: '345K',
      from: '1 Dec',
      parts: [840000, 285000, 260000, 0],
    ),
    (
      total: 5940000,
      bars: [.35, .42, .55, .6, .78, 1.0],
      tip: '1.39M',
      from: '1 Jul',
      parts: [3610000, 1240000, 1090000, 0],
    ),
    (
      total: 9260000,
      bars: [.2, .24, .3, .36, .44, .52, .6, .7, .84, 1.0],
      tip: '1.39M',
      from: '1 Mar',
      parts: [5720000, 1930000, 1610000, 0],
    ),
  ];

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _repo(context).moves,
    placeholder: SampleAdmin.moves,
    builder: (context, moves, loader) {
      final p = _periods[_i];
      PlatformMove? find(String id) =>
          moves.where((m) => m.id == id).firstOrNull;
      return KPage(
        title: 'Platform earnings',
        onBack: () => goBack(context, '/a'),
        onRefresh: loader.load,
        children: [
          Pills(
            const ['This month', '6 months', 'All time'],
            _i,
            (i) => setState(() => _i = i),
            offBg: context.k.card,
          ),
          BarsCard(
            'Platform earnings',
            MoneyText(p.total, size: 40, color: Colors.black),
            p.bars,
            p.tip,
            p.from,
          ),
          KCard(title: 'Where it comes from', gap: 16, [
            for (final (i, (icon, name, sub)) in const [
              (KIcons.wallet, 'Project funding fee', '10% paid by brands'),
              (KIcons.moneySend, 'Platform fee', '5% of creator payouts'),
              (KIcons.verified, 'Verified badge', 'Creators and brands'),
              (KIcons.card, 'Platform checkout fee', 'Off right now'),
            ].indexed)
              ValueRow(icon, name, sub, tsh(p.parts[i])),
          ]),
          RowsCard(title: 'Waiting to be earned', lines: false, [
            LinkRow(
              '3 projects not funded',
              sub: 'Accepted by brands · TSH 135,000 in fees',
              icon: KIcons.wallet,
              onTap: () => context.push('/a/applications'),
            ),
            LinkRow(
              '8 people without the badge',
              sub: 'Identity approved · TSH 80,000',
              icon: KIcons.verified,
              onTap: () => context.push('/a/users'),
            ),
          ]),
          KCard(gap: 16, [
            SectionTitle(
              'Latest',
              onAll: () => context.push('/a/transactions'),
            ),
            for (final (id, icon, title, sub, v) in const [
              (
                't1',
                KIcons.wallet,
                'Ramadan breakfast stories',
                'Project funding fee · Azania Foods',
                '+ 45,000',
              ),
              (
                't3',
                KIcons.verified,
                'Alice',
                'Verified badge · Airtel Money',
                '+ 10,000',
              ),
            ])
              Tap(
                label: title,
                onTap: find(id) == null
                    ? null
                    : () => showPlatformMove(context, find(id)!),
                child: ValueRow(icon, title, sub, v),
              ),
          ]),
          KCard(title: 'Not counted yet', [
            const Fact('Platform fee on held projects', 'TSH 420,000'),
            const Fact('Held for projects', 'TSH 8,400,000'),
            KText(
              'Platform fees count when a payout is released. Held money belongs to creators.',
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
