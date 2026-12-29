import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/build_config.dart';
import '../../../../app/phone_alerts.dart';
import '../../../../app/session.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../profile/views/profile_views.dart';
import '../../sign_in/views/sign_in_view.dart';
import 'two_step.dart';

/// Loads the account and gives pages a way to save it.
class AccountPage extends StatelessWidget {
  const AccountPage(this.builder, {super.key});

  final Widget Function(BuildContext, Account, Future<void> Function(Account))
  builder;

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<AccountRepository>().account,
    placeholder: Sample.account,
    builder: (context, a, _) =>
        builder(context, a, context.read<AccountRepository>().saveAccount),
  );
}

String themeName(String t) => switch (t) {
  'light' => 'Light',
  'dark' => 'Dark',
  _ => 'Match my device',
};

/// The shared second half of the settings page, for every kind of account.
List<Widget> commonSettings(
  BuildContext context,
  Account a,
  String home, {
  String? nameSub,
  String nameTitle = 'Name',

  /// An admin's own page, without connected apps and help.
  bool mine = false,
}) => [
  SettingsGroup('Sign in and security', [
    LinkRow(
      nameTitle,
      sub: nameSub,
      icon: KIcons.profile,
      onTap: () => context.push('$home/settings/name'),
    ),
    LinkRow(
      'Email',
      sub: a.email,
      icon: KIcons.send,
      onTap: () => context.push('$home/settings/email'),
    ),
    LinkRow(
      '2-step verification',
      sub: a.twoStep ? 'On' : 'Off',
      icon: KIcons.lock,
      onTap: () => context.push('$home/settings/two-step'),
    ),
    LinkRow(
      'Passkeys',
      sub: a.passkeys.isEmpty ? 'None yet' : '${a.passkeys.length} saved',
      icon: KIcons.shieldTick,
      onTap: () => context.push('$home/settings/passkeys'),
    ),
    if (!mine)
      LinkRow(
        'Blocked people',
        icon: KIcons.closeCircle,
        onTap: () => context.push('$home/settings/blocked'),
      ),
    // Assistants are linked on krietas.com.
    if (!mine && isSample(context))
      LinkRow(
        'Connected apps',
        sub: a.apps.isEmpty ? 'ChatGPT and Claude' : a.apps.join(' and '),
        icon: KIcons.link,
        onTap: () => context.push('$home/settings/apps'),
      ),
  ]),
  SettingsGroup('Preferences', [
    LinkRow(
      'Notifications',
      icon: KIcons.bell,
      onTap: () => context.push('$home/settings/alerts'),
    ),
    LinkRow(
      'Appearance',
      sub: themeName(context.watch<Session>().theme),
      icon: KIcons.moon,
      onTap: () => context.push('$home/settings/appearance'),
    ),
  ]),
  if (!mine)
    SettingsGroup('Help', [
      LinkRow(
        'Help centre',
        icon: KIcons.help,
        onTap: () => context.push('/help'),
      ),
      LinkRow(
        'Terms and privacy',
        icon: KIcons.documentText,
        onTap: () => context.push('/terms'),
      ),
    ]),
];

class SettingsGroup extends StatelessWidget {
  const SettingsGroup(this.title, this.rows, {super.key});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) =>
      VStack(10, [KText(title, b(14), color: context.k.muted), RowsCard(rows)]);
}

class CreatorSettingsView extends StatelessWidget {
  const CreatorSettingsView({super.key});

  @override
  Widget build(BuildContext context) => AccountPage((context, a, _) {
    final me = context.read<ProfileRepository>().ownerProfile(Role.creator);
    return KPage(
      title: 'Settings',
      children: [
        RowsCard([
          LinkRow(
            me.name,
            sub: me.handle,
            photo: me.photo,
            size: 56,
            onTap: () => context.go('/c/profile'),
          ),
        ]),
        SettingsGroup('Your profile', [
          LinkRow(
            'Profile',
            icon: KIcons.edit2,
            onTap: () => context.push('/c/profile/edit'),
          ),
          LinkRow(
            'Social accounts',
            sub: isSample(context)
                ? 'Instagram and TikTok connected'
                : 'Instagram, TikTok and YouTube',
            icon: KIcons.link,
            onTap: () => context.push('/c/socials'),
          ),
          LinkRow(
            'Price range',
            sub: creatorPriceLabel(
              context.read<ProfileRepository>().ownerProfile(Role.creator),
            ),
            icon: KIcons.tag,
            onTap: () => context.push('/c/price'),
          ),
          LinkRow(
            'Verification',
            sub: switch (a.kyc) {
              Kyc.approved => 'Identity approved',
              Kyc.review => 'Under review',
              Kyc.declined => 'Needs a new photo',
              Kyc.none => 'Not started',
            },
            icon: KIcons.shieldTick,
            onTap: () => context.push('/c/verification'),
          ),
          LinkRow(
            'Withdrawals',
            sub: isSample(context)
                ? 'M-Pesa · ${a.phone}'
                : 'Where your money goes',
            icon: KIcons.moneySend,
            onTap: () => context.push('/c/withdrawals'),
          ),
        ]),
        ...commonSettings(context, a, '/c'),
        Btn(
          'Delete account',
          () => _deleteWithBalance(context),
          kind: BtnKind.danger,
        ),
      ],
    );
  });

