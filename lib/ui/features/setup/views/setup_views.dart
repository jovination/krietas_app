import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/models/models.dart';
import '../../../core/kit.dart';
import '../../socials/view_models/socials_view_model.dart';
import '../../socials/views/social_cards.dart';
import '../view_models/setup_view_model.dart';
import 'pickers.dart';

class ChooseRoleView extends StatelessWidget {
  const ChooseRoleView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    Widget option(Role role, String title, String sub, String photo) => Tap(
      label: '$title. $sub',
      selected: vm.role == role,
      onTap: () => vm.change((v) => v.role = role),
      child: Photo(
        photo,
        height: 206,
        radius: 36,
        shade: Shades.tile,
        border: vm.role == role
            ? Border.all(color: Brand.green, width: 5)
            : null,
        padding: const EdgeInsets.all(20),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.bottomLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  KText(title, h(24), color: Colors.white),
                  KText(sub, r(14), color: Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return KPage(
      title: 'Welcome',
      gap: 20,
      onBack: () => goBack(context, '/welcome'),
      footer: [
        Btn(
          vm.role == Role.creator
              ? 'Continue as a creator'
              : 'Continue as a brand',
          () async {
            if (vm.busy) return;
            vm.change((v) => v.busy = true);
            final done = await worked(
              context.read<AuthRepository>().chooseRole(vm.role),
            );
            vm.change((v) => v.busy = false);
            if (!done || !context.mounted) return;
            context.push(
              vm.role == Role.creator ? '/setup/profile' : '/setup/brand',
            );
          },
          busy: vm.busy,
        ),
      ],
      children: [
        const SetupIntro(
          'How will you use Krietas?',
          'You can finish verification and your profile next.',
          centre: true,
        ),
        option(
          Role.creator,
          'Creator',
          'Find campaigns, make content and get paid.',
          Photos.reach,
        ),
        option(
          Role.brand,
          'Brand',
          'Post campaigns and hire creators.',
          Photos.handbags,
        ),
      ],
    );
  }
}

class SetupIntro extends StatelessWidget {
  const SetupIntro(this.title, this.sub, {super.key, this.centre = false});

  final bool centre;

  final String title, sub;

  @override
  Widget build(BuildContext context) => VStack(8, [
    Semantics(
      header: true,
      child: KText(title, h(32), align: centre ? TextAlign.center : null),
    ),
    KText(
      sub,
      r(16),
      color: context.k.tintText,
      align: centre ? TextAlign.center : null,
    ),
  ]);
}

class SetupProfileView extends StatelessWidget {
  const SetupProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    return KPage(
      title: 'Step 1 of 4',
      gap: 20,
      footer: [
        Btn(
          'Continue',
          () => context.push('/setup/socials'),
          enabled: vm.username.trim().length > 2,
        ),
      ],
      children: [
        const Steps(1, 4),
        const SetupIntro(
          'Your profile',
          'Brands see this when they read your proposals.',
        ),
        Row(
          spacing: 16,
          children: [
            Photo(vm.photo, width: 84, height: 84, radius: 28),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                KText('Profile photo', b(16)),
                SmallBtn('Change photo', () async {
                  final p = await choosePhoto(context);
                  if (context.mounted && p != null) {
                    vm.change((v) => v.photo = p);
                  }
                }, kind: BtnKind.outline),
              ],
            ),
          ],
        ),
        Field(
          'Username',
          icon: KIcons.profile,
          value: vm.username,
          hint: 'yourname',
          formatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9._]')),
          ],
          onChanged: (t) => vm.change((v) => v.username = t),
        ),
        Field(
          'Location',
          icon: KIcons.location,
          value: vm.location,
          onTap: () async {
            final p = await pickLocation(context, vm.location);
            if (context.mounted && p != null) vm.change((v) => v.location = p);
          },
        ),
        Field(
          'Bio',
          value: vm.bio,
          lines: 4,
          hint: 'What do you make, and where?',
          onChanged: (t) => vm.change((v) => v.bio = t),
        ),
      ],
    );
  }
}

class SetupSocialsView extends StatelessWidget {
  const SetupSocialsView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (c) => SocialsViewModel(c.read(), fresh: true),
    child: Builder(
      builder: (context) {
        final done = context.watch<SocialsViewModel>().connected > 0;
        void next() => context.push('/setup/portfolio');
        return KPage(
          title: 'Step 2 of 4',
          gap: 20,
          footer: [
            Btn('Continue', next, enabled: done),
            if (!done) Btn('Skip for now', next, kind: BtnKind.light),
          ],
          children: [
            const Steps(2, 4),
            const SetupIntro(
              'Connect your socials',
              'Brands check verified followers and engagement before they hire.',
            ),
            const SocialCards(),
            KText(
              'Use public accounts. You can add more later in Settings.',
              r(14),
              align: TextAlign.center,
              color: context.k.muted,
            ),
          ],
        );
      },
    ),
  );
}

