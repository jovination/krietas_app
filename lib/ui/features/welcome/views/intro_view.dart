import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';

/// Word mark with a short loading bar, shown when the app opens.
class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  Timer? _timer;
  bool _full = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => mounted ? setState(() => _full = true) : null,
    );
    final s = context.read<Session>();
    // Someone who left halfway through setting up goes on from there.
    final before = s.role == null ? _before() : Future<SignInStep?>.value();
    _timer = Timer(const Duration(milliseconds: 1100), () async {
      final step = await before;
      if (!mounted) return;
      switch (step) {
        case NeedsSetup():
          return context.go('/setup/role');
        case SignedIn(:final role):
          await s.signIn(role);
          if (!mounted) return;
        case _:
      }
      context.go(s.role == null && !s.seenIntro ? '/intro' : s.home);
    });
  }

  Future<SignInStep?> _before() async {
    try {
      return await context.read<AuthRepository>().resume().timeout(
        const Duration(seconds: 5),
      );
    } on Exception {
      return null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.k.pageWhite,
    body: Stack(
      fit: StackFit.expand,
      children: [
        const Center(child: Wordmark(height: 47)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 88,
          child: Center(
            child: Container(
              width: 160,
              height: 6,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: context.k.quiet,
                borderRadius: BorderRadius.circular(6),
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeInOut,
                width: _full ? 160 : 12,
                decoration: BoxDecoration(
                  color: context.k.tintText,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Five opening pages. Swipe or press the button to move on.
class IntroView extends StatefulWidget {
  const IntroView({super.key, this.first = 0});

  final int first;

  @override
  State<IntroView> createState() => _IntroViewState();
}

class _IntroViewState extends State<IntroView> {
  late final _pages = PageController(initialPage: widget.first);
  late int _i = widget.first;

  static const _slides = [
    (
      Photos.limeCase,
      'Make your\ncontent matter',
      'Work with brands that value what you create.',
    ),
    (
      Photos.reach,
      'Connect. Collaborate. Create.',
      'Briefs, chats and content in one place.',
    ),
    (
      Photos.fourPhones,
      'Create with\nconfidence',
      'Campaign funds are held safely for you.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _done() {
    context.read<Session>().introSeen();
    context.go('/welcome');
  }

  void _next() => _i == 4
      ? _done()
      : _pages.nextPage(duration: Motion.move, curve: Motion.smooth);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // The story photos are dark at the top. The first and last page are not.
    value: (_i > 0 && _i < 4) || Theme.brightnessOf(context) == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView(
            controller: _pages,
            onPageChanged: (i) => setState(() => _i = i),
            children: [
              _first(),
              for (final (photo, title, sub) in _slides)
                _slide(photo, title, sub),
              _last(),
            ],
          ),
          if (_i > 0 && _i < 4)
            Positioned(
              top: topInset(context) - 6,
              left: 25,
              right: 25,
              child: Row(
                spacing: 10,
                children: [
                  for (var i = 1; i <= 4; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: Motion.move,
                        curve: Motion.smooth,
                        height: 3,
                        decoration: BoxDecoration(
                          color: i <= _i ? Brand.green : Colors.white,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (_i > 0 && _i < 4)
            Positioned(
              top: topInset(context) + 12,
              right: 25,
              child: Tap(
                label: 'Skip',
                onTap: _done,
                child: Glass.photo(
                  lens: true,
                  width: 64,
                  height: 44,
                  color: Brand.glassBadge,
                  line: Brand.glassBadgeLine,
                  child: Center(
                    child: KText('Skip', b(14), color: Colors.white),
                  ),
                ),
              ),
            ),
          if (_i == 4)
            Positioned(
              top: topInset(context),
              left: 32,
              child: Tap(
                label: 'Back',
                onTap: () => _pages.previousPage(
                  duration: Motion.move,
                  curve: Motion.smooth,
                ),
                child: Container(
                  width: 52,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEFFE5),
                    borderRadius: BorderRadius.circular(45),
                  ),
                  child: KText('Back', b(14), color: Colors.black),
                ),
              ),
            ),
          Positioned(
            left: 34,
            right: 34,
            bottom: 48,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SlideButton(
                  switch (_i) {
                    0 => 'Get Started',
                    4 => 'Start Now',
                    _ => 'Continue',
                  },
                  _next,
                  solid: _i == 4,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _first() => Photo(
    Photos.hero,
    align: Alignment.topCenter,
    child: SizedBox.expand(
      child: Column(
        children: [
          Gap(MediaQuery.sizeOf(context).height * .162),
          KText(
            'Connect with\nBrands & Elevate your',
            m(26),
            color: Colors.white,
            align: TextAlign.center,
          ),
          const KText(
            'Digital Economy.',
            TextStyle(
              fontFamily: 'Times New Roman',
              fontFamilyFallback: ['Times', 'serif'],
              fontStyle: FontStyle.italic,
              fontSize: 45,
              height: 1.15,
              letterSpacing: -4,
            ),
            color: Colors.white,
          ),
        ],
      ),
    ),
  );

  Widget _slide(String photo, String title, String sub) => Photo(
    photo,
    shade: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.black.withValues(alpha: .05),
        Colors.black.withValues(alpha: .2),
        Colors.black.withValues(alpha: .84),
      ],
      stops: const [0, .5, 1],
    ),
    child: _copy(title, sub, Colors.white),
  );

  Widget _last() {
    final k = context.k;
    return ColoredBox(
      color: k.pageWhite,
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: box.maxHeight * .493,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [k.glow, k.glow.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 28,
              right: 40,
              top: 73,
              bottom: 345,
              child: Image.asset(
                Photos.joJackson,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                excludeFromSemantics: true,
              ),
            ),
            _copy(
              'Ready\nfor your next collaboration?',
              'Build your profile and meet brands.',
              k.tintText,
              tight: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _copy(String title, String sub, Color color, {bool tight = false}) =>
      SizedBox.expand(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 171),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: tight ? 30 : 12,
            children: [
              KText(
                title,
                tight ? h(40).copyWith(height: .85) : h(40),
                color: color,
                align: TextAlign.center,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: KText(sub, r(16), color: color, align: TextAlign.center),
              ),
            ],
          ),
        ),
      );
}

/// Opened from an invitation link.
class InvitedView extends StatelessWidget {
  const InvitedView({super.key, this.inviterId = '', this.code = ''});
  final String inviterId;

  /// The invitation of a krietas.com/r/ link. It goes along to the sign-up,
  /// so the person who invited gets their reward.
  final String code;

  static const _krietas = Person(
    id: '',
    name: 'Krietas',
    handle: '@krietas',
    photo: Photos.krietasMark,
  );

  /// Anyone can join, also when the person who invited them is not found.
  static Future<Person> _inviter(
    ProfileRepository people,
    AuthRepository auth,
    String id,
    String code,
  ) async {
    if (code.isNotEmpty) {
      final name = await auth.inviter(code);
      return name == null
          ? _krietas
          : Person(id: '', name: name, handle: '', photo: _krietas.photo);
    }
    if (id.isEmpty) return _krietas;
    try {
      return await people.person(id);
    } on ApiException {
      return _krietas;
    }
  }

  @override
  Widget build(BuildContext context) => LoadPage<Person>(
    load: () => _inviter(
      context.read(),
      context.read(),
      inviterId.isEmpty && isSample(context) ? 'alice' : inviterId,
      code,
    ),
    placeholder: Sample.alice,
    builder: (context, inviter, _) => Scaffold(
      body: Photo(
        Photos.joyce,
        align: Alignment.topCenter,
        shade: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xF2081F00), Color(0xFF000000)],
          stops: [.35, .8, 1],
        ),
        child: SizedBox.expand(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset(context)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 14,
              children: [
                Glass.photo(
                  radius: 40,
                  color: const Color(0x38FFFFFF),
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: [
                      Photo.round(inviter.photo, 36),
                      KText(
                        '${inviter.name} invited you',
                        b(14),
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
                KText('Join Krietas', h(40), color: Colors.white),
                KText(
                  'Get paid for content, or find creators. It’s free.',
                  r(16),
                  color: const Color(0xCCFFFFFF),
                  align: TextAlign.center,
                ),
                Btn(
                  'Join Krietas',
                  () => context.push(
                    Uri(
                      path: '/sign-up',
                      queryParameters: {
                        if (code.isEmpty) 'from': inviter.id else 'ref': code,
                      },
                    ).toString(),
                  ),
                ),
                Btn(
                  'Not now',
                  () => context.go('/guest'),
                  kind: BtnKind.onDark,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Shown when this version is too old for payments to work.
class UpdateView extends StatelessWidget {
  const UpdateView({super.key});

  @override
  Widget build(BuildContext context) => MomentPage(
    photo: Photos.fourPhones,
    title: 'New version',
    sub: 'This update is needed to keep payments working.',
    action: 'Update Krietas',
    onAction: () {
      final store = context.read<Session>().update;
      if (store == null) return context.go('/');
      openPublicWebsite(context, store);
    },
  );
}

/// For admins, in builds without the admin pages.
class AdminOnWebView extends StatelessWidget {
  const AdminOnWebView({super.key});

  @override
  Widget build(BuildContext context) => MomentPage(
    photo: Photos.fourPhones,
    title: 'Admin is on the website',
    sub: 'Open krietas.com to run Krietas. The app is for creators and brands.',
    action: 'Open krietas.com',
    onAction: () => openPublicWebsite(context, 'krietas.com/admin'),
    second: 'Log out',
    onSecond: () async {
      await context.read<Session>().signOut();
      if (context.mounted) context.go('/welcome');
    },
  );
}