  void _deleteWithBalance(BuildContext context) => showSheet(
    context,
    'Delete account',
    (sheet) => LoadPage(
      load: context.read<MoneyRepository>().wallet,
      placeholder: Sample.wallet,
      builder: (_, w, _) => VStack(18, [
        KText(
          w.available == 0
              ? 'Your account and messages will be deleted.'
              : 'Withdraw your TSH ${MoneyText.group(w.available)} first.',
          r(16),
        ),
        if (w.available > 0)
          Btn('Withdraw balance', () {
            Navigator.pop(sheet);
            context.push('/c/withdraw');
          }),
        Btn('Continue to delete', () {
          Navigator.pop(sheet);
          context.push('/c/settings/delete');
        }, kind: BtnKind.danger),
        Btn('Cancel', () => Navigator.pop(sheet), kind: BtnKind.light),
      ]),
    ),
  );
}

class NameView extends StatefulWidget {
  const NameView(this.role, {super.key, required this.onLegalName});

  final Role role;
  final void Function(BuildContext, String) onLegalName;

  @override
  State<NameView> createState() => _NameViewState();
}

class _NameViewState extends State<NameView> {
  late String _name = context
      .read<ProfileRepository>()
      .ownerProfile(widget.role)
      .name;
  bool _busy = false;

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: 'Your name',
      gap: 20,
      footer: [
        Btn(
          'Save name',
          () async {
            setState(() => _busy = true);
            final done = await worked(
              context.read<AccountRepository>().rename(
                widget.role,
                _name.trim(),
              ),
            );
            if (!mounted) return;
            setState(() => _busy = false);
            if (!done || !context.mounted) return;
            toast(context, 'Saved');
            goBack(context);
          },
          enabled: _name.trim().isNotEmpty,
          busy: _busy,
        ),
      ],
      children: [
        Field(
          'Display name',
          icon: KIcons.profile,
          value: _name,
          onChanged: (v) => setState(() => _name = v),
        ),
        if (widget.role != Role.admin || isSample(context))
          KCard([
            Row(
              children: [
                Expanded(child: KText('Legal name', b(16))),
                if (a.kyc == Kyc.approved)
                  const StatusBadge('Verified', Tone.good),
              ],
            ),
            KText(a.legalName, m(16)),
            KText(
              'Must match your NIDA. We check new names.',
              r(14),
              color: context.k.muted,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: SmallBtn(
                'Update legal name',
                () => widget.onLegalName(context, a.legalName),
                kind: BtnKind.light,
              ),
            ),
          ]),
      ],
    ),
  );
}

class EmailView extends StatefulWidget {
  const EmailView({super.key});

  @override
  State<EmailView> createState() => _EmailViewState();
}

class _EmailViewState extends State<EmailView> {
  String _next = '';
  bool _busy = false;

