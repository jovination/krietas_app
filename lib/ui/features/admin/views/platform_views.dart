import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_admin.dart';
import '../../../../domain/repositories/admin_repository.dart';
import '../../../core/kit.dart';
import '../../account/views/settings_views.dart';
import 'admin_kit.dart';
import 'assistant_views.dart';

AdminRepository _repo(BuildContext c) => c.read<AdminRepository>();

class AdminSettingsView extends StatelessWidget {
  const AdminSettingsView({super.key});

  @override
  Widget build(BuildContext context) => AccountPage(
    (context, a, _) => KPage(
      title: 'My settings',
      onBack: () => goBack(context, '/a'),
      children: [
        if (isSample(context))
          const RowsCard([
            LinkRow('Krietas team', sub: 'Owner', icon: KIcons.shieldTick),
          ]),
        ...commonSettings(
          context,
          a,
          '/a',
          nameSub: 'How others see you',
          mine: true,
        ),
        Btn('Log out', () => logOut(context), kind: BtnKind.danger),
      ],
    ),
  );
}

class PlatformView extends StatelessWidget {
  const PlatformView({super.key});

  @override
  Widget build(BuildContext context) {
    LinkRow row(KIcons icon, String title, String to) =>
        LinkRow(title, icon: icon, onTap: () => context.push(to));
    return KPage(
      title: 'Platform settings',
      onBack: () => goBack(context, '/a'),
      children: [
        SettingsGroup('Money', [
          row(KIcons.tag, 'Fees', '/a/platform/fees'),
          row(KIcons.card, 'Payment provider', '/a/provider'),
          row(KIcons.wallet, 'Campaigns and withdrawals', '/a/platform/limits'),
        ]),
        SettingsGroup('People', [
          row(KIcons.verified, 'Verified badge', '/a/platform/badge'),
          row(KIcons.gift, 'Invite rewards', '/a/platform/rewards'),
          row(KIcons.userAdd, 'New creators', '/a/platform/join'),
          row(KIcons.users, 'Admin invitations', '/a/admins'),
        ]),
        SettingsGroup('System', [
          row(KIcons.gear, 'AI setup', '/a/ai-setup'),
          row(KIcons.chartBar, 'Service budgets', '/a/budgets'),
          row(KIcons.refresh, 'Social data', '/a/platform/sync'),
        ]),
        SettingsGroup('Your account', [
          row(KIcons.lock, 'My settings', '/a/settings'),
        ]),
      ],
    );
  }
}

typedef PlatformValues = Map<String, Object>;

/// Loads the platform settings, keeps changes on the page and saves them only
/// after the admin confirms who they are.
class PlatformForm extends StatefulWidget {
  const PlatformForm({
    super.key,
    required this.title,
    required this.builder,
    this.save = 'Save changes',
    this.back = '/a/platform',
  });

  final String title, save, back;
  final List<Widget> Function(
    BuildContext,
    PlatformValues values,
    void Function(String, Object) set,
  )
  builder;

  @override
  State<PlatformForm> createState() => _PlatformFormState();
}

class _PlatformFormState extends State<PlatformForm> {
  final _changes = <String, Object>{};

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _repo(context).platform,
    placeholder: SampleAdmin.platform,
    builder: (context, p, _) => KPage(
      key: ValueKey(Skeleton.of(context)),
      title: widget.title,
      onBack: () => goBack(context, widget.back),
      footer: [
        Btn(widget.save, () async {
          final code = await confirmYou(context);
          if (code == null || !context.mounted) return;
          final done = await worked(
            _repo(context).savePlatform({..._changes}, code: code),
          );
          if (!done || !context.mounted) return;
          toast(context, 'Saved');
          goBack(context, widget.back);
        }, enabled: _changes.isNotEmpty),
      ],
      children: widget.builder(context, {
        ...p,
        ..._changes,
      }, (k, v) => setState(() => _changes[k] = v)),
    ),
  );
}

