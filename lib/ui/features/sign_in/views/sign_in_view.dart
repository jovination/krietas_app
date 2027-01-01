import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../view_models/sign_in_view_model.dart';

/// White page with everything centred, used by all sign-in steps.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.sub,
    required this.children,
  });

  final String title, sub;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.k.pageWhite,
    body: Stack(
      children: [
        LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      34,
                      topInset(context) - 20,
                      34,
                      bottomInset(context),
                    ),
                    child: VStack(22, [
                      Column(
                        spacing: 12,
                        children: [
                          Semantics(
                            header: true,
                            child: KText(title, h(40), align: TextAlign.center),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 280),
                            child: KText(
                              sub,
                              r(16),
                              color: context.k.tintText,
                              align: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                      ...children,
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
        SoftEdge(
          context.k.pageWhite,
          5,
          above: MediaQuery.viewPaddingOf(context).top,
        ),
        if (context.canPop() && isWide(context))
          Positioned(
            left: 20,
            top: topInset(context),
            child: RoundBtn(
              KIcons.chevronLeft,
              () => context.pop(),
              label: 'Back',
              glass: true,
            ),
          ),
      ],
    ),
  );
}

/// Round field without a label, as on the sign-in pages.
class AuthField extends StatelessWidget {
  const AuthField(
    this.hint,
    this.onChanged, {
    super.key,
    this.value = '',
    this.keyboard,
    this.autofill,
    this.onDone,
  });

  final String hint, value;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboard;
  final Iterable<String>? autofill;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => Container(
    height: 54,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(27),
      border: Border.all(color: context.k.lineStrong),
    ),
    child: TextFormField(
      initialValue: value,
      onChanged: onChanged,
      onFieldSubmitted: (_) => onDone?.call(),
      keyboardType: keyboard,
      autofillHints: autofill,
      autocorrect: false,
      textCapitalization: keyboard == null
          ? TextCapitalization.words
          : TextCapitalization.none,
      style: m(16).copyWith(color: context.k.ink),
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        hintText: hint,
        hintStyle: m(16).copyWith(color: context.k.muted),
      ),
    ),
  );
}

/// The one-time code of [length] digits in [text], also when words stand
/// around it or it is written in groups, as in "123 456". Null without one.
String? codeIn(String text, int length) =>
    RegExp('(?<![0-9])[0-9](?:[ -]?[0-9]){${length - 1}}(?![0-9])')
        .firstMatch(text)
        ?.group(0)
        ?.replaceAll(RegExp('[^0-9]'), '');

/// Boxes for a one-time code. One hidden field keeps autofill working, and
/// "Paste code" takes the code from a copied message.
class CodeBoxes extends StatefulWidget {
  const CodeBoxes(
    this.length,
    this.value,
    this.onChanged, {
    super.key,
    this.wrong = false,
    this.autofocus = true,
    this.onWhite = true,
  });

  /// White pages need grey boxes, grey sheets need white ones.
  final bool onWhite;

  final int length;
  final String value;
  final ValueChanged<String> onChanged;
  final bool wrong, autofocus;

  @override
  State<CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<CodeBoxes> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  /// Height of the boxes, and their width where there is room.
  double get _size => widget.length == 4 ? 56 : 46;

  Color _back(BuildContext c) => widget.onWhite ? c.k.soft : c.k.card;

  Future<void> _paste() async {
    final copied = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final code = codeIn(copied?.text ?? '', widget.length);
    if (code == null) {
      return toast(
        context,
        'Copy your ${widget.length}-digit code first',
        icon: KIcons.help,
      );
    }
    _text.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
    Feel.light();
    widget.onChanged(code);
  }

