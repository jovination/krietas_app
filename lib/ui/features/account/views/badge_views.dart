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
import '../../money/views/money_views.dart';
import '../../money/views/payment_wait_view.dart';
import 'own_picture.dart';

/// The verified badge as it is offered to creators and to brands.
class BadgeOffer {
  const BadgeOffer({
    required this.home,
    required this.price,
    required this.fee,
    required this.photo,
    required this.title,
    required this.sub,
    required this.activeSub,
    required this.next,
    required this.nextRoute,
    required this.role,
  });

  static BadgeOffer of(Role role) => role == Role.brand ? brand : creator;

  static BadgeOffer get creator => BadgeOffer(
    home: '/c',
    price: BadgePrice.badge,
    fee: BadgePrice.checkoutFee,
    photo: Photos.alice,
    title: 'Be seen first',
    sub: 'Pay once. Your proposals come first.',
    activeSub: 'Your next proposal goes to the top of the brand’s list.',
    next: 'Browse campaigns',
    nextRoute: '/c/campaigns',
    role: Role.creator,
  );

  static BadgeOffer get brand => BadgeOffer(
    home: '/b',
    price: BrandBadgePrice.badge,
    fee: BrandBadgePrice.checkoutFee,
    photo: Photos.funkyPhone,
    title: 'Get better applicants',
    sub: 'Pay once. Creators look for this badge.',
    activeSub: 'Creators now see your badge.',
    next: 'Find creators',
    nextRoute: '/b/discover',
    role: Role.brand,
  );

  final String home, photo, title, sub, activeSub, next, nextRoute;
  final int price, fee;
  final Role role;
  int get total => price + fee;
}

class BadgeView extends StatelessWidget {
  const BadgeView(this.offer, {super.key});

  final BadgeOffer offer;

  @override
  Widget build(BuildContext context) =>
      OwnPicture(offer.role, (own) => _page(context, own));

  Widget _page(BuildContext context, String? own) => MomentPage(
    back: true,
    photo: offer.photo,
    portrait: own,
    chipIcon: KIcons.verified,
    chipTitle: 'Krietas verified',
    chipSub: '${tsh(offer.total)} with checkout fee',
    title: offer.title,
    sub: offer.sub,
    action: 'Pay with mobile money',
    onAction: () => context.push('${offer.home}/badge/pay'),
  );
}

class BadgePayView extends StatefulWidget {
  const BadgePayView(this.offer, {super.key});

  final BadgeOffer offer;

  @override
  State<BadgePayView> createState() => _BadgePayViewState();
}

class _BadgePayViewState extends State<BadgePayView> {
  /// Another number for this payment, so a creator's withdrawals stay as
  /// they are.
  (String, String)? _once;

  @override
  Widget build(BuildContext context) {
    final o = widget.offer;
    final creator = context.read<MoneyRepository>();
    final brand = context.read<BrandRepository>();
    return LoadPage<(String, String)>(
      load: () async {
        if (o.role == Role.brand) {
          final wallet = await brand.brandWallet();
          return (wallet.network, wallet.phone);
        }
        final wallet = await creator.wallet();
        return (wallet.network, wallet.phone);
      },
      placeholder: (Sample.wallet.network, Sample.wallet.phone),
      builder: (context, saved, _) => _page(context, _once ?? saved),
    );
  }

  Widget _page(BuildContext context, (String, String) w) {
    final o = widget.offer;
    return MoneyPage(
      title: 'Pay for the badge',
      wallet: [
        FromTo(
          from: Party(
            KIcons.mobile,
            'From ${w.$1}',
            w.$2,
            trailing: SmallBtn(
              'Change',
              () => pickNumber(
                context,
                w.$1,
                w.$2,
                (network, phone, {twoStep = ''}) async =>
                    setState(() => _once = (network, phone)),
                once: true,
              ),
              kind: BtnKind.onDark,
            ),
          ),
          to: const Party(KIcons.shieldTick, 'For', 'Krietas verified badge'),
        ),
        Column(
          spacing: 6,
          children: [
            MoneyText(o.total),
            KText(
              'One payment, made once',
              r(13),
              color: const Color(0xA6FFFFFF),
            ),
          ],
        ),
      ],
      sheet: [
        KCard([
          KText('What you pay', b(18)),
          Fact('Verified badge', tsh(o.price)),
          Fact('Checkout fee', tsh(o.fee)),
          const HairLine(),
          Fact('Total', tsh(o.total), big: true),
        ]),
      ],
      footer: [
        if (isSample(context))
          KText(
            demoCheckoutNotice,
            r(13),
            color: context.k.muted,
            align: TextAlign.center,
          ),
        Btn('Pay ${tsh(o.total)}', () {
          if (ModalRoute.of(context)?.isCurrent != true) return;
          final pay = context.read<MobileMoney>().badge(o.role, w.$1, w.$2);
          context.push('${o.home}/badge/confirm?attempt=${pay.id}');
        }),
      ],
    );
  }
}

class BadgeConfirmView extends StatelessWidget {
  const BadgeConfirmView(this.offer, this.attempt, {super.key});

  final BadgeOffer offer;
  final String? attempt;

  @override
  Widget build(BuildContext context) {
    final base = '${offer.home}/badge';
    final payment = context.read<MobileMoney>().find(base, attempt);
    return PaymentWaitView(
      payment: payment,
      checkout: '$base/pay',
      confirmed: (_) => _ActiveBadge(offer, celebrate: true),
      rows: [
        ('For', 'Verified badge'),
        ('Pay with', payment?.network ?? ''),
        ('Checkout fee', tsh(offer.fee)),
      ],
    );
  }
}

class BadgeActiveView extends StatelessWidget {
  const BadgeActiveView(this.offer, {super.key});

  final BadgeOffer offer;

  @override
  Widget build(BuildContext context) => LoadPage<bool>(
    load: () async => offer.role == Role.brand
        ? (await context.read<BrandRepository>().business()).badge
        : (await context.read<AccountRepository>().account()).badge,
    placeholder: false,
    builder: (context, active, _) {
      if (Skeleton.of(context)) return const PaymentStatusLoading();
      if (!active) return BadgeView(offer);
      return _ActiveBadge(offer);
    },
  );
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge(this.offer, {this.celebrate = false});
  final BadgeOffer offer;
  final bool celebrate;

  @override
  Widget build(BuildContext context) =>
      OwnPicture(offer.role, (own) => _page(context, own));

  Widget _page(BuildContext context, String? own) => MomentPage(
    photo: Photos.goldenHour,
    portrait: own,
    chipIcon: KIcons.verified,
    chipMark: celebrate
        ? const Burst(
            child: Pop(
              child: IconDot(
                KIcons.verified,
                bg: Brand.green,
                fg: Colors.black,
              ),
            ),
          )
        : null,
    chipTitle: 'Krietas verified',
    chipSub: 'Active now',
    title: 'You’re verified',
    sub: offer.activeSub,
    action: offer.next,
    onAction: () => context.go(offer.nextRoute),
    second: 'See receipt',
    onSecond: () => context.push('${offer.home}/payments'),
  );
}
