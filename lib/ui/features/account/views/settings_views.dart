import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../profile/views/profile_views.dart';
import '../../sign_in/views/sign_in_view.dart';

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
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: 'Settings',
      children: [
        RowsCard([
          LinkRow(
            'Jovination',
            sub: '@jovination',
            photo: Photos.jovination,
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
            sub: 'Instagram and TikTok connected',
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
            sub: 'M-Pesa · ${a.phone}',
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
    ),
  );

  void _deleteWithBalance(BuildContext context) => showSheet(
    context,
    'Delete account',
    (sheet) => LoadPage(
      load: context.read<MoneyRepository>().wallet,
      placeholder: Sample.wallet,
      builder: (_, w, _) => VStack(18, [
        KText(
          w.available == 0
              ? 'Your profile, campaigns and messages will be deleted.'
              : 'Your profile, campaigns and messages will be deleted. Withdraw your balance of TSH ${MoneyText.group(w.available)} first.',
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
  const NameView({super.key, required this.name, required this.onLegalName});

  final String name;
  final void Function(BuildContext, String) onLegalName;

  @override
  State<NameView> createState() => _NameViewState();
}

class _NameViewState extends State<NameView> {
  late String _name = widget.name;

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: 'Your name',
      gap: 20,
      footer: [
        Btn('Save name', () {
          toast(context, 'Saved');
          goBack(context);
        }, enabled: _name.trim().isNotEmpty),
      ],
      children: [
        Field(
          'Display name',
          icon: KIcons.profile,
          value: _name,
          onChanged: (v) => setState(() => _name = v),
        ),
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
            'It must match your NIDA. You stay verified while we check a new name.',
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

  bool get _ok => RegExp(r'^\S+@\S+\.\S+$').hasMatch(_next);

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, save) => KPage(
      title: 'Email',
      gap: 20,
      footer: [
        Btn(
          'Send verification code',
          () => _confirm(context, a, save),
          enabled: _ok,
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

  void _confirm(
    BuildContext context,
    Account a,
    Future<void> Function(Account) save,
  ) {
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
            Navigator.pop(sheet);
            await save(a.copyWith(email: email));
            if (context.mounted) toast(context, 'Email changed');
          }, enabled: code.length == 4),
          Btn(
            'Send a new code',
            () => toast(sheet, 'New code sent'),
            kind: BtnKind.light,
          ),
        ]),
      ),
    );
  }
}

class TwoStepView extends StatelessWidget {
  const TwoStepView({super.key});

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, save) => KPage(
      title: '2-step verification',
      footer: [
        Btn('Open authenticator app', () => _turnOn(context, a, save)),
        Btn(
          'Copy setup key',
          () => copyText(context, 'KRIETAS-SETUP-KEY', 'Key copied'),
          kind: BtnKind.outline,
        ),
      ],
      children: [
        const MarkHero(
          KIcons.shieldTick,
          'Lock it twice',
          'After your email code, we also ask for a code from your phone.',
        ),
        KCard([
          for (final (i, (t, s)) in const [
            ('Install an authenticator app', 'Google Authenticator or Authy'),
            (
              'Add Krietas with the setup key',
              'It takes one tap on this phone',
            ),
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
              onTap: () => context.push(
                '${context.read<Session>().home}/settings/backup-codes',
              ),
            ),
            LinkRow(
              'Turn off',
              sub: 'You need a code to do this',
              icon: KIcons.lock,
              onTap: () => _turnOff(context, a, save),
            ),
          ]),
      ],
    ),
  );

  void _turnOn(
    BuildContext context,
    Account a,
    Future<void> Function(Account) save,
  ) {
    final home = context.read<Session>().home;
    var code = '';
    showSheet(
      context,
      'Enter the 6-digit code',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText('From your authenticator app.', r(14), color: sheet.k.muted),
          CodeBoxes(6, code, onWhite: false, (v) => set(() => code = v)),
          Btn('Turn on', () {
            Navigator.pop(sheet);
            save(a.copyWith(twoStep: true));
            context.push('$home/settings/backup-codes');
          }, enabled: code.length == 6),
        ]),
      ),
    );
  }

  void _turnOff(
    BuildContext context,
    Account a,
    Future<void> Function(Account) save,
  ) {
    var code = '';
    showSheet(
      context,
      'Turn off 2-step verification?',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'Your account is less safe without it. Enter a code to continue.',
            r(14),
            color: sheet.k.muted,
          ),
          Field(
            'Authenticator or backup code',
            hint: '000000',
            keyboard: TextInputType.number,
            onChanged: (v) => set(() => code = v.trim()),
          ),
          Btn('Keep it on', () => Navigator.pop(sheet), kind: BtnKind.light),
          Btn(
            'Turn off',
            () {
              Navigator.pop(sheet);
              save(a.copyWith(twoStep: false));
              toast(context, '2-step verification is off');
            },
            kind: BtnKind.danger,
            enabled: code.length >= 6,
          ),
        ]),
      ),
    );
  }
}