  Future<void> _send(BuildContext context) async {
    setState(() => _busy = true);
    final sent = await worked(
      context.read<AccountRepository>().sendEmailCode(_next),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (sent && context.mounted) _confirm(context);
  }

  bool get _ok => RegExp(r'^\S+@\S+\.\S+$').hasMatch(_next);

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: 'Email',
      gap: 20,
      footer: [
        Btn(
          'Send verification code',
          () => _send(context),
          enabled: _ok,
          busy: _busy,
        ),
      ],
      children: [
        KCard([
          Row(
            children: [
              Expanded(
                child: VStack(2, align: CrossAxisAlignment.start, [
                  KText('Current email', r(14), color: context.k.muted),
                  KText(a.email, b(16)),
                ]),
              ),
              const StatusBadge('Primary', Tone.quiet),
            ],
          ),
        ]),
        Field(
          'New email',
          icon: KIcons.send,
          hint: 'you@hello.com',
          keyboard: TextInputType.emailAddress,
          onChanged: (v) => setState(() => _next = v.trim()),
        ),
        KText(
          'We check the new address before we change it.',
          r(14),
          color: context.k.muted,
        ),
      ],
    ),
  );

  void _confirm(BuildContext context) {
    final email = _next;
    var code = '';
    showSheet(
      context,
      'Enter code',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'We sent a 4-digit code to your new email.',
            r(14),
            color: sheet.k.muted,
          ),
          CodeBoxes(4, code, onWhite: false, (v) => set(() => code = v)),
          Btn('Confirm email', () async {
            final twoStep = await askTwoStep(context);
            if (twoStep == null || !context.mounted) return;
            final done = await worked(
              context.read<AccountRepository>().changeEmail(
                email,
                code,
                twoStep: twoStep,
              ),
            );
            if (!done) return;
            if (sheet.mounted) Navigator.pop(sheet);
            if (context.mounted) toast(context, 'Email changed');
          }, enabled: code.length == 4),
          Btn('Send a new code', () async {
            final sent = await worked(
              context.read<AccountRepository>().sendEmailCode(email),
            );
            if (sent && sheet.mounted) toast(sheet, 'New code sent');
          }, kind: BtnKind.light),
        ]),
      ),
    );
  }
}

class TwoStepView extends StatelessWidget {
  const TwoStepView({super.key});

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: '2-step verification',
      footer: [
        if (!a.twoStep || isSample(context))
          Btn('Copy setup key', () => _start(context)),
      ],
      children: [
        const MarkHero(
          KIcons.shieldTick,
          'Lock it twice',
          'We also ask for a code from your phone.',
        ),
        KCard([
          for (final (i, (t, s)) in const [
            ('Install an authenticator app', 'Google Authenticator or Authy'),
            ('Copy the setup key', 'Then add it in the app'),
            ('Enter the 6-digit code', 'Then save your backup codes'),
          ].indexed)
            Row(
              spacing: 12,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Brand.green,
                    shape: BoxShape.circle,
                  ),
                  child: KText('${i + 1}', b(16), color: Colors.black),
                ),
                Expanded(child: TitleSub(t, s)),
              ],
            ),
        ]),
        if (a.twoStep)
          RowsCard([
            LinkRow(
              'New backup codes',
              sub: 'If you lost the old ones',
              icon: KIcons.documentText,
              onTap: () => _newCodes(context),
            ),
            LinkRow(
              'Turn off',
              sub: 'You need a code to do this',
              icon: KIcons.lock,
              onTap: () => _turnOff(context),
            ),
          ]),
      ],
    ),
  );

  static void _show(BuildContext context, List<String> codes) => context.push(
    '${context.read<Session>().home}/settings/backup-codes',
    extra: codes,
  );

  Future<void> _start(BuildContext context) async {
    String? key;
    await worked(() async {
      key = await context.read<AccountRepository>().setupKey();
    }());
    if (key == null || !context.mounted) return;
    copyText(context, key!, 'Key copied');
    _turnOn(context, key!);
  }

  Future<void> _newCodes(BuildContext context) async {
    final code = isSample(context) ? '' : await askCode(context);
    if (code == null || !context.mounted) return;
    List<String>? codes;
    await worked(() async {
      codes = await context.read<AccountRepository>().newBackupCodes(code);
    }());
    if (codes != null && context.mounted) _show(context, codes!);
  }

  void _turnOn(BuildContext context, String key) {
    var code = '';
    showSheet(
      context,
      'Enter the 6-digit code',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'Add this key to your authenticator app.',
            r(14),
            color: sheet.k.muted,
          ),
          Tap(
            label: 'Copy setup key',
            onTap: () => copyText(sheet, key, 'Key copied'),
            child: KCard(padding: const EdgeInsets.all(16), [
              KText(key, b(15)),
            ]),
          ),
          CodeBoxes(6, code, onWhite: false, (v) => set(() => code = v)),
          Btn('Turn on', () async {
            List<String>? codes;
            await worked(() async {
              codes = await context.read<AccountRepository>().turnOnTwoStep(
                code,
              );
            }());
            if (codes == null) return;
            if (sheet.mounted) Navigator.pop(sheet);
            if (context.mounted) _show(context, codes!);
          }, enabled: code.length == 6),
        ]),
      ),
    );
  }

  void _turnOff(BuildContext context) {
    var code = '';
    showSheet(
      context,
      'Turn off 2-step verification?',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'Your account is less safe without it.',
            r(14),
            color: sheet.k.muted,
          ),
          Field(
            'Authenticator or backup code',
            hint: '000000',
            keyboard: TextInputType.visiblePassword,
            onChanged: (v) => set(() => code = v.trim()),
          ),
          Btn('Keep it on', () => Navigator.pop(sheet), kind: BtnKind.light),
          Btn(
            'Turn off',
            () async {
              Navigator.pop(sheet);
              final done = await worked(
                context.read<AccountRepository>().turnOffTwoStep(code),
              );
              if (done && context.mounted) {
                toast(context, '2-step verification is off');
              }
            },
            kind: BtnKind.danger,
            enabled: code.length >= 6,
          ),
        ]),
      ),
    );
  }
}

