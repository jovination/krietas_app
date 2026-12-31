import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_brand.dart';
import '../../../../domain/models/brand.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../core/kit.dart';
import '../../money/views/money_views.dart';
import '../../money/views/unused_money_views.dart';

/// One payment the brand made to Krietas.
class PaymentRow extends StatelessWidget {
  const PaymentRow(this.payment, {super.key, this.withStatus = false});

  final BrandPayment payment;
  final bool withStatus;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final failed = p.status == MoveStatus.rejected;
    final sub = [p.network, if (p.time.isNotEmpty) p.time].join(' · ');
    return Tap(
      label: '${p.title}, $sub, ${tsh(p.amount)}',
      onTap: () => showReceipt(context, p),
      child: Row(
        spacing: 12,
        children: [
          MoneyIcon(
            // Without a campaign it is something from Krietas, like the badge.
            photo: p.photo?.isNotEmpty == true ? p.photo : Photos.krietasMark,
            incoming: false,
            failed: failed,
          ),
          Expanded(
            child: TitleSub(p.title, sub, size: 15, subSize: 12, brief: true),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 2,
            children: [
              KText(
                withStatus ? tsh(p.amount) : '− ${groupDigits(p.amount)}',
                b(15),
              ),
              if (withStatus) paymentBadge(p.status),
            ],
          ),
        ],
      ),
    );
  }
}

StatusBadge paymentBadge(MoveStatus s) => switch (s) {
  MoveStatus.done => const StatusBadge('Paid', Tone.good),
  MoveStatus.pending => const StatusBadge('Pending', Tone.wait),
  MoveStatus.rejected => const StatusBadge('Failed', Tone.quiet),
};

class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard(this.list, {this.withStatus = false, this.header});

  final List<BrandPayment> list;
  final bool withStatus;
  final Widget? header;

  @override
  Widget build(BuildContext context) =>
      KCard(padding: EdgeInsets.fromLTRB(20, header == null ? 18 : 6, 20, 20), [
        ?header,
        MoreList([
          for (final (i, p) in list.indexed)
            VStack(16, [
              if (i == 0 || list[i - 1].day != p.day)
                KText(p.day, b(12), color: context.k.muted),
              PaymentRow(p, withStatus: withStatus),
            ]),
        ]),
      ]);
}

List<(String, String)> _receiptRows(BrandPayment p) => [
  for (final (l, v) in p.lines) (l, tsh(v)),
  ('Total', tsh(p.amount)),
  ('Paid with', p.network),
  ('Date', p.date),
  ('Reference', p.reference),
];

void showReceipt(BuildContext context, BrandPayment p) {
  final paid = p.status == MoveStatus.done;
  showSheet(
    context,
    null,
    (sheet) => VStack(18, [
      Row(
        children: [
          Expanded(child: KText(tsh(p.amount), h(40))),
          paymentBadge(p.status),
        ],
      ),
      KCard([
        for (final (l, v) in p.lines) Fact(l, tsh(v)),
        Fact('Paid with', p.network),
        Fact('Date', p.date),
        Fact('Reference', p.reference),
      ]),
      if (paid)
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Btn('Share', () {
                Navigator.pop(sheet);
                sharePdf(
                  context,
                  file: 'krietas-receipt-${p.reference}.pdf',
                  title: 'Receipt',
                  subtitle: '${p.title} · ${tsh(p.amount)}',
                  rows: _receiptRows(p),
                );
              }, kind: BtnKind.outline),
            ),
            Expanded(
              child: Btn('Download PDF', () {
                Navigator.pop(sheet);
                savePdf(
                  context,
                  file: 'krietas-receipt-${p.reference}.pdf',
                  title: 'Receipt',
                  subtitle: '${p.title} · ${tsh(p.amount)}',
                  rows: _receiptRows(p),
                  done: 'Receipt saved',
                );
              }),
            ),
          ],
        )
      else ...[
        KText(
          'No money left your account for this payment.',
          r(14),
          color: sheet.k.muted,
        ),
        Btn('Get help', () {
          Navigator.pop(sheet);
          context.push('/support');
        }, kind: BtnKind.light),
      ],
    ]),
  );
}