class SetupPortfolioView extends StatelessWidget {
  const SetupPortfolioView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    void next() => context.push('/setup/identity');
    return KPage(
      title: 'Step 3 of 4',
      gap: 20,
      footer: [
        Btn('Continue', next, enabled: vm.portfolio.isNotEmpty),
        if (vm.portfolio.isEmpty)
          Btn('Skip for now', next, kind: BtnKind.light),
      ],
      children: [
        const Steps(3, 4),
        const SetupIntro(
          'Add your portfolio',
          'Show brands the kind of content you make. Photos and videos both work.',
        ),
        TwoGrid(height: 200, [
          for (final p in vm.portfolio)
            Stack(
              fit: StackFit.expand,
              children: [
                Photo(p, radius: 28),
                Positioned(
                  right: 8,
                  top: 8,
                  child: RoundBtn(
                    KIcons.x,
                    () => vm.change(
                      (v) => v.portfolio = [...v.portfolio]..remove(p),
                    ),
                    label: 'Remove',
                    onPhoto: true,
                    iconSize: 18,
                  ),
                ),
              ],
            ),
          UploadBox(
            'Add',
            'Photo or video',
            icon: KIcons.galleryAdd,
            height: 200,
            () async {
              final p = await choosePhoto(
                context,
                title: 'Add to portfolio',
                use: FileUse.media,
              );
              if (p != null && !vm.portfolio.contains(p)) {
                vm.change((v) => v.portfolio = [...v.portfolio, p]);
              }
            },
          ),
        ]),
      ],
    );
  }
}

/// Two equal columns with fixed height cells.
class TwoGrid extends StatelessWidget {
  const TwoGrid(
    this.children, {
    super.key,
    required this.height,
    this.gap = 12,
  });

  final List<Widget> children;
  final double height, gap;

  @override
  Widget build(BuildContext context) => VStack(gap, [
    for (var i = 0; i < children.length; i += 2)
      SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            Expanded(child: children[i]),
            Expanded(
              child: i + 1 < children.length
                  ? children[i + 1]
                  : const SizedBox(),
            ),
          ],
        ),
      ),
  ]);
}

class SetupIdentityView extends StatelessWidget {
  const SetupIdentityView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    return KPage(
      title: 'Step 4 of 4',
      gap: 14,
      footer: [
        Btn(
          'Finish setup',
          () => context.go('/setup/ready'),
          enabled: vm.canFinish,
        ),
        if (!vm.canFinish)
          Btn(
            'Finish later',
            () => context.go('/setup/ready?later=1'),
            kind: BtnKind.light,
          ),
      ],
      children: [
        const Steps(4, 4),
        const SetupIntro(
          'Verify your identity',
          'We need your NIDA details before project payments can be released to you.',
        ),
        Field(
          'Full legal name (as on NIDA)',
          icon: KIcons.profile,
          value: vm.legalName,
          hint: 'First and last name',
          onChanged: (t) => vm.change((v) => v.legalName = t),
        ),
        Field(
          'NIDA number',
          icon: KIcons.shieldTick,
          value: vm.nida,
          hint: '19851213-12345-00001-12',
          keyboard: TextInputType.number,
          formatters: [NidaFormatter()],
          onChanged: (t) => vm.change((v) => v.nida = t),
        ),
        Field(
          'Phone number',
          icon: KIcons.mobile,
          value: vm.phone,
          hint: '+255 612 345 678',
          keyboard: TextInputType.phone,
          onChanged: (t) => vm.change((v) => v.phone = t),
        ),
        DocumentField(
          label: 'NIDA card or slip',
          file: vm.document,
          onChanged: (f) => vm.change((v) => v.document = f),
        ),
      ],
    );
  }
}

class SetupReadyView extends StatelessWidget {
  const SetupReadyView({super.key, required this.later});

  final bool later;

  @override
  Widget build(BuildContext context) {
    final session = context.read<Session>();
    Future<bool> finish() => worked(() async {
      final auth = context.read<AuthRepository>();
      final vm = context.read<SetupViewModel>();
      final accounts = context.read<AccountRepository>();
      await context.read<ProfileRepository>().editOwner(
        Role.creator,
        (p) => p.edited(
          photo: vm.photo,
          handle: '@${vm.username.trim().replaceFirst(RegExp(r'^@'), '')}',
          city: vm.location,
          bio: vm.bio,
          portfolio: vm.portfolio.isEmpty
              ? null
              : [
                  for (final ref in vm.portfolio) Work(ref, '', files: [ref]),
                ],
        ),
      );
      if (!later && vm.canFinish) {
        await accounts.submitVerification(
          (await accounts.account()).copyWith(
            phone: vm.phone,
            legalName: vm.legalName,
            nida: vm.nida,
            document: vm.document,
          ),
        );
      }
      await auth.finishSetup();
      await session.signIn(Role.creator);
    }());

    return MomentPage(
      photo: Photos.hero,
      title: 'You’re ready',
      sub: later
          ? 'Campaigns are open to you now. Verify your identity any time before your first withdrawal.'
          : 'Your profile is live and campaigns are open. Verification is under review.',
      action: 'Browse campaigns',
      onAction: () async {
        if (!await finish() || !context.mounted) return;
        context.go(session.finishEntry('/c/campaigns'));
      },
      second: 'Go to home',
      onSecond: () async {
        // Passkeys need the website until the app is linked to it.
        final next = isSample(context) ? '/setup/passkey' : null;
        if (!await finish() || !context.mounted) return;
        next == null
            ? context.go(session.finishEntry('/c'))
            : context.push(next);
      },
    );
  }
}

class PasskeyMomentView extends StatelessWidget {
  const PasskeyMomentView({super.key});

  @override
  Widget build(BuildContext context) {
    void done() => context.push('/setup/notifications');
    return MomentPage(
      photo: Photos.alice,
      chipIcon: KIcons.shieldTick,
      chipTitle: 'Passkey',
      chipSub: 'Saved on this phone',
      title: 'Skip the code next time',
      sub: 'Sign in with your face, fingerprint or screen lock.',
      action: 'Add a passkey',
      onAction: done,
      second: 'Not now',
      onSecond: done,
    );
  }
}