Field _field(
  String label,
  String key,
  PlatformValues v,
  void Function(String, Object) set, {
  bool number = true,
  String? hint,
}) => Field(
  label,
  value: v[key]! as String,
  hint: hint,
  keyboard: number
      ? const TextInputType.numberWithOptions(decimal: true)
      : null,
  onChanged: (t) => set(key, t),
);

SwitchLine _switch(
  String title,
  String? sub,
  String key,
  PlatformValues v,
  void Function(String, Object) set,
) => SwitchLine(title, sub, v[key] == true, (on) => set(key, on));

double _number(Object? v) =>
    double.tryParse('$v'.replaceAll(RegExp('[^0-9.]'), '')) ?? 0;

/// One settings page by its address: /a/platform/:name.
class PlatformPart extends StatelessWidget {
  const PlatformPart(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => switch (name) {
    'fees' => PlatformForm(
      title: 'Fees',
      builder: (context, v, set) {
        const price = 450000;
        int part(String key) => (price * _number(v[key]) / 100).round();
        return [
          _field('Project funding fee, paid by brands (%)', 'brandFee', v, set),
          _field('Platform fee, paid by creators (%)', 'creatorFee', v, set),
          _field('Platform checkout fee (%)', 'checkoutFee', v, set),
          _field('Provider fee (%)', 'providerFee', v, set),
          KCard([
            KText('On a TSH 450,000 campaign', b(15)),
            Fact(
              'Brand pays',
              tsh(
                price +
                    part('brandFee') +
                    part('checkoutFee') +
                    part('providerFee'),
              ),
            ),
            Fact('Creator receives', tsh(price - part('creatorFee'))),
            Fact(
              'Krietas keeps',
              tsh(part('brandFee') + part('creatorFee') + part('checkoutFee')),
            ),
          ]),
        ];
      },
    ),
    'badge' => PlatformForm(
      title: 'Verified badge',
      builder: (context, v, set) => [
        KCard([
          _switch(
            'Charge for the badge',
            'Identity checks are always required',
            'chargeBadge',
            v,
            set,
          ),
        ]),
        _field('Creator badge fee (TSH)', 'creatorBadge', v, set),
        _field('Brand badge fee (TSH)', 'brandBadge', v, set),
      ],
    ),
    'rewards' => PlatformForm(
      title: 'Invite rewards',
      builder: (context, v, set) => [
        RowsCard([
          _switch('Reward inviting creators', null, 'rewardCreators', v, set),
          _switch('Reward inviting businesses', null, 'rewardBrands', v, set),
        ]),
        _field('Creator reward (TSH)', 'creatorReward', v, set),
        _field('Business reward (TSH)', 'brandReward', v, set),
        _field('Holding period (days)', 'holdDays', v, set),
        _field('Limit per person each month (TSH)', 'monthLimit', v, set),
      ],
    ),
    'limits' => PlatformForm(
      title: 'Campaigns and withdrawals',
      builder: (context, v, set) => [
        KCard([
          _switch(
            'Accept withdrawal requests',
            'Creators ask and your team pays',
            'withdrawals',
            v,
            set,
          ),
        ]),
        _field('Minimum withdrawal (TSH)', 'minWithdrawal', v, set),
        _field('Minimum campaign budget (TSH)', 'minBudget', v, set),
        _field('Maximum campaign budget (TSH)', 'maxBudget', v, set),
      ],
    ),
    'join' => PlatformForm(
      title: 'New creators',
      builder: (context, v, set) {
        final list = [
          for (final x in '${v['categories']}'.split(','))
            if (x.isNotEmpty) x,
        ];
        return [
          KCard([
            _switch(
              'Auto-verify creators',
              'Skip manual review for new sign-ups',
              'autoVerify',
              v,
              set,
            ),
          ]),
          KText('Categories creators can pick', b(13), color: context.k.muted),
          ChipWrap(list, (_) => false, (x) async {
            final yes = await confirm(
              context,
              title: 'Remove $x?',
              sub: 'Creators can’t pick it any more.',
              action: 'Remove',
              quiet: true,
            );
            if (yes) {
              set('categories', list.where((c) => c != x).join(','));
            }
          }),
          _AddCategory((x) {
            if (!list.contains(x)) set('categories', [...list, x].join(','));
          }),
        ];
      },
    ),
    'sync' => PlatformForm(
      title: 'Social data',
      builder: (context, v, set) => [
        if (isSample(context)) ...[
          KText('Instagram data source', b(13), color: context.k.muted),
          ChipRow(
            items: const ['Automatic', 'Apify', 'Session'],
            value: v['source']! as String,
            label: (s) => s,
            onChanged: (s) => set('source', s),
          ),
        ] else
          // The server decides this one.
          KCard([Fact('Instagram data source', v['source']! as String)]),
        if (v['source'] != 'Session')
          if (isSample(context))
            Field(
              'Apify token',
              hint: 'Saved. Paste a new one to change it',
              onChanged: (_) => set('token', true),
            )
          else
            RowsCard([
              LinkRow(
                'Apify token',
                sub: v['apifyKey'] == true ? 'Saved' : 'Not added yet',
                icon: KIcons.lock,
                onTap: () => keySheet(
                  context,
                  'Apify token',
                  'Reads public Instagram pages.',
                  keys: const {'Token': 'apify_api_token'},
                  saved: v['apifyKey'] == true,
                ),
              ),
            ]),
        if (isSample(context))
          RowsCard([
            _switch(
              'Random delays',
              'Wait a little between requests',
              'delays',
              v,
              set,
            ),
            _switch('Auto-retry failed jobs', 'Up to 5 times', 'retry', v, set),
          ]),
        Btn(
          'Test connection',
          () => _test(context, 'Instagram'),
          kind: BtnKind.light,
        ),
      ],
    ),
    _ => PlatformForm(
      title: 'Email details',
      back: '/a/ai-setup',
      builder: (context, v, set) => [
        KText(
          'These show at the bottom of every email the agents send.',
          r(14),
          color: context.k.muted,
        ),
        _field('Address', 'address', v, set, number: false),
        _field('Phone', 'phone', v, set, hint: '+255 …'),
        _field('Contact page', 'contact', v, set, number: false),
        _field(
          'Social link',
          'social',
          v,
          set,
          number: false,
          hint: 'instagram.com/…',
        ),
      ],
    ),
  };
}

class _AddCategory extends StatefulWidget {
  const _AddCategory(this.onAdd);

