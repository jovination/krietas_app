import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../../account/views/two_step.dart';
import '../../earn/views/earn_creator_views.dart';
import '../view_models/withdraw_view_model.dart';

/// One line of money. [withStatus] shows the badge instead of plus or minus.
class MoveRow extends StatelessWidget {
  const MoveRow(this.move, {super.key, this.withStatus = false, this.onOpen});

  final MoneyMove move;
  final bool withStatus;

  /// Opens something else than the details of a creator's money.
  final ValueChanged<MoneyMove>? onOpen;

  @override
  Widget build(BuildContext context) {
    final m = move;
    final into = m.kind.into;
    final title = m.kind == MoveKind.withdrawal && !withStatus
        ? 'Withdrawal to ${m.title}'
        : m.title;
    final failed = m.status == MoveStatus.rejected;
    // Only a withdrawal was taken from the balance before it failed.
    final sub = failed
        ? (m.kind == MoveKind.withdrawal
              ? 'Back in your balance'
              : 'Payment failed, nothing was taken')
        : [
            if (withStatus && m.time.isNotEmpty) m.time,
            m.party,
            if (!withStatus && m.time.isNotEmpty) m.time,
          ].join(' · ');
    return Tap(
      label: '$title, $sub, ${tsh(m.amount)}',
      onTap: () => onOpen == null ? showMove(context, m) : onOpen!(m),
      child: Row(
        spacing: 12,
        children: [
          MoneyIcon(
            // What was paid to Krietas shows its logo.
            photo: m.photo?.isNotEmpty == true
                ? m.photo
                : m.kind == MoveKind.payment || m.kind == MoveKind.spent
                ? Photos.krietasMark
                : null,
            incoming: into,
            failed: failed,
          ),
          Expanded(
            child: TitleSub(title, sub, size: 15, subSize: 12, brief: true),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 2,
            children: [
              KText(
                withStatus || failed
                    ? '${into ? '+ ' : ''}${tsh(m.amount)}'
                    : '${into ? '+' : '−'} ${MoneyText.group(m.amount)}',
                b(15),
                color: failed
                    ? context.k.muted
                    : into && !withStatus
                    ? context.k.tintText
                    : null,
              ),
              if (withStatus)
                switch (m.status) {
                  MoveStatus.done => StatusBadge(switch (m.kind) {
                    MoveKind.received => 'Not used',
                    MoveKind.deposit => 'Added',
                    _ => 'Paid',
                  }, Tone.good),
                  MoveStatus.pending => const StatusBadge('Pending', Tone.wait),
                  MoveStatus.rejected => StatusBadge(
                    m.kind == MoveKind.withdrawal ? 'Rejected' : 'Failed',
                    Tone.quiet,
                  ),
                },
            ],
          ),
        ],
      ),
    );
  }
}

/// Lines grouped under their day.
class MovesCard extends StatelessWidget {
  const MovesCard(
    this.moves, {
    super.key,
    this.withStatus = false,
    this.header,
    this.onOpen,
  });

  final List<MoneyMove> moves;
  final bool withStatus;
  final Widget? header;
  final ValueChanged<MoneyMove>? onOpen;

  @override
  Widget build(BuildContext context) =>
      KCard(padding: EdgeInsets.fromLTRB(20, header == null ? 18 : 6, 20, 20), [
        ?header,
        MoreList([
          for (final (i, m) in moves.indexed)
            VStack(16, [
              if (i == 0 || moves[i - 1].day != m.day)
                KText(m.day, b(12), color: context.k.muted),
              MoveRow(m, withStatus: withStatus, onOpen: onOpen),
            ]),
        ]),
      ]);
}

class NothingCard extends StatelessWidget {
  const NothingCard(this.what, {super.key});

  final String what;

  @override
  Widget build(BuildContext context) => KCard(
    padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 30),
    gap: 8,
    [
      Center(child: KText('Nothing here yet', b(18))),
      Center(
        child: KText(
          '$what with this status show here.',
          r(14),
          color: context.k.muted,
          align: TextAlign.center,
        ),
      ),
    ],
  );
}

List<(String, String)> _receiptRows(MoneyMove m) => [
  (m.title, tsh(m.gross)),
  ('Checkout fee', tsh(m.amount - m.gross)),
  ('Total', tsh(m.amount)),
  ('Paid with', m.party),
  ('Date', m.date),
  ('Reference', m.reference),
];

