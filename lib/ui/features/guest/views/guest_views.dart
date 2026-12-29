import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../creator_home/views/creator_home_view.dart';
import '../../sign_in/views/sign_in_view.dart';

/// Word mark with Login and Sign up.
class GuestBar extends StatelessWidget {
  const GuestBar({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
    active: false,
    child: SizedBox(
      height: 44,
      child: Row(
        spacing: 6,
        children: [
          // Gives way first when the phone is narrow.
          const Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Wordmark(height: 26),
            ),
          ),
          SmallBtn(
            'Login',
            // Passkeys and assistants can't sign in to a real account yet.
            () => isSample(context)
                ? moreWaysToSignIn(context)
                : context.push('/login'),
            kind: BtnKind.outline,
          ),
          SmallBtn('Sign up', () => context.push('/sign-up')),
        ],
      ),
    ),
  );
}

class GuestTabs extends StatelessWidget {
  const GuestTabs(this.index, {super.key});

  final int index;

  @override
  Widget build(BuildContext context) =>
      GlassTabs(const ['For you', 'Campaigns', 'Creators'], index, (i) {
        if (i == 0 && index != 0) context.go('/guest');
        if (i == 1 && index != 1) context.go('/guest/campaigns');
        if (i == 2) joinSheet(context);
      });
}

/// Keeps the "Join" bar at the bottom of guest pages.
class GuestShell extends StatelessWidget {
  const GuestShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          left: 10,
          right: 10,
          bottom: 15,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Glass.photo(
                radius: 45,
                height: 80,
                blur: 18,
                color: const Color(0x80000000),
                padding: const EdgeInsets.fromLTRB(24, 0, 18, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: TitleSub(
                        'Work with brands you like',
                        'Join free as a creator or a brand',
                        size: 14,
                        subSize: 12,
                        color: Colors.white,
                        subColor: Colors.white,
                      ),
                    ),
                    SmallBtn(
                      'Join',
                      () => context.push('/sign-up'),
                      kind: BtnKind.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class GuestFeedView extends StatelessWidget {
  const GuestFeedView({super.key});

  @override
  Widget build(BuildContext context) => GuestShell(
    child: LoadPage(
      load: context.read<FeedRepository>().creatorHome,
      placeholder: Sample.creatorHome,
      builder: (context, data, loader) => KPage(
        glow: true,
        bottomSpace: Room.bar,
        top: const GuestBar(),
        onRefresh: loader.load,
        children: [
          Stories(data.stories, guest: true),
          const GuestTabs(0),
          if (isSample(context)) const PostCardGuest(),
          for (final item in data.feed)
            if (item is PostItem)
              PostCard(
                item,
                onTap: () => joinSheet(context),
                onMore: () => joinSheet(context),
              )
            else if (item is CampaignItem && !isSample(context))
              CampaignCard(
                item.campaign,
                onTap: () =>
                    context.push('/guest/campaigns/${item.campaign.id}'),
                onMore: () => joinSheet(context),
              ),
        ],
      ),
    ),
  );
}

class PostCardGuest extends StatelessWidget {
  const PostCardGuest({super.key});

  @override
  Widget build(BuildContext context) => PostCard(
    const PostItem(
      author: Sample.alice,
      forBrand: 'Kariakoo Mobile',
      photo: Photos.alice,
      caption: 'One week with this phone.',
      likes: '2.4K',
      comments: '132',
    ),
    onTap: () => joinSheet(context),
    onMore: () => joinSheet(context),
  );
}

void joinSheet(BuildContext context, {String? campaignId}) => showSheet(
  context,
  null,
  (sheet) => VStack(18, [
    const Center(
      child: Photo(Photos.goldenHour, width: 120, height: 150, radius: 40),
    ),
    KText('Join to apply', h(32), align: TextAlign.center),
    KText(
      'Apply, chat with the brand and get paid through Krietas.',
      r(16),
      color: sheet.k.tintText,
      align: TextAlign.center,
    ),
    Btn('Create your account', () {
      Navigator.pop(sheet);
      context.push(
        Uri(
          path: '/sign-up',
          queryParameters: campaignId == null ? null : {'campaign': campaignId},
        ).toString(),
      );
    }),
    Btn('I have an account', () {
      Navigator.pop(sheet);
      context.push(
        Uri(
          path: '/login',
          queryParameters: campaignId == null ? null : {'campaign': campaignId},
        ).toString(),
      );
    }, kind: BtnKind.light),
  ]),
);