  final ValueChanged<String> onAdd;

  @override
  State<_AddCategory> createState() => _AddCategoryState();
}

class _AddCategoryState extends State<_AddCategory> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => VStack(12, [
    Field('Add a category', controller: _text, hint: 'Music'),
    Btn('Add', () {
      final t = _text.text.trim().replaceAll(',', '');
      if (t.isEmpty) return;
      widget.onAdd(t);
      _text.clear();
    }, kind: BtnKind.light),
  ]);
}

Future<void> _saveKeys(
  BuildContext context,
  Map<String, String> keys,
  String done,
) async {
  final code = await confirmYou(context);
  if (code == null || !context.mounted) return;
  final ok = await worked(_repo(context).saveKeys(keys, code: code));
  if (ok && context.mounted) toast(context, done);
}

Future<void> _test(BuildContext context, String name) async {
  final ok = await worked(_repo(context).testService(name));
  if (ok && context.mounted) toast(context, 'Connection works');
}

/// Paste, test or remove a saved key. The key itself is never shown again.
void keySheet(
  BuildContext context,
  String name,
  String sub, {
  Map<String, String> keys = const {'API key': 'api_key'},
  String? test,
  bool saved = true,
}) {
  final typed = <String, String>{};
  final many = keys.length > 1;
  showSheet(
    context,
    name,
    (sheet) => StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        KText(sub, r(14), color: sheet.k.muted),
        for (final MapEntry(key: label, value: name) in keys.entries)
          Field(
            label,
            hint: 'Paste the new key',
            onChanged: (v) => set(
              () => v.trim().isEmpty
                  ? typed.remove(name)
                  : typed[name] = v.trim(),
            ),
          ),
        Btn(many ? 'Save keys' : 'Save key', () async {
          Navigator.pop(sheet);
          await _saveKeys(context, typed, 'Saved');
        }, enabled: typed.isNotEmpty),
        if (test != null && saved)
          Btn('Test it', () {
            Navigator.pop(sheet);
            _test(context, test);
          }, kind: BtnKind.light),
        if (saved)
          Btn(many ? 'Remove saved keys' : 'Remove key', () async {
            Navigator.pop(sheet);
            final yes = await confirm(
              context,
              title: 'Remove this key?',
              sub: 'What uses it stops until you add a new one.',
              action: 'Remove',
              quiet: true,
            );
            if (!yes || !context.mounted) return;
            await _saveKeys(context, {
              for (final name in keys.values) name: '',
            }, 'Key removed');
          }, kind: BtnKind.danger),
      ]),
    ),
  );
}