Future<void> moneyStatement(
  BuildContext context,
  String title,
  Wallet w,
  List<MoneyMove> moves,
) => savePdf(
  context,
  file: 'krietas-${title.toLowerCase().replaceAll(' ', '-')}.pdf',
  title: title,
  subtitle: 'Available to withdraw: ${tsh(w.available)}',
  rows: [
    for (final m in moves)
      (
        '${m.date} · ${m.title}',
        '${m.kind.into ? '+' : '-'} ${tsh(m.amount)} · ${switch (m.status) {
          MoveStatus.pending => 'Pending',
          MoveStatus.rejected => 'Rejected',
          _ => m.kind.into ? 'In balance' : 'Paid',
        }}',
      ),
  ],
  done: 'Statement saved',
);

class EarningsView extends StatefulWidget {
  const EarningsView({super.key});

  @override
  State<EarningsView> createState() => _EarningsViewState();
}

class _EarningsViewState extends State<EarningsView> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<MoneyRepository>().wallet,
    placeholder: Sample.wallet,
    builder: (context, w, loader) => MoneyPage(
      title: 'Earnings',
      onRefresh: loader.load,
      action: RoundBtn(
        KIcons.download,
        () => moneyStatement(context, 'Earnings statement', w, w.moves),
        label: 'Download statement',
        glass: true,
        bg: Brand.glassOnDark,
        fg: Colors.white,
      ),
      wallet: [
        BalanceBlock(
          'Available to withdraw',
          w.available,
          hidden: _hidden,
          onToggle: () => setState(() => _hidden = !_hidden),
          note: switch (w.moves.firstOrNull) {
            final m? when m.kind == MoveKind.received && m.day == 'Today' =>
              '${tsh(m.amount)} released today',
            _ => null,
          },
        ),
        QuickActions([
          (KIcons.moneySend, 'Withdraw', () => startWithdraw(context)),
          (KIcons.clock, 'History', () => context.push('/c/withdrawals')),
          (KIcons.receipt, 'Payments', () => context.push('/c/payments')),
          (KIcons.gift, 'Invite', () => context.push('/c/invite')),
        ]),
        Row(
          spacing: 8,
          children: [
            WalletTile(KIcons.lock, tsh(w.held), 'Held for you'),
            WalletTile(KIcons.arrowDownLeft, tsh(w.total), 'Total earned'),
          ],
        ),
      ],
      sheet: [
        KCard(
          color: Brand.green,
          gap: 4,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                KText('Earned this month', m(14), color: Colors.black),
                KText(
                  isSample(context)
                      ? 'December'
                      : monthName(DateTime.now()).split(' ').first,
                  b(14),
                  color: Colors.black,
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: MoneyText(w.month, size: 32, color: Colors.black),
            ),
            CurveChart(w.months, MoneyText.group(w.month)),
          ],
        ),
        const MyVideosCard(),
        MovesCard(
          w.moves.where((m) => m.kind != MoveKind.payment).take(3).toList(),
          header: SectionTitle(
            'Transactions',
            onAll: () => context.push('/c/transactions'),
          ),
        ),
      ],
    ),
  );
}

class TransactionsView extends StatefulWidget {
  const TransactionsView({super.key});

  @override
  State<TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends State<TransactionsView> {
  int _i = 0;

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<MoneyRepository>().wallet,
    placeholder: Sample.wallet,
    builder: (context, w, loader) {
      final list = w.moves
          .where(
            (m) => switch (_i) {
              1 => m.kind == MoveKind.received,
              2 => m.kind != MoveKind.received,
              _ => true,
            },
          )
          .toList();
      return KPage(
        title: 'Transactions',
        onRefresh: loader.load,
        children: [
          Pills(
            const ['All', 'Money in', 'Money out'],
            _i,
            (i) => setState(() => _i = i),
            offBg: context.k.card,
          ),
          list.isEmpty ? const NothingCard('Money') : MovesCard(list),
        ],
      );
    },
  );
}

class WithdrawalsView extends StatefulWidget {
  const WithdrawalsView({super.key});

  @override
  State<WithdrawalsView> createState() => _WithdrawalsViewState();
}