  @override
  void didUpdateWidget(CodeBoxes old) {
    super.didUpdateWidget(old);
    if (widget.wrong && !old.wrong) Feel.bad();
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final big = widget.length == 4;
    if (widget.value.isEmpty && _text.text.isNotEmpty) _text.clear();
    final boxes = SizedBox(
      width: widget.length * _size + (big ? 3 * 12 : 5 * 6 + 8),
      height: _size,
      child: Stack(
        children: [
          Row(
            spacing: big ? 12 : 6,
            children: [
              for (var i = 0; i < widget.length; i++) ...[
                // Six digits read best as two groups of three.
                if (!big && i == 3) const Gap(2),
                Expanded(
                  child: ListenableBuilder(
                    listenable: _focus,
                    builder: (context, _) => AnimatedContainer(
                      duration: Motion.quick,
                      curve: Motion.smooth,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _back(context),
                        borderRadius: BorderRadius.circular(big ? 22 : 16),
                        border: Border.all(
                          width: 2,
                          color: widget.wrong
                              ? k.amberText
                              : _focus.hasFocus && i == widget.value.length
                              ? Brand.green
                              : _back(context),
                        ),
                      ),
                      child: i < widget.value.length
                          ? Arrive(
                              i,
                              KText(widget.value[i], b(big ? 26 : 20)),
                              rise: 0,
                              scale: .6,
                            )
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              alwaysIncludeSemantics: true,
              child: Semantics(
                label: 'Code',
                child: TextField(
                  controller: _text,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(widget.length),
                  ],
                  onChanged: (code) {
                    // One tick for each digit that lands in its box.
                    if (code.length > widget.value.length) Feel.pick();
                    widget.onChanged(code);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        boxes,
        Tap(
          label: 'Paste code',
          onTap: _paste,
          child: SizedBox(
            height: 44,
            child: Center(
              widthFactor: 1,
              child: KText('Paste code', m(14), color: k.tintText),
            ),
          ),
        ),
      ],
    );
  }
}

class LinkText extends StatelessWidget {
  const LinkText(this.before, this.link, this.onTap, {super.key});

  final String before, link;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    label: '$before$link',
    child: SizedBox(
      height: 44,
      child: Center(
        child: ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              text: before,
              style: m(16).copyWith(color: context.k.muted),
              children: [
                TextSpan(
                  text: link,
                  style: m(16).copyWith(
                    color: onTap == null ? context.k.muted : context.k.ink,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}

class SignInView extends StatelessWidget {
  const SignInView({super.key, required this.isNew});

  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final invitation = GoRouterState.of(context).uri.queryParameters['ref'];
    return ChangeNotifierProvider(
      create: (c) =>
          SignInViewModel(c.read(), isNew: isNew, invitation: invitation),
      child: Consumer<SignInViewModel>(
        builder: (context, vm, _) =>
            vm.codeSent ? _code(context, vm) : _email(context, vm),
      ),
    );
  }

  Widget _email(BuildContext context, SignInViewModel vm) {
    final ready = vm.canSend(needsName: isNew);
    void send() {
      if (ready && !vm.busy) vm.send();
    }

    return AuthPage(
      title: isNew ? 'Create your account' : 'Welcome back',
      sub: isNew
          ? 'Join Krietas, the creator and brand marketplace for East Africa'
          : 'Sign in with a one-time code sent to your email',
      children: [
        if (isNew)
          AuthField(
            'Full name',
            vm.setName,
            value: vm.name,
            autofill: const [AutofillHints.name],
          ),
        AuthField(
          'you@hello.com',
          vm.setEmail,
          value: vm.email,
          keyboard: TextInputType.emailAddress,
          autofill: const [AutofillHints.email],
          onDone: send,
        ),
        Btn(
          isNew ? 'Continue' : 'Send OTP',
          send,
          enabled: ready,
          busy: vm.busy,
        ),
        if (!isNew &&
            context.select((Session s) => s.passkeys) &&
            !isSample(context))
          LinkText('', 'Use a passkey', () => usePasskey(context)),
        LinkText(
          isNew ? 'I have an account? ' : 'Don’t have an account? ',
          isNew ? 'Sign in' : 'Sign up',
          () => context.pushReplacement(
            GoRouterState.of(context).uri
                .replace(path: isNew ? '/login' : '/sign-up')
                .toString(),
          ),
        ),
      ],
    );
  }

  Widget _code(BuildContext context, SignInViewModel vm) {
    Future<void> check() async {
      final step = await vm.check();
      if (step == null || !context.mounted) return;
      final campaign = GoRouterState.of(context)
          .uri
          .queryParameters['campaign'];
      context.read<Session>().entryCampaign = campaign;
      await followSignIn(context, step);
    }

    return AuthPage(
      title: 'Enter code',
      // Krietas doesn't tell strangers who has an account.
      sub: isNew || isSample(context)
          ? 'We sent a 4-digit code to\n${vm.email.trim()}'
          : 'If there is an account, a 4-digit code went to\n${vm.email.trim()}',
      children: [
        CodeBoxes(4, vm.code, wrong: vm.wrongCode, (v) {
          vm.setCode(v);
          if (v.length == 4) check();
        }),
        if (vm.wrongCode)
          KText(
            'That code didn’t match. Check it and try again.',
            m(14),
            color: context.k.amberText,
            align: TextAlign.center,
          ),
        Btn(
          isNew ? 'Create account' : 'Verify & Sign In',
          check,
          enabled: vm.code.length == 4,
          busy: vm.busy,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            Flexible(child: LinkText('', 'Change Email', vm.changeEmail)),
            KText('or', m(16), color: context.k.muted),
            Flexible(
              child: LinkText(
                '',
                vm.resendIn > 0 ? 'Resend in ${vm.resendIn}s' : 'Resend code',
                vm.resendIn > 0 ? null : vm.send,
              ),
            ),
          ],
        ),
        if (isNew)
          Tap(
            onTap: () => context.push('/terms'),
            child: KText(
              'Krietas is for people 18 and older. By continuing you accept the Terms and Privacy policy.',
              r(12),
              color: context.k.muted,
              align: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

/// Signs in with a passkey of this phone.
Future<void> usePasskey(BuildContext context) async {
  final auth = context.read<AuthRepository>();
  final campaign = GoRouterState.of(context).uri.queryParameters['campaign'];
  SignInStep? step;
  await worked(() async {
    step = await auth.signInWithPasskey();
  }());
  if (step == null || !context.mounted) return;
  context.read<Session>().entryCampaign = campaign;
  await followSignIn(context, step!);
}

/// Passkey and linked assistants.
void moreWaysToSignIn(BuildContext context) => showSheet(
  context,
  'Sign in faster',
  (sheet) => VStack(18, [
    RowsCard(gap: 14, [
      LinkRow(
        'Use a passkey',
        sub: 'Face, fingerprint or screen lock',
        icon: KIcons.shieldTick,
        onTap: () {
          Navigator.pop(sheet);
          context.read<Session>().signIn(Role.creator);
        },
      ),
      LinkRow(
        'Continue with ChatGPT',
        sub: 'If you linked it in settings',
        icon: KIcons.chatRoundDots,
        onTap: () {
          Navigator.pop(sheet);
          context.push('/login/authenticator');
        },
      ),
    ]),
    Btn('Use an email code', () => Navigator.pop(sheet), kind: BtnKind.outline),
  ]),
);

/// Goes where the answer to a code leads.
Future<void> followSignIn(BuildContext context, SignInStep step) async {
  final router = GoRouter.of(context), session = context.read<Session>();
  switch (step) {
    case WrongCode():
      return;
    case NeedsTwoStep():
      router.push('/login/authenticator');
    case NeedsSetup():
      router.go('/setup/role');
    case SignedIn(:final role):
      await session.signIn(role);
      if (session.entryCampaign != null) {
        router.go(session.finishEntry(session.home));
      }
  }
}

class AuthenticatorView extends StatefulWidget {
  const AuthenticatorView({super.key});

  @override
  State<AuthenticatorView> createState() => _AuthenticatorViewState();
}

class _AuthenticatorViewState extends State<AuthenticatorView> {
  String _code = '';
  bool _busy = false, _wrong = false;

  Future<void> _done([String? backup]) async {
    if (_busy) return;
    setState(() => _busy = true);
    SignInStep? step;
    await worked(() async {
      step = await context.read<AuthRepository>().checkTwoStep(backup ?? _code);
    }());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _wrong = step is WrongCode;
    });
    if (step case final step?) await followSignIn(context, step);
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    title: 'One more step',
    sub: 'From your authenticator app, or a backup code.',
    children: [
      CodeBoxes(6, _code, wrong: _wrong, (v) {
        setState(() {
          _code = v;
          _wrong = false;
        });
        if (v.length == 6) _done();
      }),
      if (_wrong)
        KText(
          'That code didn’t match. Check it and try again.',
          m(14),
          color: context.k.amberText,
          align: TextAlign.center,
        ),
      Btn('Verify and sign in', _done, enabled: _code.length == 6, busy: _busy),
      Btn('Use a backup code', _backup, kind: BtnKind.outline),
      LinkText('', 'Back to sign in', () => goBack(context, '/login')),
    ],
  );

  void _backup() => showSheet(context, 'Use a backup code', (sheet) {
    var text = '';
    return StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        KText(
          'Enter a code you saved. Each works once.',
          r(14),
          color: sheet.k.muted,
        ),
        Field(
          'Backup code',
          hint: 'Enter one code',
          onChanged: (v) => set(() => text = v),
        ),
        Btn('Sign in', () {
          Navigator.pop(sheet);
          _done(text.trim());
        }, enabled: text.trim().length >= 8),
      ]),
    );
  });
}