class ProviderView extends StatelessWidget {
  const ProviderView({super.key});

  @override
  Widget build(BuildContext context) => PlatformForm(
    title: 'Payment provider',
    save: 'Save settings',
    builder: (context, v, set) => [
      KCard(gradient: Brand.money, [
        KText('Balance at Snippe', r(14), color: const Color(0xB3FFFFFF)),
        Align(
          alignment: Alignment.centerLeft,
          child: switch (v['balance']) {
            final int n when n >= 0 => MoneyText(n, size: 40),
            // Snippe did not answer, or this admin may not see it.
            _ => KText('Not available', h(28), color: Colors.white),
          },
        ),
      ]),
      KCard([
        _switch(
          'Snippe',
          'Accept project funding by mobile money',
          'snippe',
          v,
          set,
        ),
      ]),
      const _TestPayment(),
      RowsCard([
        LinkRow(
          'Snippe keys',
          sub: switch ((v['snippeKey'] == true, v['snippeSigning'] == true)) {
            (true, true) => 'API key and signing key saved',
            (true, _) => 'Signing key missing',
            (_, true) => 'API key missing',
            _ => 'Not added yet',
          },
          icon: KIcons.lock,
          onTap: () => keySheet(
            context,
            'Snippe keys',
            'Copy them from your Snippe dashboard. We only show the last four characters after you save.',
            keys: const {
              'API key': 'snippe_api_key',
              'Webhook signing key': 'snippe_webhook_secret',
            },
            saved: v['snippeKey'] == true || v['snippeSigning'] == true,
          ),
        ),
        LinkRow(
          'Webhook link',
          icon: KIcons.link,
          onTap: () =>
              copyText(context, '${v['webhook']}', 'Webhook link copied'),
        ),
      ]),
      KCard([
        _switch(
          'Automatic payouts',
          'Mobile money goes out without review',
          'autoPayouts',
          v,
          set,
        ),
      ]),
      KCard([
        KText('Payout fee', b(18)),
        KText(
          'Snippe’s cost, taken from automatic withdrawals only.',
          r(13),
          color: context.k.muted,
        ),
        _field('Percentage (%)', 'payoutPercent', v, set),
        _field('Fixed amount (TSH)', 'payoutFixed', v, set),
      ]),
    ],
  );
}

class _TestPayment extends StatefulWidget {
  const _TestPayment();

  @override
  State<_TestPayment> createState() => _TestPaymentState();
}

class _TestPaymentState extends State<_TestPayment> {
  String _phone = '';

