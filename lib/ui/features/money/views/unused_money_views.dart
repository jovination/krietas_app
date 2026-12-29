import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../view_models/withdraw_view_model.dart';
import 'money_views.dart';

String _home(Role role) => role == Role.admin ? '/a' : '/b';

String unusedRoute(Role role) =>
    role == Role.admin ? '/a/withdrawals/wallet' : '/b/billing/wallet';

String _name(Role role) => role == Role.admin ? 'Krietas wallet' : 'Wallet';

/// Money that creators did not use, of a brand or of Krietas itself.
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
            if (_show == 'All' ||
                (m.kind == MoveKind.received) == (_show == 'Not used'))
              m,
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
            BalanceBlock('Available to withdraw', w.available, size: 40),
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
              items: const ['All', 'Not used', 'Withdrawals'],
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
                      _show == 'Withdrawals' ? 'Your withdrawals show here.' : 'When a Create and earn campaign is over, the money creators didn’t use comes here.',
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
                        withdraw: () => _start(context, role),
                        cancel: (id) => repo.cancelUnused(role, id),
                      ),
              ),
          ],
          footer: [
            Btn(
              'Withdraw',
              () => _start(context, role),
              enabled: w.available > 0,
            ),
          ],
        );
      },
    );
  }
}

/// A brand proves who it is before its first withdrawal.
Future<void> _start(BuildContext context, Role role) async {
  final page = '${unusedRoute(role)}/withdraw';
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
        waiting ? 'We’re checking your business' : 'Verify once to withdraw',
        (sheet) => VStack(18, [
          KText(
            waiting
                ? 'Your money is safe in your wallet.'
                : 'Your money stays in your wallet until then.',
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