class BillingView extends StatelessWidget {
  const BillingView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<BrandRepository>().brandWallet,
    placeholder: SampleBrand.wallet,
    builder: (context, w, loader) {
      final colors = [context.k.inkFill, Brand.green, Brand.leaf];
      Color color(int i) => colors[i % colors.length];
      final paid = w.payments
          .where((p) => p.status == MoveStatus.done)
          .take(3)
          .toList();
      return MoneyPage(
        title: 'Billing',
        onRefresh: loader.load,
        action: RoundBtn(
          KIcons.download,
          () => savePdf(
            context,
            file: 'krietas-billing-statement.pdf',
            title: 'Billing statement',
            subtitle: 'Held safely for creators: ${tsh(w.heldTotal)}',
            rows: [
              for (final p in w.payments)
                (
                  '${p.date} · ${p.title}',
                  '${tsh(p.amount)} · ${switch (p.status) {
                    MoveStatus.pending => 'Pending',
                    MoveStatus.rejected => 'Failed',
                    _ => 'Paid',
                  }}',
                ),
            ],
            done: 'Statement saved',
          ),
          label: 'Download statement',
          glass: true,
          bg: Brand.glassOnDark,
          fg: Colors.white,
        ),
        wallet: [
          BalanceBlock('Held safely for creators', w.heldTotal),
          QuickActions([
            (KIcons.plus, 'Add funds', () => _toFund(context)),
            (KIcons.users, 'Creators', () => context.push('/b/hired')),
            (
              KIcons.receipt,
              'Receipt',
              () => paid.isEmpty
                  ? toast(context, 'No payments yet', icon: KIcons.receipt)
                  : showReceipt(context, paid.first),
            ),
            (
              KIcons.mobile,
              'Number',
              () => pickNumber(
                context,
                w.network,
                w.phone,
                context.read<BrandRepository>().setBrandNumber,
              ),
            ),
          ]),
          Row(
            spacing: 8,
            children: [
              WalletTile(
                KIcons.wallet,
                'TZS ${short(w.unused)}',
                'In your wallet',
                onTap: () => context.push(unusedRoute(Role.brand)),
              ),
              WalletTile(
                KIcons.check,
                'TZS ${short(w.paidOut)}',
                'Paid to creators',
              ),
            ],
          ),
        ],
        sheet: [
          if (w.held.isNotEmpty)
            KCard([
              Row(
                children: [
                  Expanded(child: KText('Where it is held', b(18))),
                  KText(
                    w.held.length == 1
                        ? '1 campaign'
                        : '${w.held.length} campaigns',
                    r(14),
                    color: context.k.muted,
                  ),
                ],
              ),
              Center(
                child: Donut(
                  [
                    for (final (i, x) in w.held.indexed)
                      (x.$2.toDouble(), color(i)),
                  ],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      KText('Held', r(12), color: context.k.muted),
                      KText('TZS ${short(w.heldTotal)}', h(20)),
                    ],
                  ),
                ),
              ),
              for (final (i, x) in w.held.indexed)
                Row(
                  spacing: 10,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color(i),
                      ),
                    ),
                    Expanded(child: KText(x.$1, m(14))),
                    KText(groupDigits(x.$2), b(14)),
                  ],
                ),
            ]),
          _PaymentsCard(
            paid,
            header: SectionTitle(
              'Receipts',
              onAll: () => context.push('/b/payments'),
            ),
          ),
        ],
      );
    },
  );

  /// Opens the next accepted creator who still waits for project funds.
  Future<void> _toFund(BuildContext context) async {
    final repo = context.read<BrandRepository>();
    var hired = false;
    for (final c in await repo.brandCampaigns()) {
      for (final p in await repo.proposals(c.id)) {
        hired = hired || p.hired;
        if (p.stage != ProposalStage.accepted) continue;
        if (context.mounted) {
          context.push('/b/campaigns/${c.id}/fund/${p.creator.id}');
        }
        return;
      }
    }
    if (!context.mounted) return;
    toast(
      context,
      hired
          ? 'Every hired creator is funded'
          : 'Accept a proposal first, then add the funds',
    );
  }
}

class BrandPaymentsView extends StatefulWidget {
  const BrandPaymentsView({super.key});

  @override
  State<BrandPaymentsView> createState() => _BrandPaymentsViewState();
}

class _BrandPaymentsViewState extends State<BrandPaymentsView> {
  String _show = 'All';

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<BrandRepository>().brandWallet,
    placeholder: SampleBrand.wallet,
    builder: (context, w, loader) {
      final list = w.payments
          .where(
            (p) => switch (_show) {
              'Paid' => p.status == MoveStatus.done,
              'Pending' => p.status == MoveStatus.pending,
              'Failed' => p.status == MoveStatus.rejected,
              _ => true,
            },
          )
          .toList();
      return MoneyPage(
        title: 'Payments',
        onRefresh: loader.load,
        wallet: [
          BalanceBlock('Paid through Krietas', w.spent, size: 40),
          Row(
            spacing: 8,
            children: [
              WalletTile(
                KIcons.receipt,
                '${w.payments.where((p) => p.status == MoveStatus.done).length}',
                'Receipts',
              ),
              WalletTile(
                KIcons.shieldTick,
                'TZS ${short(w.heldTotal)}',
                'Held for creators',
                onTap: () => context.push('/b/billing'),
              ),
            ],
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
              : _PaymentsCard(list, withStatus: true),
        ],
      );
    },
  );
}

class AnalyticsView extends StatefulWidget {
  const AnalyticsView({super.key});