class BackupCodesView extends StatelessWidget {
  const BackupCodesView({super.key});

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Backup codes',
    footer: [
      Btn('Download codes', () {
        // The server makes these codes and there is none yet, so nothing may
        // claim that they were kept.
        toast(
          context,
          'Your codes aren’t ready yet. Nothing was saved.',
          icon: KIcons.lock,
        );
      }),
      Btn('I saved them', () => goBack(context), kind: BtnKind.light),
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
              'Each code works once if you lose your phone.',
              r(15),
              color: const Color(0xB3FFFFFF),
              align: TextAlign.center,
            ),
          ),
          TileRow(columns: 2, [
            for (var i = 0; i < 8; i++)
              Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x1AFFFFFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: KText('•••• ••••', m(16), color: Colors.white),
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
        Btn('Add a passkey', () {
          save(
            a.copyWith(
              passkeys: [...a.passkeys, ('New passkey', '27 Dec 2026')],
            ),
          );
          toast(context, 'Passkey added');
        }),
      ],
      children: [
        const MarkHero(
          KIcons.lock,
          'Sign in with your face',
          'No email code to wait for. Works with your face, fingerprint or phone PIN.',
        ),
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
                    save(a.copyWith(passkeys: [...a.passkeys]..removeAt(i)));
                    toast(context, 'Removed');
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
          'Use Krietas inside your assistant. You choose what each app can do.',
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
    return KPage(
      title: 'Notifications',
      children: [
        RowsCard([
          row('In the app', 'Alerts in your bell'),
          row('Email', 'Updates sent to your inbox'),
          row('Push', 'On this phone'),
        ]),
        KText('What you hear about', b(14), color: context.k.muted),
        RowsCard([for (final t in topics) row(t)]),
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

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: 'Delete account',
      gap: 20,
      footer: [
        Btn(
          'Delete permanently',
          () => context.read<Session>().signOut(),
          kind: BtnKind.danger,
          enabled: _email == a.email && _code.length == 4,
        ),
      ],
      children: [
        VStack(8, [
          KText('This can’t be undone', h(32)),
          KText(
            'Your profile, campaigns, messages and all your data are deleted.',
            r(16),
          ),
        ]),
        Field(
          'Type your email to confirm',
          icon: KIcons.send,
          hint: a.email,
          keyboard: TextInputType.emailAddress,
          onChanged: (v) => setState(() => _email = v.trim()),
        ),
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
      'You can withdraw from TSH 10,000 to M-Pesa, Mixx by Yas or Airtel Money.',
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
            'No answer with those words. Message support and we’ll reply by email.',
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
  String _about = 'Payments and payouts', _text = '';

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Message support',
    gap: 20,
    footer: [
      Btn('Send message', () {
        toast(context, 'Message sent');
        goBack(context, context.read<Session>().home);
      }, enabled: _text.trim().isNotEmpty),
    ],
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
        for (final (t, s, icon) in const [
          (
            'Terms of service',
            'The rules for using Krietas',
            KIcons.documentText,
          ),
          ('Privacy policy', 'What we collect and why', KIcons.lock),
          ('Community guidelines', 'What is welcome on Krietas', KIcons.lock),
          ('Cookies', 'What we store on this phone', KIcons.lock),
        ])
          LinkRow(
            t,
            sub: s,
            icon: icon,
            onTap: () => toast(context, 'Opening link', icon: KIcons.globe),
          ),
      ]),
    ],
  );
}
