import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/models.dart';
import '../../../core/kit.dart';
import '../../creator_home/views/share_loop.dart';
import 'own_picture.dart';

/// The invite card in the look of krietas.com, with the person's own photo or
/// the brand's logo.
class ShareEarnCard extends StatelessWidget {
  const ShareEarnCard(this.invites, this.role, {super.key, this.opens});

  final Invites invites;
  final Role role;

  /// The page a tap on the picture or the text opens, if any.
  final String? opens;

  /// The same words as on krietas.com. Brands are paid in credit.
  String get _about => invites.reward == 0
      ? 'Share your link and bring people to Krietas.'
      : 'Earn up to ${tsh(invites.reward)} '
            '${role == Role.brand ? 'in Krietas credit ' : ''}'
            'for each person you invite when they sign up, complete their '
            'profile and earn a verified badge.';

  @override
  Widget build(BuildContext context) =>
      OwnPicture(role, (own) => _card(context, own ?? ''));

  Widget _card(BuildContext context, String photo) {
    final link = invites.link, page = opens;
    const side = EdgeInsets.symmetric(horizontal: 24);
    final top = VStack(20, [
      ShareLoop(photo),
      Padding(
        padding: side,
        child: VStack(14, [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: KText(
              'SHARE & EARN',
              const TextStyle(
                fontFamily: 'Luckiest Guy',
                fontSize: 44,
                height: .9,
                letterSpacing: .88,
              ),
              color: Brand.green,
            ),
          ),
          KText(_about, r(16), color: const Color(0xFFE8EBE6)),
        ]),
      ),
    ]);
    return KCard(
      color: ShareLoop.forest,
      gap: 14,
      padding: const EdgeInsets.only(top: 20, bottom: 24),
      [
        if (page == null)
          top
        else
          Tap(onTap: () => context.push(page), child: top),
        Padding(
          padding: side,
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: const Color(0x668FF466)),
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: KText(link, b(14), color: Brand.green, max: 1)),
                CopyPill('https://$link'),
              ],
            ),
          ),
        ),
        Padding(
          padding: side,
          child: Btn(
            'Share',
            () => shareSheet(
              context,
              link: link,
              sub: 'Your invitation link',
              photo: photo,
            ),
          ),
        ),
      ],
    );
  }
}
