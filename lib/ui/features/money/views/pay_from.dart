import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/mobile_money.dart';
import '../../../core/kit.dart';
import '../../account/views/two_step.dart';
import 'money_views.dart';
import 'unused_money_views.dart';

/// Where one payment comes from: a phone, or money that is in the wallet.
class PayFrom {
  const PayFrom(this.network, this.phone, {this.wallet = false});

  /// The wallet as soon as it covers [total], because it has no checkout fee.
  const PayFrom.best(this.network, this.phone, int? available, int total)
    : wallet = available != null && total > 0 && available >= total;

  final String network, phone;
  final bool wallet;
}

/// The "From" line of a payment. [available] is null for people without a
/// wallet, and [total] is what the wallet would pay.
Party payParty(
  BuildContext context,
  Role role,
  PayFrom from, {
  required int? available,
  required int total,
  required ValueChanged<PayFrom> onChange,
}) {
  final has = from.wallet || from.phone.isNotEmpty;
  return Party(
    from.wallet ? KIcons.wallet : KIcons.mobile,
    from.wallet
        ? role == Role.admin
              ? 'From Krietas wallet'
              : 'From your wallet'
        : 'From ${from.network}',
    from.wallet
        ? tsh(available ?? 0)
        : has
        ? from.phone
        : 'Add your number',
    trailing: SmallBtn(
      has ? 'Change' : 'Add',
      () => pickNumber(
        context,
        from.network,
        from.phone,
        (network, phone, {twoStep = ''}) async =>
            onChange(PayFrom(network, phone)),
        once: true,
        wallet: available == null
            ? null
            : (
                name: role == Role.admin ? 'Krietas wallet' : 'Your wallet',
                about: available >= total
                    ? '${tsh(available)} · no checkout fee'
                    : '${tsh(available)} · deposit more to use it',
                on: from.wallet,
                use: () => available >= total
                    ? onChange(PayFrom(from.network, from.phone, wallet: true))
                    : openDeposit(context, role),
              ),
      ),
      kind: BtnKind.onDark,
    ),
  );
}

/// Starts a payment and opens the page that follows it. The wallet asks for
/// the 2-step code first; [start] gets it, or null for mobile money.
Future<void> startPayment(
  BuildContext context,
  PayFrom from,
  PhonePayment Function(String? walletCode) start,
  String Function(String id) route,
) async {
  if (ModalRoute.of(context)?.isCurrent != true) return;
  final code = from.wallet ? await askTwoStep(context) : null;
  if (!context.mounted || (from.wallet && code == null)) return;
  context.push(route(start(code).id));
}