class _WithdrawalsViewState extends State<WithdrawalsView> {
  String _show = 'All';

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<MoneyRepository>().wallet,
    placeholder: Sample.wallet,
    builder: (context, w, loader) {
      final list = w.moves
          .where((m) => m.kind == MoveKind.withdrawal)
          .where(
            (m) => switch (_show) {
              'Pending' => m.status == MoveStatus.pending,
              'Paid' => m.status == MoveStatus.done,
              'Rejected' => m.status == MoveStatus.rejected,
              _ => true,
            },
          )
          .toList();
      return MoneyPage(
        title: 'Withdrawals',
        onRefresh: loader.load,
        action: RoundBtn(
          KIcons.download,
          () => moneyStatement(context, 'Withdrawals statement', w, [
            for (final m in w.moves)
              if (m.kind == MoveKind.withdrawal) m,
          ]),
          label: 'Download statement',
          glass: true,
          bg: Brand.glassOnDark,
          fg: Colors.white,
        ),
        wallet: [
          BalanceBlock('Paid to you so far', w.paid, size: 40),
          Row(
            spacing: 8,
            children: [
              WalletTile(KIcons.clock, tsh(w.onTheWay), 'On its way'),
              WalletTile(
                KIcons.moneySend,
                tsh(w.available),
                'Ready to withdraw',
                onTap: () => startWithdraw(context),
              ),
            ],
          ),
        ],
        sheet: [
          ChipRow(
            items: const ['All', 'Pending', 'Paid', 'Rejected'],
            value: _show,
            label: (s) => s,
            onChanged: (s) => setState(() => _show = s),
          ),
          list.isEmpty
              ? const NothingCard('Withdrawals')
              : MovesCard(list, withStatus: true),
        ],
      );
    },
  );
}

class PaymentsView extends StatefulWidget {
  const PaymentsView({super.key});

  @override
  State<PaymentsView> createState() => _PaymentsViewState();
}

class _PaymentsViewState extends State<PaymentsView> {
  String _show = 'All';

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<MoneyRepository>().wallet,
    placeholder: Sample.wallet,
    builder: (context, w, loader) {
      final all = w.moves.where((m) => m.kind == MoveKind.payment).toList();
      final list = [
        for (final m in all)
          if (_show == 'All' ||
              m.status ==
                  switch (_show) {
                    'Paid' => MoveStatus.done,
                    'Pending' => MoveStatus.pending,
                    _ => MoveStatus.rejected,
                  })
            m,
      ];
      final paid = all.where((m) => m.status == MoveStatus.done).toList();
      return MoneyPage(
        title: 'Payments',
        onRefresh: loader.load,
        wallet: [
          BalanceBlock(
            'You paid Krietas',
            paid.fold(0, (a, m) => a + m.amount),
            size: 40,
          ),
          KText(
            paid.length == 1 ? '1 receipt' : '${paid.length} receipts',
            m(14),
            color: Brand.green,
          ),
        ],
        sheet: [
          ChipRow(
            items: const ['All', 'Paid', 'Pending', 'Failed'],
            value: _show,
            label: (s) => s,
            onChanged: (s) => setState(() => _show = s),
          ),
          list.isEmpty
              ? const NothingCard('Payments')
              : MovesCard(list, withStatus: true),
          if (list.isNotEmpty)
            KText(
              'Receipts are also sent to your email.',
              r(14),
              color: context.k.muted,
            ),
        ],
      );
    },
  );
}