/// Shown once, right after they were made.
class BackupCodesView extends StatelessWidget {
  const BackupCodesView(this.codes, {super.key});

  final List<String> codes;

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Backup codes',
    footer: [
      if (codes.isNotEmpty)
        Btn(
          'Download codes',
          () => savePdf(
            context,
            file: 'krietas-backup-codes.pdf',
            title: 'Backup codes',
            subtitle: 'Each code works once.',
            rows: [for (final (i, c) in codes.indexed) ('Code ${i + 1}', c)],
            done: 'Codes saved',
          ),
        ),
      Btn(
        codes.isEmpty ? 'Go back' : 'I saved them',
        () => goBack(context),
        kind: BtnKind.light,
      ),
    ],
    children: [
      KCard(
        radius: 36,
        gradient: Brand.money,
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        [
          const Center(child: RingMark(KIcons.checklist)),
          Center(child: KText('Keep these safe', h(32), color: Colors.white)),
          Center(
            child: KText(
              codes.isEmpty
                  ? 'Codes are shown only once.'
                  : 'Each code works once if you lose your phone.',
              r(15),
              color: const Color(0xB3FFFFFF),
              align: TextAlign.center,
            ),
          ),
          if (codes.isNotEmpty)
            TileRow(columns: 2, [
              for (final code in codes)
                Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x1AFFFFFF),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: KText(code, m(16), color: Colors.white),
                ),
            ]),
        ],
      ),
    ],
  );
}

class PasskeysView extends StatelessWidget {
  const PasskeysView({super.key});

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, save) => KPage(
      title: 'Passkeys',
      footer: [
        if (isSample(context) || BuildConfig.passkeys)
          Btn('Add a passkey', () async {
            var added = false;
            final accounts = context.read<AccountRepository>();
            await worked(() async {
              added = await accounts.addPasskey();
            }());
            if (added && context.mounted) toast(context, 'Passkey added');
          }),
      ],
      children: [
        const MarkHero(
          KIcons.lock,
          'Sign in with your face',
          'Use your face, fingerprint or phone PIN.',
        ),
        if (!isSample(context) && !BuildConfig.passkeys)
          KText('Add passkeys on krietas.com.', r(14), color: context.k.muted),
        if (a.passkeys.isNotEmpty)
          RowsCard([
            for (final (i, (device, day)) in a.passkeys.indexed)
              LinkRow(
                device,
                sub: 'Added $day',
                icon: device.contains('Chrome') ? KIcons.globe : KIcons.mobile,
                trailing: Tap(
                  label: 'Remove $device',
                  onTap: () async {
                    final yes = await confirm(
                      context,
                      title: 'Remove this passkey?',
                      sub: 'You’ll need an email code to sign in on that device.',
                      action: 'Remove',
                      quiet: true,
                    );
                    if (!yes || !context.mounted) return;
                    final done = await worked(
                      context.read<AccountRepository>().removePasskey(i),
                    );
                    if (done && context.mounted) toast(context, 'Removed');
                  },
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      widthFactor: 1,
                      child: KText('Remove', b(14)),
                    ),
                  ),
                ),
              ),
          ]),
      ],
    ),
  );
}

class AppsView extends StatelessWidget {
  const AppsView({super.key});

  static const _search = 'Chat search';