  @override
  Widget build(BuildContext context) => VStack(12, [
    Field(
      'Test phone number',
      hint: '07XXXXXXXX',
      icon: KIcons.mobile,
      keyboard: TextInputType.phone,
      onChanged: (v) => setState(() => _phone = v),
    ),
    Btn(
      'Send a test payment',
      () async {
        // It asks this phone for real money, so the amount is as low as it gets.
        final yes =
            isSample(context) ||
            await confirm(
              context,
              title: 'Send a TSH 500 request?',
              sub: 'This phone is asked to pay TSH 500 with a PIN. It is real money.',
              action: 'Send it',
            );
        if (!yes || !context.mounted) return;
        final done = await worked(_repo(context).testPayment(_phone, 500));
        if (done && context.mounted) toast(context, 'Payment test sent');
      },
      kind: BtnKind.outline,
      enabled: _phone.replaceAll(RegExp(r'\D'), '').length >= 9,
    ),
  ]);
}

class AiSetupView extends StatelessWidget {
  const AiSetupView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _repo(context).platform,
    placeholder: SampleAdmin.platform,
    builder: (context, v, _) {
      Future<void> set(String k, Object x) =>
          worked(_repo(context).turnAgent(k, x == true));
      return KPage(
        title: 'AI setup',
        onBack: () => goBack(context, '/a/friday'),
        children: [
          RowsCard([
            _switch(
              'Agents are on',
              'Turns every agent on or off',
              'agents',
              v,
              set,
            ),
            _switch(
              'Agents can use tools',
              'They can act, not only answer',
              'tools',
              v,
              set,
            ),
          ]),
          SettingsGroup('Keys', [
            for (final (icon, name, sub, key) in const [
              (
                KIcons.chatRoundDots,
                'Groq',
                'Runs FRIDAY and the agents.',
                'api_key',
              ),
              (
                KIcons.globe,
                'Firecrawl',
                'Reads public business websites.',
                'firecrawl_api_key',
              ),
              (
                KIcons.send,
                'Mailmoose',
                'Sends emails that expect a reply.',
                'mailmoose_api_key',
              ),
            ])
              LinkRow(
                name,
                icon: icon,
                trailing: v[name] == true ? const CheckDot() : null,
                onTap: () => keySheet(
                  context,
                  name,
                  sub,
                  keys: {'API key': key},
                  test: name,
                  saved: v[name] == true,
                ),
              ),
          ]),
          SettingsGroup('Models', [
            if (!isSample(context))
              // One model answers for FRIDAY and every agent.
              LinkRow(
                'FRIDAY and the agents',
                sub: v['model'] == 'auto'
                    ? 'Groq · picked for you'
                    : 'Groq · ${v['model']}',
                icon: KIcons.homeSmile2,
                onTap: () => _model(context, 'FRIDAY', v),
              )
            else
              for (final (icon, name) in const [
                (KIcons.homeSmile2, 'FRIDAY'),
                (KIcons.search, 'Growth'),
                (KIcons.shieldTick, 'Support'),
              ])
                LinkRow(
                  name,
                  sub: v['model $name'] as String? ?? 'Groq',
                  icon: icon,
                  onTap: () => _model(context, name, v),
                ),
          ]),
          if (isSample(context))
            SettingsGroup('Email', [
              LinkRow(
                'Email details',
                icon: KIcons.documentText,
                onTap: () => context.push('/a/platform/email'),
              ),
            ]),
        ],
      );
    },
  );

  void _model(BuildContext context, String name, PlatformValues v) {
    var provider = v['model $name'] as String? ?? 'Groq';
    var model = '';
    showSheet(
      context,
      '$name’s model',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            isSample(context) ? 'Pick who answers and which model.' : 'Write the name of a Groq model, or auto to let Krietas pick.',
            r(14),
            color: sheet.k.muted,
          ),
          if (isSample(context)) ...[
            KText('Provider', b(13), color: sheet.k.muted),
            ChipWrap(
              const ['Groq', 'Other'],
              (x) => x == provider,
              (x) => set(() => provider = x),
            ),
          ],
          Field(
            'Model ID',
            hint: 'Choose a model',
            onChanged: (t) => set(() => model = t.trim()),
          ),
          if (isSample(context))
            const Field('Reason for the change', hint: 'Faster answers'),
          Btn('Save', () async {
            Navigator.pop(sheet);
            if (!isSample(context)) {
              await _saveKeys(context, {'model': model}, 'Saved');
              return;
            }
            if (await confirmYou(context) == null || !context.mounted) return;
            await _repo(context).savePlatform({'model $name': provider});
            if (context.mounted) toast(context, 'Saved');
          }, enabled: model.isNotEmpty),
        ]),
      ),
    );
  }
}