/// Details of one line: money received, a withdrawal or a receipt.
/// [withdraw] and [cancel] are given for money that isn't a creator's.
void showMove(
  BuildContext context,
  MoneyMove m, {
  VoidCallback? withdraw,
  Future<void> Function(String id)? cancel,
}) => showSheet(context, null, (sheet) {
  void leave(VoidCallback f) {
    Navigator.pop(sheet);
    f();
  }

  final help = Btn(
    'Get help',
    () => leave(() => context.push('/support')),
    kind: BtnKind.light,
  );
  return VStack(18, [
    Row(
      children: [
        Expanded(
          child: KText(
            '${m.kind.into ? '+ ' : ''}${tsh(m.amount)}',
            h(m.kind == MoveKind.payment ? 40 : 32),
          ),
        ),
        switch ((m.kind, m.status)) {
          (MoveKind.received, _) => const StatusBadge('In balance', Tone.good),
          (_, MoveStatus.pending) => const StatusBadge('Pending', Tone.wait),
          (MoveKind.payment || MoveKind.deposit, MoveStatus.rejected) =>
            const StatusBadge('Failed', Tone.quiet),
          (_, MoveStatus.rejected) => const StatusBadge('Rejected', Tone.quiet),
          (MoveKind.deposit, _) => const StatusBadge('Added', Tone.good),
          _ => const StatusBadge('Paid', Tone.good),
        },
      ],
    ),
    KCard([
      ...switch (m.kind) {
        MoveKind.received => [
          Fact('Campaign', m.title),
          Fact('From', m.party),
          Fact('Project funds', tsh(m.gross)),
          Fact(
            m.gross == 0
                ? 'Platform fee'
                : 'Platform fee (${plainPercent((m.gross - m.amount) * 100 / m.gross)})',
            '− ${tsh(m.gross - m.amount)}',
          ),
          Fact('You received', tsh(m.amount)),
          Fact('Date', m.date),
        ],
        MoveKind.withdrawal => [
          Fact('Sent to', dots([m.title, m.party])),
          Fact('Requested', m.date),
          Fact('Reference', m.reference),
          const Fact('Payout fee', 'TSH 0'),
          Fact('You receive', tsh(m.amount)),
        ],
        MoveKind.payment => [
          Fact(m.title, tsh(m.gross)),
          Fact('Checkout fee', tsh(m.amount - m.gross)),
          Fact('Paid with', m.party),
          Fact('Date', m.date),
          Fact('Reference', m.reference),
        ],
        MoveKind.deposit => [
          Fact('Paid with', m.party),
          Fact('Checkout fee', tsh(m.gross - m.amount)),
          Fact('You paid', tsh(m.gross)),
          Fact('Date', m.date),
          Fact('Reference', m.reference),
        ],
        MoveKind.spent => [
          Fact('For', m.title),
          Fact('About', m.party),
          const Fact('Checkout fee', 'TSH 0'),
          Fact('Date', m.date),
          Fact('Reference', m.reference),
        ],
      },
    ]),
    if (m.note.isNotEmpty) KText(m.note, r(14), color: sheet.k.muted),
    ...switch ((m.kind, m.status)) {
      (MoveKind.received, _) => [
        Btn('Withdraw', () => leave(() => startWithdraw(context))),
      ],
      (MoveKind.payment, _) => [
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Btn(
                'Share',
                () => leave(
                  () => sharePdf(
                    context,
                    file: 'krietas-receipt-${m.reference}.pdf',
                    title: 'Receipt',
                    subtitle: '${m.title} · ${tsh(m.amount)}',
                    rows: _receiptRows(m),
                  ),
                ),
                kind: BtnKind.outline,
              ),
            ),
            Expanded(
              child: Btn(
                'Download PDF',
                () => leave(
                  () => savePdf(
                    context,
                    file: 'krietas-receipt-${m.reference}.pdf',
                    title: 'Receipt',
                    subtitle: '${m.title} · ${tsh(m.amount)}',
                    rows: _receiptRows(m),
                    done: 'Receipt saved',
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
      (MoveKind.deposit || MoveKind.spent, _) => [help],
      (_, MoveStatus.pending) => [
        help,
        Btn(
          'Cancel withdrawal',
          () => leave(() async {
            final yes = await confirm(
              context,
              title: 'Cancel this withdrawal?',
              sub: '${tsh(m.amount)} goes back to your balance right away.',
              cancel: 'Keep it',
              action: 'Cancel it',
              quiet: true,
            );
            if (!yes || !context.mounted) return;
            final done = await worked(
              (cancel ?? context.read<MoneyRepository>().cancelWithdrawal)(
                m.id,
              ),
            );
            if (done && context.mounted) toast(context, 'Withdrawal cancelled');
          }),
          kind: BtnKind.danger,
        ),
      ],
      (_, MoveStatus.rejected) => [
        Btn(
          'Withdraw again',
          () => leave(withdraw ?? () => startWithdraw(context)),
        ),
        help,
      ],
      _ => [help],
    },
  ]);
});

class WithdrawView extends StatelessWidget {
  const WithdrawView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<MoneyRepository>().wallet,
    placeholder: Sample.wallet,
    builder: (context, w, _) => ChangeNotifierProvider(
      key: ValueKey(Skeleton.of(context)),
      create: (_) => WithdrawViewModel(w.available),
      child: WithdrawForm(
        w,
        onChange: () => changeNumber(context, w),
        send: (amount, code) =>
            context.read<MoneyRepository>().withdraw(amount, twoStep: code),
        sent: '/c/withdraw/sent',
      ),
    ),
  );
}

class WithdrawForm extends StatelessWidget {
  const WithdrawForm(
    this.wallet, {
    super.key,
    this.from = 'Krietas balance',
    required this.onChange,
    required this.send,
    required this.sent,
  });

  final Wallet wallet;
  final String from;

  /// The page that follows.
  final String sent;
  final VoidCallback onChange;
  final Future<MoneyMove> Function(int amount, String code) send;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WithdrawViewModel>();
    final w = wallet;
    final problem = Withdrawals.problem(vm.amount, w.available);
    Widget chip(String label, int v) =>
        AmountChip(label, vm.amount == v, () => vm.set(v));

    return MoneyPage(
      title: 'Withdraw',
      close: true,
      wallet: [
        FromTo(
          from: Party(
            KIcons.wallet,
            'From',
            from,
            trailing: KText(
              tsh(w.available),
              m(14),
              color: const Color(0xCCFFFFFF),
            ),
          ),
          to: Party(
            KIcons.mobile,
            'To ${w.payoutProvider}',
            w.payoutAccount.isEmpty ? 'No number yet' : w.payoutAccount,
            trailing: SmallBtn(
              w.payoutAccount.isEmpty ? 'Add' : 'Change',
              onChange,
              kind: BtnKind.onDark,
            ),
          ),
        ),
        Column(
          spacing: 6,
          children: [
            MoneyText(vm.amount),
            KText(
              problem ??
                  'Available ${tsh(w.available)} · minimum ${tsh(Withdrawals.minimum)}',
              r(12),
              color: problem == null
                  ? const Color(0xA6FFFFFF)
                  : const Color(0xFFFFCF66),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            if (w.available > 50000) chip('50,000', 50000),
            if (w.available > 200000) chip('200,000', 200000),
            chip('All', w.available),
          ],
        ),
      ],
      sheet: [Keypad(vm.key)],
      footer: [
        Btn(
          'Withdraw ${tsh(vm.amount)}',
          () => _confirm(context, vm),
          enabled: problem == null && w.payoutAccount.isNotEmpty,
        ),
      ],
    );
  }

  void _confirm(BuildContext context, WithdrawViewModel vm) {
    showSheet(
      context,
      'Withdraw ${tsh(vm.amount)}',
      (sheet) => Builder(
        builder: (sheet) {
          Future<void> go() async {
            Navigator.pop(sheet);
            final code = await askTwoStep(context);
            if (code == null || !context.mounted) return;
            late MoneyMove receipt;
            try {
              receipt = await send(vm.amount, code);
            } on StateError catch (error) {
              if (context.mounted) toast(context, error.message);
              return;
            } on ApiException {
              return;
            } on OfflineException {
              return;
            }
            if (context.mounted) {
              context.pushReplacement(
                Uri(path: sent, queryParameters: {'id': receipt.id}).toString(),
              );
            }
          }

          return VStack(18, [
            KText(
              isSample(context)
                  ? 'Confirm with your passkey (demo). No money will move.'
                  : 'We approve it, then send the money.',
              r(15),
              color: sheet.k.muted,
            ),
            KCard([
              Fact('To ${wallet.payoutProvider}', wallet.payoutAccount),
              const Fact('Payout fee', 'TSH 0'),
              Fact('You receive', tsh(vm.amount), big: true),
            ]),
            Btn(isSample(context) ? 'Use passkey' : 'Withdraw', go),
          ]);
        },
      ),
    );
  }
}

/// A usual amount above the keypad.
class AmountChip extends StatelessWidget {
  const AmountChip(this.label, this.on, this.onTap, {super.key});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    label: label,
    selected: on,
    onTap: onTap,
    child: Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: on ? Brand.green : const Color(0x24FFFFFF),
        borderRadius: BorderRadius.circular(40),
      ),
      child: Center(
        widthFactor: 1,
        child: KText(label, m(14), color: on ? Colors.black : Colors.white),
      ),
    ),
  );
}