  @override
  Widget build(BuildContext context) => AccountPage((context, a, save) {
    void flip(String app) => save(
      a.copyWith(
        apps: a.apps.contains(app)
            ? ({...a.apps}..remove(app))
            : {...a.apps, app},
      ),
    );
    return KPage(
      title: 'Connected apps',
      children: [
        KText(
          'You choose what each app can do.',
          r(14),
          color: context.k.muted,
        ),
        for (final app in const ['ChatGPT', 'Claude'])
          KCard(radius: 28, padding: const EdgeInsets.all(16), [
            LinkRow(
              app,
              sub: a.apps.contains(app)
                  ? 'Can read your campaigns'
                  : 'Not connected',
              icon: KIcons.chatRoundDots,
              trailing: a.apps.contains(app)
                  ? SmallBtn('Disconnect', () {
                      flip(app);
                      toast(context, 'Disconnected');
                    }, kind: BtnKind.danger)
                  : SmallBtn('Connect', () {
                      flip(app);
                      toast(context, '$app is ready');
                    }),
            ),
          ]),
        KCard(radius: 28, padding: const EdgeInsets.all(16), [
          SwitchRow(
            'Show my profile in chat search',
            a.apps.contains(_search),
            () => flip(_search),
            sub: 'People can find your public profile',
          ),
        ]),
      ],
    );
  });
}

/// People this person blocked, to let them back in.
class BlockedView extends StatelessWidget {
  const BlockedView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<List<Blocked>>(
    load: context.read<AccountRepository>().blocked,
    placeholder: const [(id: '', name: 'Someone')],
    builder: (context, people, _) => KPage(
      title: 'Blocked people',
      children: [
        KText(
          people.isEmpty
              ? 'You haven’t blocked anyone.'
              : 'You and they can’t send each other messages.',
          r(14),
          color: context.k.muted,
        ),
        if (people.isNotEmpty)
          RowsCard([
            for (final p in people)
              LinkRow(
                p.name,
                icon: KIcons.profile,
                trailing: Tap(
                  label: 'Unblock ${p.name}',
                  onTap: () => unblockPerson(context, p.id, p.name),
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      widthFactor: 1,
                      child: KText('Unblock', b(14)),
                    ),
                  ),
                ),
              ),
          ]),
      ],
    ),
  );
}

class SwitchRow extends StatelessWidget {
  const SwitchRow(this.title, this.on, this.onChanged, {super.key, this.sub});

  final String title;
  final String? sub;
  final bool on;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(child: TitleSub(title, sub)),
      KSwitch(on, (_) => onChanged(), label: title),
    ],
  );
}

class AlertsView extends StatelessWidget {
  const AlertsView({super.key, this.topics = creatorTopics});

  static const creatorTopics = [
    'Campaigns and proposals',
    'Work and revisions',
    'Payments and withdrawals',
    'Messages',
    'Reviews',
  ];

  final List<String> topics;

  @override
  Widget build(BuildContext context) => AccountPage((context, a, save) {
    Widget row(String x, [String? sub]) => SwitchRow(
      x,
      a.alerts.contains(x),
      () => save(
        a.copyWith(
          alerts: a.alerts.contains(x)
              ? ({...a.alerts}..remove(x))
              : {...a.alerts, x},
        ),
      ),
      sub: sub,
    );
    final phone = context.watch<PhoneAlerts>();
    return KPage(
      title: 'Notifications',
      children: [
        RowsCard([
          row('In the app', 'Alerts in your bell'),
          row('Email', 'Updates sent to your inbox'),
          if (isSample(context))
            row('Push', 'On this phone')
          else if (phone.available)
            SwitchRow('Push', phone.on, () async {
              if (phone.on) return phone.turnOff();
              if (!await phone.turnOn() && context.mounted) {
                toast(
                  context,
                  'Allow notifications in your phone’s settings first',
                  icon: KIcons.bell,
                );
              }
            }, sub: 'On this phone'),
        ]),
        KText('What you hear about', b(14), color: context.k.muted),
        RowsCard([
          for (final t in topics)
            if (t != 'Reviews' || isSample(context)) row(t),
        ]),
      ],
    );
  });
}