class AdminInvitesView extends StatefulWidget {
  const AdminInvitesView({super.key});

  @override
  State<AdminInvitesView> createState() => _AdminInvitesViewState();
}

class _AdminInvitesViewState extends State<AdminInvitesView> {
  final _email = TextEditingController();
  String _role = 'Operations';

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  /// Saved as "email,role,days left" lines.
  static List<(String, String, int)> _read(PlatformValues v) => [
    for (final line in '${v['invited'] ?? ''}'.split('\n'))
      if (line.split(',') case [final email, final role, final days, ...])
        (email, role, int.tryParse(days) ?? 0),
  ];

  Future<bool> _run(Future<void> work, String done) async {
    final ok = await worked(work);
    if (ok && mounted) toast(context, done);
    return ok;
  }

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _repo(context).platform,
    placeholder: SampleAdmin.platform,
    builder: (context, v, _) {
      final waiting = _read(v);
      return KPage(
        title: 'Admin invitations',
        onBack: () => goBack(context, '/a/platform'),
        footer: [
          ListenableBuilder(
            listenable: _email,
            builder: (context, _) {
              final e = _email.text.trim();
              return Btn('Send invitation', () async {
                if (isSample(context) && await confirmYou(context) == null) {
                  return;
                }
                if (!context.mounted) return;
                final sent = await _run(
                  _repo(context).inviteAdmin(e, _role),
                  'Invitation sent',
                );
                if (sent && mounted) _email.clear();
              }, enabled: RegExp(r'^[^@\s,]+@[^@\s,]+\.[^@\s,]+$').hasMatch(e));
            },
          ),
        ],
        children: [
          Field(
            'Email address',
            controller: _email,
            hint: 'name@krietas.com',
            icon: KIcons.send,
            keyboard: TextInputType.emailAddress,
          ),
          RowsCard([
            for (final (icon, name, sub) in const [
              (KIcons.gear, 'Operations', 'Reviews, payouts and email'),
              (KIcons.eye, 'Support', 'Can look, can’t change anything'),
            ])
              LinkRow(
                name,
                sub: sub,
                icon: icon,
                trailing: RadioDot(
                  _role == name,
                  offBorder: Theme.brightnessOf(context) == Brightness.dark
                      ? context.k.muted
                      : null,
                ),
                onTap: () => setState(() => _role = name),
              ),
          ]),
          KText(
            'Invitations expire after seven days.',
            r(14),
            color: context.k.muted,
          ),
          if (waiting.isNotEmpty)
            SettingsGroup('Waiting', [
              for (final x in waiting)
                LinkRow(
                  x.$1,
                  sub: x.$3 < 1
                      ? '${x.$2} · expires today'
                      : '${x.$2} · expires in ${x.$3} ${x.$3 == 1 ? 'day' : 'days'}',
                  icon: KIcons.userAdd,
                  onTap: () => _open(context, x),
                ),
            ]),
        ],
      );
    },
  );

  void _open(BuildContext context, (String, String, int) x) => showSheet(
    context,
    x.$1,
    (sheet) => VStack(18, [
      KText('Invited as ${x.$2}', r(14), color: sheet.k.muted),
      Btn('Cancel invitation', () {
        Navigator.pop(sheet);
        _run(_repo(context).cancelAdminInvite(x.$1), 'Invitation cancelled');
      }, kind: BtnKind.danger),
      Btn('Keep it', () => Navigator.pop(sheet), kind: BtnKind.light),
    ]),
  );
}