class Keypad extends StatelessWidget {
  const Keypad(this.onKey, {super.key});

  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) => VStack(8, [
    for (final row in const [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['000', '0', '⌫'],
    ])
      Row(
        spacing: 8,
        children: [
          for (final x in row)
            Expanded(
              child: Tap(
                label: x == '⌫' ? 'Delete' : x,
                onTap: () => onKey(x),
                child: Container(
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.k.card,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: x == '⌫'
                      ? const KIcon(KIcons.chevronLeft)
                      : KText(x, m(24)),
                ),
              ),
            ),
        ],
      ),
  ]);
}

class WithdrawSentView extends StatelessWidget {
  const WithdrawSentView(
    this.id, {
    super.key,
    this.load,
    this.list = '/c/withdrawals',
    this.home = '/c',
  });

  final String? id;
  final Future<Wallet> Function()? load;
  final String list, home;

  @override
  Widget build(BuildContext context) => LoadPage<Wallet>(
    load: load ?? context.read<MoneyRepository>().wallet,
    placeholder: Sample.wallet,
    builder: (context, wallet, _) {
      final move = wallet.moves
          .where((m) => m.kind == MoveKind.withdrawal && m.id == id)
          .firstOrNull;
      if (move == null) {
        return KPage(
          title: 'Withdrawal unavailable',
          children: [Btn('See withdrawals', () => context.go(list))],
        );
      }
      return MoneyResult(
        value: move.amount,
        sub: 'On its way to your ${move.title}',
        ticketLabel: 'Sent to',
        ticketTitle: move.party,
        rows: [
          ('Payout fee', 'TSH 0'),
          ('You receive', tsh(move.amount)),
          ('Requested', move.date),
          ('Reference', move.reference),
          (
            'Status',
            move.status == MoveStatus.pending ? 'Pending' : move.status.name,
          ),
        ],
        buttons: [
          Btn('See withdrawals', () => context.pushReplacement(list)),
          Btn('Go to home', () => context.go(home), kind: BtnKind.onDark),
        ],
      );
    },
  );
}