class AppearanceView extends StatelessWidget {
  const AppearanceView({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    return KPage(
      title: 'Appearance',
      children: [
        RowsCard([
          for (final (id, icon, sub) in const [
            ('system', KIcons.mobile, 'Changes with your phone'),
            ('light', KIcons.star, null),
            ('dark', KIcons.moon, null),
          ])
            LinkRow(
              themeName(id),
              sub: sub,
              icon: icon,
              onTap: () => session.setTheme(id),
              trailing: RadioDot(session.theme == id),
            ),
        ]),
      ],
    );
  }
}

class DeleteAccountView extends StatefulWidget {
  const DeleteAccountView({super.key});

  @override
  State<DeleteAccountView> createState() => _DeleteAccountViewState();
}

class _DeleteAccountViewState extends State<DeleteAccountView> {
  String _email = '', _code = '';
  bool _sent = false, _busy = false;

  Future<void> _delete() async {
    final session = context.read<Session>();
    final accounts = context.read<AccountRepository>();
    final twoStep = await askTwoStep(context);
    if (twoStep == null || !mounted) return;
    setState(() => _busy = true);
    final done = await worked(
      accounts.deleteAccount(_email, _code, twoStep: twoStep),
    );
    if (done) return session.signOut();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: 'Delete account',
      gap: 20,
      footer: [
        if (!_sent)
          Btn(
            'Send me a code',
            () async {
              setState(() => _busy = true);
              final sent = await worked(
                context.read<AccountRepository>().sendDeleteCode(),
              );
              if (!mounted) return;
              setState(() {
                _busy = false;
                _sent = sent;
              });
            },
            enabled: _email == a.email,
            busy: _busy,
          )
        else
          Btn(
            'Delete permanently',
            _delete,
            kind: BtnKind.danger,
            enabled: _email == a.email && _code.length == 4,
            busy: _busy,
          ),
      ],
      children: [
        VStack(8, [
          KText('This can’t be undone', h(32)),
          KText('All your data is deleted.', r(16)),
        ]),
        Field(
          'Type your email to confirm',
          icon: KIcons.send,
          hint: a.email,
          keyboard: TextInputType.emailAddress,
          onChanged: (v) => setState(() => _email = v.trim()),
        ),
        if (_sent)
          Field(
            'Code from your email',
            icon: KIcons.send,
            hint: '0000',
            keyboard: TextInputType.number,
            onChanged: (v) => setState(() => _code = v.trim()),
          ),
      ],
    ),
  );
}

typedef HelpArticle = (
  String id,
  String topic,
  String question,
  List<String> text,
);

const _articles = <HelpArticle>[
  (
    'payments',
    'Payments and payouts',
    'When do I get paid?',
    [
      'The brand funds the project before you start. Krietas holds the money.',
      'When the brand approves your work, your payout goes to your balance right away.',
      'You can withdraw to M-Pesa, Mixx by Yas or Airtel Money.',
    ],
  ),
  (
    'verification',
    'Verification',
    'Why do you need my NIDA?',
    [
      'Tanzanian rules ask us to know who receives money. Your NIDA number and one photo are enough.',
      'Our team checks the documents and tells you as soon as it is done.',
      'The verified badge is separate. It is one payment and puts your proposals first.',
    ],
  ),
  (
    'campaigns',
    'Campaigns',
    'What happens after I send a proposal?',
    [
      'The brand reads your idea, your price and your past work, then accepts or passes.',
      'Once accepted, the brand funds the project and you can start.',
      'If something needs to change, the brand asks for a revision with a note.',
    ],
  ),
  (
    'account',
    'Account',
    'How do I sign in without a code?',
    [
      'Add a passkey in Settings. You then sign in with your face, fingerprint or phone PIN.',
      'Turn on 2-step verification to lock your account twice.',
    ],
  ),
];

class HelpView extends StatefulWidget {
  const HelpView({super.key});

  @override
  State<HelpView> createState() => _HelpViewState();
}

