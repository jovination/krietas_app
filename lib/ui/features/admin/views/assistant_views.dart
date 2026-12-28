import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_admin.dart';
import '../../../../domain/models/admin.dart';
import '../../../../domain/repositories/admin_repository.dart';
import '../../../core/kit.dart';
import '../../money/views/money_views.dart';
import 'admin_kit.dart';
import 'admin_people_views.dart';

AdminRepository _repo(BuildContext c) => c.read<AdminRepository>();

class FridayView extends StatefulWidget {
  const FridayView({super.key});

  @override
  State<FridayView> createState() => _FridayViewState();
}

class _FridayViewState extends State<FridayView> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _talk = [
    ('Who should I follow up with?', true),
    (
      'Case Bar. Their payment failed twice yesterday and they have two creators waiting.',
      false,
    ),
  ];

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _ask() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    _text.clear();
    setState(
      () => _talk
        ..add((t, true))
        ..add(('I’m working on it. The answer shows here.', false)),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
  }

  /// The list learns its real length while it scrolls, so look again at the end.
  Future<void> _toEnd() async {
    for (var i = 0; i < 4; i++) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (_scroll.position.pixels >= end) return;
      await _scroll.animateTo(
        end,
        duration: Motion.quick,
        curve: Motion.smooth,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KPage(
      controller: _scroll,
      top: SizedBox(
        height: 48,
        child: Row(
          spacing: 10,
          children: [
            RoundBtn(
              KIcons.chevronLeft,
              () => goBack(context, '/a'),
              label: 'Back',
              glass: true,
            ),
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Brand.green,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const KIcon(KIcons.starFill, color: Colors.black),
            ),
            Expanded(
              child: TitleSub(
                'FRIDAY',
                'Agents on schedule',
                subSize: 12,
                subColor: k.tintText,
              ),
            ),
            RoundBtn(
              KIcons.moreH,
              () => context.push('/a/agents'),
              label: 'Agents and usage',
              glass: true,
            ),
          ],
        ),
      ),
      footer: [
        Glass(
          radius: 36,
          blur: 18,
          color: k.glassBar,
          padding: const EdgeInsets.fromLTRB(22, 9, 9, 9),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _ask(),
                  style: r(16).copyWith(color: k.ink),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: 'Ask FRIDAY',
                    hintStyle: r(16).copyWith(color: k.muted),
                  ),
                ),
              ),
              RoundBtn(
                KIcons.sendFill,
                _ask,
                label: 'Send',
                size: 54,
                bg: Brand.green,
                fg: Colors.black,
              ),
            ],
          ),
        ),
      ],
      children: [
        const StatRow(size: 16, [
          ('214', 'Model calls today'),
          (r'$0.41', 'Est. cost today'),
        ]),
        KCard([
          KText('Today’s report', b(16)),
          KText(
            'Two brands funded projects. One withdrawal waits for approval because the phone number changed.',
            r(14),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: SmallBtn(
              'Read the report',
              () => _report(context, 'December so far'),
            ),
          ),
        ]),
        RowsCard([
          LinkRow(
            'Leads',
            icon: KIcons.search,
            onTap: () => context.push('/a/leads'),
          ),
          LinkRow(
            'AI reports',
            icon: KIcons.chartBar,
            onTap: () => context.push('/a/ai-reports'),
          ),
          LinkRow(
            'Knowledge',
            icon: KIcons.bookmark,
            onTap: () => context.push('/a/knowledge'),
          ),
          LinkRow(
            'AI setup',
            icon: KIcons.gear,
            onTap: () => context.push('/a/ai-setup'),
          ),
        ]),
        for (final (text, mine) in _talk)
          Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 320),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: mine ? k.inkFill : k.card,
                borderRadius: BorderRadius.circular(24),
              ),
              child: KText(text, r(16), color: mine ? k.onInk : null),
            ),
          ),
      ],
    );
  }
}

class AgentsView extends StatefulWidget {
  const AgentsView({super.key});

  @override
  State<AgentsView> createState() => _AgentsViewState();
}

class _AgentsViewState extends State<AgentsView> {
  String _show = 'Routines';

