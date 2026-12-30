import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/repositories/mobile_money.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../view_models/withdraw_view_model.dart';
import 'money_views.dart';
import 'pay_from.dart';
import 'payment_wait_view.dart';

String _home(Role role) => role == Role.admin ? '/a' : '/b';

String unusedRoute(Role role) =>
    role == Role.admin ? '/a/withdrawals/wallet' : '/b/billing/wallet';

String _name(Role role) => role == Role.admin ? 'Krietas wallet' : 'Wallet';

/// The wallet of a brand, or the one of Krietas itself.
class UnusedMoneyView extends StatefulWidget {
  const UnusedMoneyView(this.role, {super.key});

  final Role role;

  @override
  State<UnusedMoneyView> createState() => _UnusedMoneyViewState();
}

class _UnusedMoneyViewState extends State<UnusedMoneyView> {
  String _show = 'All';

  @override
  Widget build(BuildContext context) {
    final role = widget.role, repo = context.read<WalletRepository>();
    return LoadPage(
      load: () => repo.unusedMoney(role),
      placeholder: Sample.brandUnused,
      builder: (context, w, loader) {
        final list = [
          for (final m in w.moves)
            if (_show == 'All' || m.kind.into == (_show == 'Money in')) m,
        ];
        return MoneyPage(
          title: _name(role),
          onRefresh: loader.load,
          action: RoundBtn(
            KIcons.download,
            () => moneyStatement(context, 'Wallet statement', w, w.moves),
            label: 'Download statement',
            glass: true,
            bg: Brand.glassOnDark,
            fg: Colors.white,
          ),
          wallet: [
            BalanceBlock(
              role == Role.admin ? 'In the wallet' : 'In your wallet',
              w.available,
              size: 40,
            ),
            Row(
              spacing: 8,
              children: [
                WalletTile(KIcons.clock, tsh(w.onTheWay), 'On its way'),
                WalletTile(KIcons.moneySend, tsh(w.held), 'Held for creators'),
              ],
            ),
          ],
          sheet: [
            ChipRow(
              items: const ['All', 'Money in', 'Money out'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (list.isEmpty)
              KCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 56,
                  horizontal: 30,
                ),
                gap: 8,
                [
                  Center(child: KText('Nothing here yet', b(18))),
                  Center(
                    child: KText(
                      _show == 'Money out'
                          ? 'What you pay and withdraw shows here.'
                          : 'Deposit money, or get back what creators didn’t use. Pay with it at no checkout fee.',
                      r(14),
                      color: context.k.muted,
                      align: TextAlign.center,
                    ),
                  ),
                ],
              )
            else
              MovesCard(
                list,
                withStatus: true,
                onOpen: (m) => m.kind == MoveKind.received
                    ? context.push('${_home(role)}/earn/${m.id}')
                    : showMove(
                        context,
                        m,
                        withdraw: () => _start(context, role, 'withdraw'),
                        cancel: (id) => repo.cancelUnused(role, id),
                      ),
              ),
          ],
          footer: [
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Btn(
                    'Deposit',
                    () => openDeposit(context, role),
                    kind: BtnKind.light,
                  ),
                ),
                Expanded(
                  child: Btn(
                    'Withdraw',
                    () => _start(context, role, 'withdraw'),
                    enabled: w.available > 0,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Opens the page to put money into the wallet.
Future<void> openDeposit(BuildContext context, Role role) =>
    _start(context, role, 'deposit');

/// A brand proves who it is before it uses its wallet.
Future<void> _start(BuildContext context, Role role, String what) async {
  final page = '${unusedRoute(role)}/$what';
  if (role == Role.brand) {
    final Kyc kyc;
    try {
      kyc = (await context.read<BrandRepository>().business()).kyc;
    } on Exception {
      // The page itself says when there is no connection.
      if (context.mounted) context.push(page);
      return;
    }
    if (!context.mounted) return;
    if (kyc != Kyc.approved) {
      final waiting = kyc == Kyc.review;
      showSheet(
        context,
        waiting ? 'We’re checking your business' : 'Verify once to $what',
        (sheet) => VStack(18, [
          KText(
            waiting
                ? 'You can $what as soon as we’re done.'
                : 'It keeps your money safe.',
            r(15),
            color: sheet.k.muted,
          ),
          Btn(waiting ? 'See verification' : 'Verify my business', () {
            Navigator.pop(sheet);
            context.push(waiting ? '/b/verification' : '/b/verification/edit');
          }),
          Btn('Later', () => Navigator.pop(sheet), kind: BtnKind.light),
        ]),
      );
      return;
    }
  }
  context.push(page);
}

class WithdrawUnusedView extends StatefulWidget {
  const WithdrawUnusedView(this.role, {super.key});

  final Role role;

  @override
  State<WithdrawUnusedView> createState() => _WithdrawUnusedViewState();
}

class _WithdrawUnusedViewState extends State<WithdrawUnusedView> {
  PayTo? _to;

  @override
  Widget build(BuildContext context) {
    final role = widget.role, repo = context.read<WalletRepository>();
    return LoadPage(
      load: () => repo.unusedMoney(role),
      placeholder: Sample.brandUnused,
      builder: (context, saved, _) {
        final w = saved.to(_to ?? saved.payTo);
        return ChangeNotifierProvider(
          key: ValueKey(Skeleton.of(context)),
          create: (_) => WithdrawViewModel(w.available),
          child: WithdrawForm(
            w,
            from: _name(role),
            onChange: () => changeNumber(
              context,
              w,
              once: (to) {
                if (mounted) setState(() => _to = to);
              },
            ),
            send: (amount, code) =>
                repo.withdrawUnused(role, amount, w.payTo, twoStep: code),
            sent: '${unusedRoute(role)}/withdraw/sent',
          ),
        );
      },
    );
  }
}

class UnusedSentView extends StatelessWidget {
  const UnusedSentView(this.role, this.id, {super.key});

  final Role role;
  final String? id;

  @override
  Widget build(BuildContext context) => WithdrawSentView(
    id,
    load: () => context.read<WalletRepository>().unusedMoney(role),
    list: unusedRoute(role),
    home: _home(role),
  );
}

/// Puts money into the wallet with mobile money.
class DepositView extends StatefulWidget {
  const DepositView(this.role, {super.key});

  final Role role;

  @override
  State<DepositView> createState() => _DepositViewState();
}

class _DepositViewState extends State<DepositView> {
  String? _network, _phone;

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    return LoadPage(
      load: () => context.read<WalletRepository>().unusedMoney(role),
      placeholder: Sample.brandUnused,
      builder: (context, w, _) => ChangeNotifierProvider(
        key: ValueKey(Skeleton.of(context)),
        create: (_) => WithdrawViewModel(200000),
        builder: (context, _) => _form(context, w),
      ),
    );
  }

  Widget _form(BuildContext context, Wallet w) {
    final role = widget.role, vm = context.watch<WithdrawViewModel>();
    final network = _network ?? w.network, phone = _phone ?? w.phone;
    final problem = Deposits.problem(vm.amount);
    final fee = Deposits.fee(vm.amount);
    return MoneyPage(
      title: 'Deposit',
      close: true,
      wallet: [
        FromTo(
          from: Party(
            KIcons.mobile,
            'From $network',
            phone.isEmpty ? 'Add your number' : phone,
            trailing: SmallBtn(
              phone.isEmpty ? 'Add' : 'Change',
              () => pickNumber(
                context,
                network,
                phone,
                (n, p, {twoStep = ''}) async => setState(() {
                  _network = n;
                  _phone = p;
                }),
                once: true,
              ),
              kind: BtnKind.onDark,
            ),
          ),
          to: Party(
            KIcons.wallet,
            'To',
            role == Role.admin ? 'Krietas wallet' : 'Your wallet',
            trailing: KText(
              tsh(w.available),
              m(14),
              color: const Color(0xCCFFFFFF),
            ),
          ),
        ),
        Column(
          spacing: 6,
          children: [
            MoneyText(vm.amount),
            KText(
              problem ?? 'Checkout fee ${tsh(fee)}',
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
            for (final v in const [50000, 200000, 500000])
              AmountChip(groupDigits(v), vm.amount == v, () => vm.set(v)),
          ],
        ),
      ],
      sheet: [Keypad(vm.key)],
      footer: [
        if (isSample(context))
          KText(
            demoCheckoutNotice,
            r(13),
            color: context.k.muted,
            align: TextAlign.center,
          ),
        Btn(
          'Pay ${tsh(vm.amount + fee)}',
          () => startPayment(
            context,
            PayFrom(network, phone),
            (_) => context.read<MobileMoney>().deposit(
              role,
              vm.amount,
              network,
              phone,
            ),
            (id) => '${unusedRoute(role)}/deposit/confirm?attempt=$id',
          ),
          enabled: problem == null && phone.isNotEmpty,
        ),
      ],
    );
  }
}

class DepositConfirmView extends StatelessWidget {
  const DepositConfirmView(this.role, this.attempt, {super.key});

  final Role role;
  final String? attempt;

  @override
  Widget build(BuildContext context) {
    final page = '${unusedRoute(role)}/deposit';
    final payment = context.read<MobileMoney>().find(page, attempt);
    final wallet = role == Role.admin ? 'Krietas wallet' : 'Your wallet';
    return PaymentWaitView(
      payment: payment,
      checkout: page,
      rows: [('To', wallet), ('Pay with', payment?.network ?? '')],
      confirmed: (_) => MoneyResult(
        title: 'Money added',
        sub: 'Pay with it, and there is no checkout fee.',
        ticketLabel: 'You paid',
        ticketTitle: tsh(payment!.amount),
        rows: [
          ('To', wallet),
          ('Paid with', payment.network),
          ('Number', payment.phone),
        ],
        buttons: [
          Btn('See wallet', () => context.go(unusedRoute(role))),
          Btn(
            'Go to home',
            () => context.go(_home(role)),
            kind: BtnKind.onDark,
          ),
        ],
      ),
    );
  }
}