class _HelpViewState extends State<HelpView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final found = _articles
        .where(
          (a) => '${a.$2} ${a.$3} ${a.$4.join(' ')}'.toLowerCase().contains(q),
        )
        .toList();
    const covers = {
      'payments': (Photos.limeCase, 'Payments', 'Funding, fees, payouts'),
      'verification': (Photos.joyce, 'Verification', 'NIDA, business, badge'),
      'campaigns': (Photos.redPhone, 'Campaigns', 'Proposals and revisions'),
      'account': (Photos.goldenHour, 'Account', 'Sign in and security'),
    };
    return KPage(
      title: 'Help centre',
      footer: [Btn('Message support', () => context.push('/support'))],
      children: [
        KText('How can we help?', h(32)),
        SearchField(
          'Search for help',
          onChanged: (v) => setState(() => _query = v),
        ),
        if (q.isEmpty)
          TileRow(columns: 2, [
            for (final a in _articles)
              Tap(
                label: covers[a.$1]!.$2,
                onTap: () => context.push('/help/${a.$1}'),
                child: PhotoCaption(
                  covers[a.$1]!.$1,
                  covers[a.$1]!.$2,
                  covers[a.$1]!.$3,
                  height: 190,
                ),
              ),
          ])
        else if (found.isEmpty)
          KText(
            'No answer found. Message support.',
            r(15),
            color: context.k.muted,
          )
        else
          RowsCard([
            for (final a in found)
              LinkRow(
                a.$3,
                sub: a.$2,
                icon: KIcons.help,
                onTap: () => context.push('/help/${a.$1}'),
              ),
          ]),
      ],
    );
  }
}

class HelpArticleView extends StatelessWidget {
  const HelpArticleView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final a = _articles.firstWhere(
      (a) => a.$1 == id,
      orElse: () => _articles.first,
    );
    return KPage(
      title: a.$2,
      children: [
        KText(a.$3, h(32)),
        for (final p in a.$4) KText(p, r(16)),
        KCard([
          Row(
            spacing: 8,
            children: [
              Expanded(child: KText('Did this help?', b(16))),
              SmallBtn(
                'No',
                () => context.push('/support'),
                kind: BtnKind.light,
              ),
              SmallBtn('Yes', () {
                toast(context, 'Thank you');
                goBack(context);
              }),
            ],
          ),
        ]),
      ],
    );
  }
}

class SupportView extends StatefulWidget {
  const SupportView({super.key});

  @override
  State<SupportView> createState() => _SupportViewState();
}

class _SupportViewState extends State<SupportView> {
  String _about = 'Payments and payouts', _text = '', _email = '';
  bool _busy = false;

  Future<void> _send() async {
    final accounts = context.read<AccountRepository>();
    setState(() => _busy = true);
    final done = await worked(() async {
      // Someone who is signed in already told us where to write.
      final to = _guest ? _email : (await accounts.account()).email;
      await accounts.contactSupport(_about, to, _text.trim());
    }());
    if (!mounted) return;
    setState(() => _busy = false);
    if (!done) return;
    toast(context, 'Message sent');
    goBack(context, context.read<Session>().home);
  }

  bool get _guest => context.read<Session>().role == null;
  bool get _ready =>
      _text.trim().length >= 10 &&
      (!_guest || RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email));

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Message support',
    gap: 20,
    footer: [Btn('Send message', _send, enabled: _ready, busy: _busy)],
    children: [
      Field(
        'What is it about?',
        value: _about,
        key: ValueKey(_about),
        onTap: () async {
          final x = await pickOne(
            context,
            'What is it about?',
            const [
              'Payments and payouts',
              'Verification',
              'A campaign',
              'My account',
              'Something else',
            ],
            (s) => s,
            _about,
          );
          if (x != null) setState(() => _about = x);
        },
      ),
      if (_guest)
        Field(
          'Your email',
          icon: KIcons.send,
          hint: 'you@hello.com',
          keyboard: TextInputType.emailAddress,
          onChanged: (v) => setState(() => _email = v.trim()),
        ),
      Field(
        'Your message',
        lines: 5,
        hint: 'My withdrawal still shows pending.',
        onChanged: (v) => setState(() => _text = v),
      ),
      KText('We reply by email.', r(14), color: context.k.muted),
    ],
  );
}

class TermsView extends StatelessWidget {
  const TermsView({super.key});

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Terms and privacy',
    children: [
      RowsCard([
        for (final (t, s, icon, page) in const [
          (
            'Terms of service',
            'The rules for using Krietas',
            KIcons.documentText,
            'terms',
          ),
          ('Privacy policy', 'What we collect and why', KIcons.lock, 'privacy'),
          (
            'Community guidelines',
            'What is welcome on Krietas',
            KIcons.lock,
            'guidelines/creators',
          ),
          ('Cookies', 'What we store on this phone', KIcons.lock, 'cookies'),
        ])
          LinkRow(
            t,
            sub: s,
            icon: icon,
            onTap: () => openPublicWebsite(context, 'krietas.com/$page'),
          ),
      ]),
    ],
  );
}