  static const _routines = [
    ('Brand outreach', 'Next run 15:00'),
    ('Payout checks', 'Every 10 minutes'),
    ('Campaign matching', 'Every hour'),
    ('Lead research', 'Every day, 08:00'),
  ];

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _repo(context).platform,
    placeholder: SampleAdmin.platform,
    builder: (context, p, _) => KPage(
      title: 'AI operations',
      onBack: () => goBack(context, '/a/friday'),
      children: [
        ChipRow(
          items: const ['Routines', 'Workflows', 'Growth', 'Usage'],
          value: _show,
          label: (s) => s,
          onChanged: (s) => setState(() => _show = s),
        ),
        ...switch (_show) {
          'Workflows' => [
            const RowsCard([
              LinkRow(
                'Match creators to campaigns',
                sub: 'Ran 14:00 · 6 matches',
                icon: KIcons.check,
              ),
              LinkRow(
                'Follow up with brands',
                sub: 'Ran 13:30 · 3 emails',
                icon: KIcons.check,
              ),
            ]),
            RowsCard([
              LinkRow(
                'Lead research stopped',
                sub: 'Firecrawl ran out of credits at 11:20',
                icon: KIcons.flag,
                onTap: () => _failed(context),
              ),
            ]),
          ],
          'Growth' => [
            const KCard([
              Fact('Brands contacted', '42'),
              Fact('Replies', '9'),
              Fact('Joined this month', '5'),
              Fact('First campaigns', '3'),
            ]),
          ],
          'Usage' => [
            const KCard([
              Fact('Model calls', '214'),
              Fact('Cost today', r'$0.41'),
              Fact('Tokens today', '412K'),
              Fact('Emails left today', '61 of 100'),
            ]),
          ],
          _ => [
            RowsCard([
              for (final (name, next) in _routines)
                SwitchLine(
                  name,
                  p[name] == true ? next : 'Paused',
                  p[name] == true,
                  (v) => _repo(context).savePlatform({name: v}),
                ),
            ]),
            const KCard([
              Fact('Tokens today', '412K'),
              Fact('Emails left today', '61 of 100'),
            ]),
          ],
        },
      ],
    ),
  );

  void _failed(BuildContext context) => showSheet(
    context,
    'Lead research stopped',
    (sheet) => VStack(18, [
      KText(
        'Firecrawl ran out of credits at 11:20.',
        r(14),
        color: sheet.k.muted,
      ),
      Btn('Try again', () {
        Navigator.pop(sheet);
        toast(context, 'Trying again', icon: KIcons.refresh);
      }),
      Btn('Open service budgets', () {
        Navigator.pop(sheet);
        context.push('/a/budgets');
      }, kind: BtnKind.light),
    ]),
  );
}

/// A title, a small line and a switch.
class SwitchLine extends StatelessWidget {
  const SwitchLine(this.title, this.sub, this.on, this.onChanged, {super.key});

  final String title;
  final String? sub;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(child: TitleSub(title, sub, subSize: 13)),
      KSwitch(on, onChanged, label: title, inactiveTrack: context.darkTrack),
    ],
  );
}

void _report(BuildContext context, String title) =>
    showSheet(context, title, (sheet) {
      Btn act(String label, String done, [BtnKind kind = BtnKind.primary]) =>
          Btn(label, () {
            Navigator.pop(sheet);
            toast(context, done);
          }, kind: kind);
      return VStack(18, [
        KText(
          'Two brands funded projects. One withdrawal waits for you.',
          r(14),
          color: sheet.k.muted,
        ),
        const RowsCard([
          LinkRow(
            'Good news',
            sub: 'Funded projects are up from 5 to 7',
            icon: KIcons.check,
          ),
          LinkRow(
            'Needs attention',
            sub: 'Case Bar’s payment failed twice',
            icon: KIcons.flag,
          ),
        ]),
        act('Send to all admins', 'Report sent to all admins'),
        act('Mark as reviewed', 'Report marked as reviewed', BtnKind.light),
      ]);
    });

class AiReportsView extends StatelessWidget {
  const AiReportsView({super.key});

  @override
  Widget build(BuildContext context) => KPage(
    title: 'AI reports',
    onBack: () => goBack(context, '/a/friday'),
    footer: [
      Btn(
        'Ask for a report',
        () => toast(context, 'FRIDAY is working on it', icon: KIcons.star),
      ),
    ],
    children: [
      RowsCard([
        for (final (t, s) in const [
          ('December so far', 'Today · to review'),
          ('Payments this week', 'Friday · reviewed'),
        ])
          LinkRow(
            t,
            sub: s,
            icon: KIcons.chartBar,
            onTap: () => _report(context, t),
          ),
      ]),
    ],
  );
}

