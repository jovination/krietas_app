import '../../domain/models/models.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import 'api_creator.dart';
import 'api_json.dart';
import 'api_store.dart';

/// The API knows from the sign-in whose wallet it is.
mixin ApiWallet on ApiStore, ApiCreator implements WalletRepository {
  @override
  Future<Wallet> unusedMoney(Role role) async {
    final answer = api.map('/wallet');
    // Krietas has no saved number, so an admin says where to each time.
    final target = role == Role.brand
        ? api.get('/me/payment-destination')
        : Future<Object?>.value();
    await Future.wait([answer, target, rates()]);
    final w = await answer, saved = await target;
    Fees.now = Fees.now.copyWith(
      minWithdrawal: w.count('min_withdrawal', Fees.now.minWithdrawal),
    );
    final moves = <(DateTime, MoneyMove)>[
      for (final c in w.rows('credits'))
        (c.time('created_at') ?? DateTime.now(), _unused(c)),
      for (final d in w.rows('deposits'))
        (d.time('created_at') ?? DateTime.now(), _deposit(d)),
      for (final p in w.rows('payments'))
        (p.time('created_at') ?? DateTime.now(), _spent(p)),
      for (final x in w.rows('withdrawals'))
        (x.time('created_at') ?? DateTime.now(), withdrawalMove(x)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final to = saved is Map ? Json.from(saved) : Json();
    final phone = to.str('phone');
    return Wallet(
      available: w.count('available'),
      held: w.count('held'),
      total: w.count('credited') + w.count('deposited'),
      month: 0,
      paid: w.count('withdrawn'),
      onTheWay: w.count('pending'),
      months: const [],
      moves: [for (final (_, m) in moves) m],
      bank: to.str('method') == 'bank_transfer'
          ? (
              name: to.str('bank_name'),
              holder: to.str('account_name'),
              account: to.str('account_number'),
            )
          : null,
      network: to.str('network', phone.isEmpty ? 'M-Pesa' : networkOf(phone)),
      phone: phone.isEmpty ? '' : phoneText(phone),
    );
  }

  MoneyMove _deposit(Json d) {
    final at = d.time('created_at'), id = d.str('id');
    return MoneyMove(
      id: id,
      kind: MoveKind.deposit,
      title: 'Deposit',
      party: phoneText(d.str('phone')),
      amount: d.count('amount'),
      gross: d.count('total'),
      day: dayTitle(at),
      time: at == null ? '' : clock(at),
      date: fullTime(at),
      status: ApiCreator.moveStatus(d.str('status')),
      reference: referenceOf(id),
      note: d.str('status') == 'failed' ? d.str('message') : '',
    );
  }

  MoneyMove _spent(Json p) {
    final at = p.time('created_at'), id = p.str('id');
    return MoneyMove(
      id: id,
      kind: MoveKind.spent,
      title: p.str('title', 'Payment'),
      party: switch (p.str('kind')) {
        'earn' => 'Create and earn',
        'project' => 'Project funds',
        'badge' => 'Paid from the wallet',
        _ => 'Payment',
      },
      amount: p.count('amount'),
      day: dayTitle(at),
      time: at == null ? '' : clock(at),
      date: fullTime(at),
      reference: referenceOf(id),
    );
  }

  MoneyMove _unused(Json c) {
    final at = c.time('created_at'), id = c.str('campaign_id');
    final photo = c.text('thumbnail_url');
    return MoneyMove(
      id: id,
      kind: MoveKind.received,
      title: c.str('title', 'Create and earn'),
      party: 'Not used by creators',
      amount: c.count('amount'),
      day: dayTitle(at),
      date: fullTime(at),
      photo: photo == null ? null : api.link(photo),
      reference: referenceOf(id),
    );
  }

  /// The same request is never sent twice, also when the first answer got lost.
  String? _request;
  (Role, int, PayTo)? _requestFor;

  @override
  Future<MoneyMove> withdrawUnused(
    Role role,
    int amount,
    PayTo to, {
    String twoStep = '',
  }) => change(() async {
    final what = (role, amount, to);
    if (_requestFor != what) {
      _requestFor = what;
      _request = uuid();
    }
    final bank = to.bank;
    final Json answer;
    try {
      answer = Json.from(
        await api.post('/wallet/withdraw', {
          'request_id': _request,
          'amount': amount,
          'payment_method': bank == null ? 'mobile_money' : 'bank_transfer',
          if (bank == null)
            'phone': phoneDigits(to.phone)
          else
            'destination': {
              'bank_name': bank.name,
              'account_name': bank.holder,
              'account_number': bank.account,
            },
          if (twoStep.isNotEmpty) 'totp_code': twoStep,
        }) as Map,
      );
    } on ApiException catch (e) {
      // The API answered, so the next try is a new request.
      if (e.status >= 400 && e.status < 500) _requestFor = null;
      rethrow;
    }
    _requestFor = null;
    return withdrawalMove(answer);
  });

  @override
  Future<void> cancelUnused(Role role, String id) =>
      change(() => api.post('/wallet/withdrawals/$id/cancel'));
}