  @override
  State<AnalyticsView> createState() => _AnalyticsViewState();
}

typedef _Numbers = ({
  List<BrandCampaign> campaigns,
  BrandWallet wallet,
  int hired,

  /// How many days ago each proposal came in. Null shows the design.
  List<int>? ages,
});

class _AnalyticsViewState extends State<AnalyticsView> {
  static const _periods = {
    '7 days': [
      ('Mon', 1),
      ('Tue', 0),
      ('Wed', 2),
      ('Thu', 1),
      ('Fri', 3),
      ('Sat', 2),
      ('Sun', 3),
    ],
    '30 days': [('Week 1', 4), ('Week 2', 6), ('Week 3', 5), ('Week 4', 9)],
    '90 days': [('Oct', 17), ('Nov', 19), ('Dec', 24)],
    '6 months': [
      ('Jul', 6),
      ('Aug', 9),
      ('Sep', 11),
      ('Oct', 17),
      ('Nov', 19),
      ('Dec', 24),
    ],
  };
  String _period = '6 months';

  Future<_Numbers> Function() _load(BrandRepository repo) =>
      () async => (
        campaigns: await repo.brandCampaigns(),
        wallet: await repo.brandWallet(),
        hired: (await repo.hired()).length,
        ages: await repo.proposalAges(),
      );

  /// Counts proposals in the days, weeks or months of the chosen time.
  List<(String, int)> _bars(List<int> ages) {
    final now = DateTime.now();
    int between(int from, int to) =>
        ages.where((a) => a >= from && a < to).length;
    if (_period == '7 days') {
      return [
        for (var i = 6; i >= 0; i--)
          (
            const [
              'Mon',
              'Tue',
              'Wed',
              'Thu',
              'Fri',
              'Sat',
              'Sun',
            ][now.subtract(Duration(days: i)).weekday - 1],
            between(i, i + 1),
          ),
      ];
    }
    if (_period == '30 days') {
      return [
        for (var i = 3; i >= 0; i--)
          ('Week ${4 - i}', between(i * 7, i == 3 ? 30 : (i + 1) * 7)),
      ];
    }
    final months = _period == '90 days' ? 3 : 6;
    return [
      for (var i = months - 1; i >= 0; i--)
        () {
          final month = DateTime(now.year, now.month - i);
          return (
            shortDay(month).split(' ').last,
            ages.where((a) {
              final day = now.subtract(Duration(days: a));
              return day.year == month.year && day.month == month.month;
            }).length,
          );
        }(),
    ];
  }

  Future<void> _pick() async {
    final p = await pickOne(
      context,
      'Show results for',
      _periods.keys.toList(),
      (s) => s,
      _period,
    );
    if (p != null) setState(() => _period = p);
  }

  @override
  Widget build(BuildContext context) => LoadPage<_Numbers>(
    quick: true,
    load: _load(context.read()),
    placeholder: (
      campaigns: SampleBrand.campaigns,
      wallet: SampleBrand.wallet,
      hired: 7,
      ages: null,
    ),
    builder: (context, v, loader) {
      final bars = v.ages == null ? _periods[_period]! : _bars(v.ages!);
      final total = bars.fold(0, (a, x) => a + x.$2);
      final top = bars.fold(1, (a, x) => x.$2 > a ? x.$2 : a);
      final live = v.campaigns
          .where(
            (c) =>
                c.stage == CampaignStage.open ||
                c.stage == CampaignStage.progress ||
                c.stage == CampaignStage.review,
          )
          .length;
      return KPage(
        title: 'Analytics',
        onRefresh: loader.load,
        action: RoundBtn(
          KIcons.calendar,
          _pick,
          label: 'Pick a period',
          glass: true,
        ),
        children: [
          StatRow([('$live', 'Active campaigns'), ('$total', 'Applications')]),
          StatRow([
            (v.ages == null ? '7' : '${v.hired}', 'Hired creators'),
            ('TZS ${short(v.wallet.heldTotal)}', 'Funds held'),
          ]),
          KCard(color: Brand.green, [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: VStack(2, align: CrossAxisAlignment.start, [
                    KText('Applications', b(14), color: Colors.black),
                    KText('$total', h(32), color: Colors.black),
                    KText('In the last $_period', r(12), color: Brand.forest),
                  ]),
                ),
                PeriodPill(_period, _pick),
              ],
            ),
            BarsChart([
              for (final x in bars) (x.$1, x.$2 / top),
            ], '${bars.last.$2}'),
          ]),
          if (v.campaigns.any((c) => c.applications > 0))
            KCard(title: 'By campaign', [
              for (final c in v.campaigns)
                if (c.applications > 0)
                  Tap(
                    label: 'Open ${c.campaign.title}',
                    onTap: () => context.push('/b/campaigns/${c.id}'),
                    child: Fact(c.campaign.title, '${c.applications}'),
                  ),
            ]),
        ],
      );
    },
  );
}