class KnowledgeView extends StatelessWidget {
  const KnowledgeView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _repo(context).platform,
    placeholder: SampleAdmin.platform,
    builder: (context, p, _) => KPage(
      title: 'Knowledge',
      onBack: () => goBack(context, '/a/friday'),
      children: [
        RowsCard([
          for (final (t, who, level) in const [
            ('Food brands reply fastest on Tuesdays', 'Growth', 'High'),
            (
              'Creators with 3 or more posts get hired more',
              'Matching',
              'High',
            ),
            (
              'Payment problems mostly come from low balance',
              'Support',
              'Medium',
            ),
          ])
            LinkRow(
              t,
              sub: p['off $t'] == true
                  ? '$who · not used'
                  : '$who · ${level.toLowerCase()} confidence',
              icon: KIcons.bookmark,
              onTap: () => _open(context, t, who, level, p['off $t'] == true),
            ),
        ]),
      ],
    ),
  );

  void _open(
    BuildContext context,
    String title,
    String who,
    String level,
    bool off,
  ) => showSheet(
    context,
    title,
    (sheet) => VStack(18, [
      KText('Learned by $who from 38 emails.', r(14), color: sheet.k.muted),
      RowsCard([
        LinkRow('Confidence', sub: level, icon: KIcons.star),
        const LinkRow(
          'Source',
          sub: 'Outreach results, December',
          icon: KIcons.documentText,
        ),
      ]),
      const Field('Reason', hint: 'Based on old emails'),
      Btn(off ? 'Restore' : 'Retire, stop using this', () async {
        Navigator.pop(sheet);
        await _repo(context).savePlatform({'off $title': !off});
        if (context.mounted) {
          toast(context, off ? 'Knowledge restored' : 'Knowledge retired');
        }
      }, kind: off ? BtnKind.primary : BtnKind.danger),
    ]),
  );
}

StatusBadge _leadBadge(LeadStage s) => switch (s) {
  LeadStage.toContact => const StatusBadge('To contact', Tone.wait),
  LeadStage.emailed => const StatusBadge('Emailed', Tone.info),
  LeadStage.interested => const StatusBadge('Interested', Tone.good),
  LeadStage.closed => const StatusBadge('Not now', Tone.quiet),
};

class LeadsView extends StatelessWidget {
  const LeadsView({super.key});

  @override
  Widget build(BuildContext context) => AdminList<Lead>(
    title: 'Leads',
    what: 'Businesses',
    load: _repo(context).leads,
    placeholder: SampleAdmin.leads,
    chips: {
      'All': (_) => true,
      'To contact': (l) => l.stage == LeadStage.toContact,
      'Emailed': (l) => l.stage == LeadStage.emailed,
      'Interested': (l) => l.stage == LeadStage.interested,
    },
    group: (_) => 'Found by Growth',
    header: (_, _) => const [
      NumberCards([('Found this week', '24'), ('Joined Krietas', '3')]),
    ],
    footer: [Btn('Find businesses', () => _find(context))],
    row: (context, l) => LinkRow(
      l.name,
      sub: l.about,
      icon: KIcons.briefcase,
      trailing: _leadBadge(l.stage),
      onTap: () => context.push('/a/leads/${l.id}'),
    ),
  );

  void _find(BuildContext context) {
    var country = 'Tanzania';
    showSheet(
      context,
      'Find businesses',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'Growth reads public websites and saves what it finds.',
            r(14),
            color: sheet.k.muted,
          ),
          KText('Country', b(13), color: sheet.k.muted),
          ChipWrap(
            const ['Tanzania', 'Kenya', 'Uganda'],
            (x) => x == country,
            (x) => set(() => country = x),
          ),
          const Field('Category (optional)', hint: 'Food'),
          const Field(
            'Business website (optional)',
            hint: 'https://',
            keyboard: TextInputType.url,
          ),
          Btn('Start search', () {
            Navigator.pop(sheet);
            toast(context, 'Lead search started', icon: KIcons.search);
          }),
        ]),
      ),
    );
  }
}

void editDraft(
  BuildContext context,
  String text,
  void Function(String) onSave, {
  String title = 'Edit draft',
}) {
  var draft = text;
  showSheet(
    context,
    title,
    (sheet) => VStack(18, [
      Field('Message', lines: 6, value: text, onChanged: (v) => draft = v),
      Btn('Save draft', () {
        if (draft.trim().isEmpty) return;
        Navigator.pop(sheet);
        onSave(draft.trim());
      }),
    ]),
  );
}

