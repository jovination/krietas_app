import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/build_config.dart';
import '../../../../app/phone_alerts.dart';
import '../../../../app/session.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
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
    Widget option(Role role, String title, String sub, KIcons icon) => Tap(
      label: '$title. $sub',
      selected: vm.role == role,
      onTap: () => vm.change((v) => v.role = role),
      child: Container(
        constraints: const BoxConstraints(minHeight: 176),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.k.card,
          borderRadius: BorderRadius.circular(34),
        ),
        // Drawn on top, so the words don't move when it is chosen.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          border: vm.role == role
              ? Border.all(color: Brand.green, width: 3)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 32,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconDot(
                icon,
                size: 48,
                iconSize: 22,
                bg: Brand.green,
                fg: Colors.black,
              ),
            ),
            VStack(4, [
              KText(title, h(24)),
              KText(sub, r(14), color: context.k.muted),
            ]),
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
            final done = await vm.work(() async {
              final sample = isSample(context);
              final profiles = context.read<ProfileRepository>();
              await context.read<AuthRepository>().chooseRole(vm.role);
              if (!sample) vm.fill(await profiles.me(vm.role));
            });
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
          KIcons.camera,
        ),
        option(
          Role.brand,
          'Brand',
          'Post campaigns and hire creators.',
          KIcons.briefcase,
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
          () async {
            // Saved here, so a name that is taken can be changed right away.
            final done = await vm.work(
              () => context.read<ProfileRepository>().editOwner(
                Role.creator,
                (p) => p.edited(
                  photo: vm.photo.isEmpty ? null : vm.photo,
                  handle: '@${vm.username.trim().toLowerCase()}',
                  city: vm.location,
                  bio: vm.bio.trim(),
                ),
              ),
            );
            if (done && context.mounted) context.push('/setup/socials');
          },
          enabled: vm.username.trim().length > 2,
          busy: vm.busy,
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
  Widget build(BuildContext context) {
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
          'Brands check these before they hire.',
        ),
        const SocialCards(),
        KText(
          'Connect 2 public accounts to get verified.',
          r(14),
          align: TextAlign.center,
          color: context.k.muted,
        ),
      ],
    );
  }
}

class SetupPortfolioView extends StatelessWidget {
  const SetupPortfolioView({super.key});

  Future<void> _save(BuildContext context, SetupViewModel vm) async {
    final profiles = context.read<ProfileRepository>();
    final had = (await profiles.me(Role.creator)).portfolio;
    final fresh = [
      for (final ref in vm.portfolio)
        if (!had.any((w) => w.photo == ref)) Work(ref, '', files: [ref]),
    ];
    if (fresh.isEmpty && vm.removed.isEmpty) return;
    await profiles.editOwner(
      Role.creator,
      (p) => p.edited(
        portfolio: [
          ...fresh,
          ...p.portfolio.where((w) => !vm.removed.contains(w.photo)),
        ],
      ),
    );
    final now = await profiles.me(Role.creator);
    vm.change((v) => v.showPortfolio(now.portfolio));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    void next() => context.push('/setup/identity');
    return KPage(
      title: 'Step 3 of 4',
      gap: 20,
      footer: [
        Btn(
          'Continue',
          () async {
            final done = await vm.work(() => _save(context, vm));
            if (done && context.mounted) next();
          },
          enabled: vm.portfolio.isNotEmpty || vm.removed.isNotEmpty,
          busy: vm.busy,
        ),
        if (vm.portfolio.isEmpty && vm.removed.isEmpty)
          Btn('Skip for now', next, kind: BtnKind.light),
      ],
      children: [
        const Steps(3, 4),
        const SetupIntro('Add your portfolio', 'Show brands what you make.'),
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
                    () => vm.change((v) {
                      v.portfolio = [...v.portfolio]..remove(p);
                      if (!isLocalAttachment(p)) v.removed.add(p);
                    }),
                    label: 'Remove',
                    onPhoto: true,
                    iconSize: 18,
                    size: 44,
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

  void _connect(BuildContext context, SocialsViewModel socials) =>
      showSheet<void>(
        context,
        'Connect your socials',
        (sheet) => ChangeNotifierProvider.value(
          value: socials,
          child: VStack(18, [
            const SocialCards(),
            Btn('Done', () => Navigator.pop(sheet)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    final socials = context.watch<SocialsViewModel>();
    final ready = vm.canFinish && socials.enough;
    Future<void> finish({required bool later}) async {
      final done = await vm.work(() async {
        final accounts = context.read<AccountRepository>();
        final auth = context.read<AuthRepository>();
        if (!later) {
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
      });
      if (!done || !context.mounted) return;
      context.go(later ? '/setup/ready?later=1' : '/setup/ready');
    }

    return KPage(
      title: 'Step 4 of 4',
      gap: 14,
      footer: [
        Btn(
          'Finish setup',
          () => finish(later: false),
          enabled: ready,
          busy: ready && vm.busy,
        ),
        if (!ready)
          Btn(
            'Finish later',
            () => finish(later: true),
            kind: BtnKind.light,
            busy: vm.busy,
          ),
      ],
      children: [
        const Steps(4, 4),
        const SetupIntro(
          'Verify your identity',
          'We need your NIDA to pay you.',
        ),
        if (socials.loaded && !socials.enough)
          RowsCard([
            LinkRow(
              'Connect your socials first',
              sub:
                  '${socials.connected} of ${SocialsViewModel.needed} connected',
              icon: KIcons.link,
              onTap: () => _connect(context, socials),
            ),
          ]),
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
          card: true,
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
    // Everything was saved on the way here.
    Future<void> enter(String to) async {
      await session.signIn(Role.creator, askAlerts: false);
      if (context.mounted) context.go(session.finishEntry(to));
    }

    return MomentPage(
      photo: Photos.hero,
      title: 'You’re ready',
      sub: later
          ? 'Verify your identity before you withdraw.'
          : 'Your profile is live. We’re checking your ID.',
      action: 'Browse campaigns',
      onAction: () => enter('/c/campaigns'),
      second: 'Go to home',
      onSecond: () async {
        // Passkeys need krietas.com to know this app first.
        if (!isSample(context) && !BuildConfig.passkeys) {
          final ask = context.read<PhoneAlerts>().available;
          return enter(ask ? '/setup/notifications' : '/c');
        }
        await session.signIn(Role.creator, askAlerts: false);
        if (context.mounted) context.push('/setup/passkey');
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
      onAction: () async {
        final auth = context.read<AccountRepository>();
        var added = isSample(context);
        if (!added) {
          await worked(() async {
            added = await auth.addPasskey();
          }());
        }
        if (added && context.mounted) done();
      },
      second: 'Not now',
      onSecond: done,
    );
  }
}