/// Mobile money network and number, or a bank account.
///
/// With [once] it is only for one withdrawal and nothing is saved.
void changeNumber(
  BuildContext context,
  Wallet w, {
  ValueChanged<PayTo>? once,
}) => w.bank != null ? _bank(context, w, once) : _mobile(context, w, once);

void _mobile(BuildContext context, Wallet w, ValueChanged<PayTo>? once) =>
    pickNumber(
      context,
      w.network,
      w.phone,
      once == null
          ? context.read<MoneyRepository>().setNumber
          : (network, phone, {twoStep = ''}) async =>
                once((network: network, phone: phone, bank: null)),
      onBank: () => _bank(context, w, once),
      once: once != null,
    );

void pickNumber(
  BuildContext context,
  String network,
  String phone,
  Future<void> Function(String network, String phone, {String twoStep})
  onSave, {
  VoidCallback? onBank,

  /// Money in the wallet, to pay with instead.
  ({String name, String about, bool on, VoidCallback use})? wallet,

  /// A number that is only used once needs no code.
  bool once = false,
}) {
  var picked = wallet?.on != true;
  showSheet(
    context,
    wallet == null ? 'Mobile money number' : 'Pay with',
    (sheet) => StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        if (wallet != null)
          RowsCard(gap: 14, [
            LinkRow(
              wallet.name,
              sub: wallet.about,
              icon: KIcons.wallet,
              onTap: () {
                Navigator.pop(sheet);
                wallet.use();
              },
              trailing: RadioDot(wallet.on),
            ),
          ]),
        MoneyNetworks(
          picked ? network : '',
          (n) => set(() {
            network = n;
            picked = true;
          }),
        ),
        Field(
          'Phone number',
          icon: KIcons.mobile,
          value: phone,
          keyboard: TextInputType.phone,
          onChanged: (v) => set(() => phone = v),
        ),
        Btn(wallet == null ? 'Save number' : 'Pay with this number', () async {
          Navigator.pop(sheet);
          final code = once ? '' : await askTwoStep(context);
          if (code == null) return;
          final done = await worked(
            onSave(network, phone.trim(), twoStep: code),
          );
          if (done && !once && context.mounted) toast(context, 'Saved');
        }, enabled: phone.replaceAll(RegExp(r'\D'), '').length >= 9),
        if (onBank != null)
          Btn('Use a bank account', () {
            Navigator.pop(sheet);
            onBank();
          }, kind: BtnKind.light),
      ]),
    ),
  );
}