class LeadView extends StatelessWidget {
  const LeadView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<Lead>(
    load: _repo(context).leads,
    placeholder: SampleAdmin.leads.first,
    find: (l) => l.id == id,
    builder: (context, l, _) => KPage(
      title: 'Lead',
      onBack: () => goBack(context, '/a/leads'),
      footer: [
        Btn(
          l.stage == LeadStage.toContact ? 'Send email' : 'Send again',
          () async {
            await _repo(context).saveLead(
              l.stage == LeadStage.toContact
                  ? l.copyWith(stage: LeadStage.emailed)
                  : l,
            );
            if (context.mounted) {
              toast(context, 'Email sent', icon: KIcons.send);
            }
          },
        ),
      ],
      children: [
        KCard([
          Row(
            children: [
              Expanded(
                child: VStack(2, [
                  KText(l.name, h(24)),
                  KText(l.about, r(14), color: context.k.muted),
                ]),
              ),
              _leadBadge(l.stage),
            ],
          ),
          Fact('Website', l.website),
          Fact('Email', 'hello@${l.website}'),
        ]),
        KText('Outreach email', b(13), color: context.k.muted),
        KCard([KText(l.subject, b(16)), KText(l.text, r(15))]),
        RowsCard([
          LinkRow(
            'Edit the email',
            icon: KIcons.edit2,
            onTap: () => editDraft(
              context,
              l.text,
              (t) => _repo(context).saveLead(l.copyWith(text: t)),
            ),
          ),
          LinkRow(
            'Read the website again',
            sub: 'Finds new contacts',
            icon: KIcons.refresh,
            onTap: () => toast(context, 'Contacts found'),
          ),
          LinkRow(
            'Record a reply',
            sub: 'If they answered somewhere else',
            icon: KIcons.chatRoundDots,
            onTap: () => _reply(context, l),
          ),
        ]),
      ],
    ),
  );

  void _reply(BuildContext context, Lead l) => askText(
    context,
    title: 'What did they say?',
    sub: 'This does not send another email.',
    topics: const ['Interested', 'Later', 'No'],
    label: 'Their reply',
    hint: 'Yes, call us on Monday morning.',
    action: 'Save reply',
    quiet: false,
    needed: false,
    onTopic: (t) async {
      await _repo(context).saveLead(
        l.copyWith(
          stage: t == 'Interested' ? LeadStage.interested : LeadStage.closed,
        ),
      );
      if (context.mounted) toast(context, 'Reply recorded');
    },
  );
}

class EmailCentreView extends StatefulWidget {
  const EmailCentreView({super.key});

  @override
  State<EmailCentreView> createState() => _EmailCentreViewState();
}

class _EmailCentreViewState extends State<EmailCentreView> {
  String _show = 'Inbox';

  static const _tasks = [
    ('Welcome new brands', '3 brands', 'today', '15:00'),
    ('Follow up with Case Bar', '1 brand', 'tomorrow', '09:00'),
  ];

  Future<(Map<String, Object>, List<MailThread>)> Function() _load(
    AdminRepository repo,
  ) =>
      () async => (await repo.platform(), await repo.mail());

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _load(_repo(context)),
    placeholder: (SampleAdmin.platform, SampleAdmin.mail),
    builder: (context, v, loader) {
      final (p, mail) = v;
      final tasks = _tasks.where((t) => p['off ${t.$1}'] != true).toList();
      return KPage(
        title: 'Email centre',
        onBack: () => goBack(context, '/a'),
        onRefresh: loader.load,
        footer: [Btn('Write an email', () => context.push('/a/email/new'))],
        children: [
          KCard([
            SwitchLine(
              'FRIDAY answers simple emails',
              'You can change any answer first',
              p['simpleMail'] == true,
              (v) => _repo(context).savePlatform({'simpleMail': v}),
            ),
          ]),
          ChipRow(
            items: const ['Inbox', 'Sent', 'Tasks'],
            value: _show,
            label: (s) => s,
            onChanged: (s) => setState(() => _show = s),
          ),
          switch (_show) {
            'Sent' => RowsCard([
              for (final t in mail.where((t) => t.sent))
                LinkRow(
                  t.name,
                  sub: t.subject,
                  photo: t.photo,
                  size: 50,
                  onTap: () => context.push('/a/email/${t.id}'),
                ),
              const LinkRow(
                'Case Bar',
                sub: 'Help finishing your payment',
                photo: Photos.limeCase,
                size: 50,
              ),
              const LinkRow(
                'Azania Foods',
                sub: 'Your campaign is live',
                photo: Photos.krietasMark,
                size: 50,
              ),
            ]),
            'Tasks' =>
              tasks.isEmpty
                  ? const NothingCard('Tasks')
                  : RowsCard([
                      for (final (t, who, day, time) in tasks)
                        LinkRow(
                          t,
                          sub: '$who · $day, $time',
                          icon: KIcons.clock,
                          onTap: () => _task(context, t, who, day, time),
                        ),
                    ]),
            _ => RowsCard([
              for (final t in mail)
                LinkRow(
                  t.name,
                  sub: t.subject,
                  photo: t.photo,
                  size: 50,
                  trailing: t.sent
                      ? const CheckDot()
                      : KText(t.when, r(12), color: context.k.muted),
                  onTap: () => context.push('/a/email/${t.id}'),
                ),
            ]),
          },
        ],
      );
    },
  );

  void _task(
    BuildContext context,
    String t,
    String who,
    String day,
    String time,
  ) => showSheet(
    context,
    t,
    (sheet) => VStack(18, [
      KText('Goes to $who $day at $time.', r(14), color: sheet.k.muted),
      Btn('Cancel this task', () async {
        Navigator.pop(sheet);
        await _repo(context).savePlatform({'off $t': true});
        if (context.mounted) toast(context, 'Email task cancelled');
      }, kind: BtnKind.danger),
      Btn('Keep it', () => Navigator.pop(sheet), kind: BtnKind.light),
    ]),
  );
}

class MailView extends StatelessWidget {
  const MailView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => AdminOne<MailThread>(
    load: _repo(context).mail,
    placeholder: SampleAdmin.mail.first,
    find: (t) => t.id == id,
    builder: (context, t, _) => KPage(
      title: t.name,
      onBack: () => goBack(context, '/a/email'),
      footer: [
        if (!t.sent) ...[
          Btn('Send this answer', () async {
            await _repo(context).saveMail(t.copyWith(sent: true));
            if (!context.mounted) return;
            toast(context, 'Reply sent', icon: KIcons.send);
            goBack(context, '/a/email');
          }),
          Btn(
            'Edit answer',
            () => editDraft(
              context,
              t.draft,
              (d) => _repo(context).saveMail(t.copyWith(draft: d)),
            ),
            kind: BtnKind.light,
          ),
        ],
      ],
      children: [
        KText(t.subject, h(20)),
        KCard([
          KText('${t.name} · ${t.when}', r(13), color: context.k.muted),
          KText(t.text, r(15)),
        ]),
        KCard(color: context.k.tint, [
          KText(
            t.sent ? 'Krietas · sent' : 'FRIDAY · draft answer',
            r(13),
            color: context.k.tintText,
          ),
          KText(t.draft, r(15), color: context.k.tintText),
        ]),
      ],
    ),
  );
}

class NewMailView extends StatefulWidget {
  const NewMailView({super.key, this.to});

  final String? to;

  @override
  State<NewMailView> createState() => _NewMailViewState();
}

class _NewMailViewState extends State<NewMailView> {
  static const _people = [
    'Case Bar',
    'Azania Foods',
    'Zanzibar Stays',
    'Kariakoo Mobile',
  ];
  late String _to = widget.to ?? _people.first;
  String _draft =
      'Your payment for Lime case unboxing didn’t go through yesterday. No money was taken. You can try again from the campaign page.';

  @override
  void initState() {
    super.initState();
    if (widget.to != null) {
      _draft = 'Thank you for writing to us. We looked at your question and here is what we found.';
    }
  }

  @override
  Widget build(BuildContext context) => KPage(
    title: 'New email',
    onBack: () => goBack(context, '/a/email'),
    footer: [
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: Btn(
              'Edit draft',
              () =>
                  editDraft(context, _draft, (t) => setState(() => _draft = t)),
              kind: BtnKind.outline,
            ),
          ),
          Expanded(
            child: Btn('Send', () {
              toast(context, 'Email sent', icon: KIcons.send);
              goBack(context, '/a/email');
            }),
          ),
        ],
      ),
    ],
    children: [
      Field(
        'To',
        key: ValueKey(_to),
        value: _to,
        icon: KIcons.userAdd,
        onTap: () async {
          final x = await pickOne(
            context,
            'Send to',
            [if (widget.to != null) widget.to!, ..._people],
            (s) => s,
            _to,
          );
          if (x != null) setState(() => _to = x);
        },
      ),
      const Field(
        'Tell the agent what to write',
        lines: 4,
        hint: 'Ask if they need help finishing the payment.',
      ),
      KCard([KText('Draft', b(16)), KText(_draft, r(14))]),
    ],
  );
}