class MoneyNetworks extends StatelessWidget {
  const MoneyNetworks(this.value, this.onChanged, {super.key});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => RowsCard(gap: 14, [
    for (final (n, who) in const [
      ('M-Pesa', 'Vodacom'),
      ('Mixx by Yas', 'Yas'),
      ('Airtel Money', 'Airtel'),
    ])
      LinkRow(
        n,
        sub: who,
        icon: KIcons.mobile,
        onTap: () => onChanged(n),
        trailing: RadioDot(n == value),
      ),
  ]);
}

void _bank(BuildContext context, Wallet w, ValueChanged<PayTo>? once) {
  var name = w.bank?.name ?? '';
  var holder = w.bank?.holder ?? '';
  var number = w.bank?.account ?? '';
  showSheet(
    context,
    'Bank account',
    (sheet) => StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        Field(
          'Bank name',
          hint: 'CRDB Bank',
          value: name,
          onChanged: (v) => set(() => name = v),
        ),
        Field(
          'Account name',
          hint: 'As the bank has it',
          value: holder,
          onChanged: (v) => set(() => holder = v),
        ),
        Field(
          'Account number',
          hint: '0150 0000 0000',
          keyboard: TextInputType.number,
          value: number,
          onChanged: (v) => set(() => number = v),
        ),
        Btn(
          once == null ? 'Save account' : 'Use this account',
          () async {
            if (once != null) {
              Navigator.pop(sheet);
              once((
                network: w.network,
                phone: w.phone,
                bank: (
                  name: name.trim(),
                  holder: holder.trim(),
                  account: number.trim(),
                ),
              ));
              return;
            }
            final code = await askTwoStep(context);
            if (code == null || !context.mounted) return;
            final done = await worked(
              context.read<MoneyRepository>().setBank(
                name.trim(),
                holder.trim(),
                number.trim(),
                twoStep: code,
              ),
            );
            if (done && sheet.mounted) Navigator.pop(sheet);
          },
          enabled:
              name.trim().isNotEmpty &&
              holder.trim().isNotEmpty &&
              RegExp(r'^\d+$').hasMatch(number.replaceAll(' ', '')),
        ),
        Btn('Use mobile money', () {
          Navigator.pop(sheet);
          _mobile(context, w, once);
        }, kind: BtnKind.light),
      ]),
    ),
  );
}

/// Opens the withdraw page, or explains that identity comes first.
Future<void> startWithdraw(BuildContext context) async {
  final Account a;
  try {
    a = await context.read<AccountRepository>().account();
  } on Exception {
    // The page itself says when there is no connection.
    if (context.mounted) context.push('/c/withdraw');
    return;
  }
  if (!context.mounted) return;
  if (a.kyc == Kyc.approved) {
    context.push('/c/withdraw');
    return;
  }
  final w = await context.read<MoneyRepository>().wallet();
  if (!context.mounted) return;
  final waiting = a.kyc == Kyc.review;
  showSheet(
    context,
    null,
    (sheet) => VStack(18, [
      const Center(
        child: IconDot(
          KIcons.verified,
          size: 70,
          bg: Brand.green,
          fg: Colors.black,
        ),
      ),
      KText(
        waiting ? 'We’re checking your details' : 'Verify once to withdraw',
        h(24),
        align: TextAlign.center,
      ),
      KText(
        waiting
            ? 'Your ${tsh(w.available)} is safe in your balance.'
            : 'You need your NIDA number and one photo.',
        r(15),
        color: sheet.k.muted,
        align: TextAlign.center,
      ),
      Btn(waiting ? 'See verification' : 'Verify my identity', () {
        Navigator.pop(sheet);
        context.push(waiting ? '/c/verification' : '/c/verification/edit');
      }),
      Btn('Later', () => Navigator.pop(sheet), kind: BtnKind.light),
    ]),
  );
}
