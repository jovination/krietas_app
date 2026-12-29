import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_admin.dart';
import '../../../../data/services/sample_admin_numbers.dart';
import '../../../../domain/models/admin.dart';
import '../../../../domain/models/admin_numbers.dart';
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
  late final _talk = [
    if (isSample(context)) ...[
      ('Who should I follow up with?', true),
      (
        'Case Bar. Their payment failed twice yesterday and they have two creators waiting.',
        false,
      ),
    ],
  ];
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final t = _text.text.trim();
    if (t.isEmpty || _busy) return;
    final before = _talk.where((x) => x.$2).lastOrNull?.$1;
    _text.clear();
    void say(String text, {bool mine = false}) {
      setState(() => _talk.add((text, mine)));
      WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
    }

    _busy = true;
    say(t, mine: true);
    var answer = '';
    final ok = await worked(() async {
      answer = await _repo(context).ask(t, before: before);
    }());
    _busy = false;
    if (!mounted) return;
    if (ok) {
      say(answer.isEmpty ? 'I found nothing about that.' : answer);
    } else {
      // Nothing is lost when the answer did not come.
      setState(() => _talk.removeLast());
      _text.text = t;
    }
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
  Widget build(BuildContext context) => LoadPage<Assistant>(
    load: _repo(context).assistant,
    placeholder: const Assistant(
      calls: 214,
      cost: .41,
      reports: SampleNumbers.reports,
    ),
    builder: _page,
  );

  Widget _page(BuildContext context, Assistant a, Loader<Assistant> loader) {
    final k = context.k;
    final report = a.reports.firstOrNull;
    return KPage(
      controller: _scroll,
      onRefresh: loader.load,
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
                a.on || Skeleton.of(context)
                    ? 'Agents on schedule'
                    : 'Agents are off',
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
        StatRow(size: 16, [
          (groupDigits(a.calls), 'Model calls today'),
          if (a.cost case final cost?)
            ('\$${cost.toStringAsFixed(2)}', 'Est. cost today')
          else
            (readable(a.tokens), 'Tokens today'),
        ]),
        if (report != null)
          KCard([
            KText(
              isSample(context) ? 'Today’s report' : 'Latest report',
              b(16),
            ),
            KText(report.summary, r(14)),
            Align(
              alignment: Alignment.centerLeft,
              child: SmallBtn(
                'Read the report',
                () => _report(context, report),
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
        if (_busy && !isSample(context))
          KText('FRIDAY is thinking…', r(14), color: k.muted),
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

  @override
  Widget build(BuildContext context) => LoadPage<Assistant>(
    load: _repo(context).assistant,
    placeholder: Assistant(
      routines: [
        for (final (name, next) in SampleNumbers.routines)
          Routine(name, name, next, true),
      ],
      runs: SampleNumbers.runs,
      growth: SampleNumbers.growth,
    ),
    builder: (context, a, loader) {
      final fine = a.runs.where((r) => !r.failed).toList();
      final failed = a.runs.where((r) => r.failed).toList();
      return KPage(
        title: 'AI operations',
        onBack: () => goBack(context, '/a/friday'),
        onRefresh: loader.load,
        children: [
          ChipRow(
            items: const ['Routines', 'Workflows', 'Growth', 'Usage'],
            value: _show,
            label: (s) => s,
            onChanged: (s) => setState(() => _show = s),
          ),
          ...switch (_show) {
            'Workflows' => [
              if (a.runs.isEmpty) const NothingCard('Workflows'),
              if (fine.isNotEmpty)
                RowsCard([
                  for (final r in fine)
                    LinkRow(r.title, sub: r.sub, icon: KIcons.check),
                ]),
              if (failed.isNotEmpty)
                RowsCard([
                  for (final r in failed)
                    LinkRow(
                      r.title,
                      sub: r.sub,
                      icon: KIcons.flag,
                      onTap: () => _failed(context, r),
                    ),
                ]),
            ],
            'Growth' => [
              KCard([for (final (name, value) in a.growth) Fact(name, value)]),
            ],
            'Usage' => [
              KCard([
                Fact('Model calls', groupDigits(a.calls)),
                if (a.cost case final cost?)
                  Fact('Cost today', '\$${cost.toStringAsFixed(2)}'),
                ..._used(a),
              ]),
            ],
            _ => [
              if (a.routines.isNotEmpty)
                RowsCard([
                  for (final x in a.routines)
                    SwitchLine(
                      x.name,
                      x.on ? x.next : 'Paused',
                      x.on,
                      (v) => worked(_repo(context).turnAgent(x.id, v)),
                    ),
                ]),
              KCard(_used(a)),
            ],
          },
        ],
      );
    },
  );

  static List<Widget> _used(Assistant a) => [
    Fact('Tokens today', readable(a.tokens)),
    if (a.emailsLeft.isNotEmpty) Fact('Emails today', a.emailsLeft),
  ];

  void _failed(BuildContext context, AgentRun run) => showSheet(
    context,
    run.title,
    (sheet) => VStack(18, [
      KText('${run.sub}.', r(14), color: sheet.k.muted),
      Btn('Try again', () async {
        Navigator.pop(sheet);
        final ok = await worked(_repo(context).retryAgent(run.agent));
        if (ok && context.mounted) {
          toast(context, 'Trying again', icon: KIcons.refresh);
        }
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

void _report(BuildContext context, AiReport report) => showSheet(
  context,
  report.title,
  (sheet) {
    final repo = _repo(context);
    Btn act(
      String label,
      Future<void> Function() run,
      String done, [
      BtnKind kind = BtnKind.primary,
    ]) => Btn(label, () async {
      Navigator.pop(sheet);
      final ok = await worked(run());
      if (ok && context.mounted) toast(context, done);
    }, kind: kind);
    return VStack(18, [
      KText(report.summary, r(14), color: sheet.k.muted),
      if (report.points.isNotEmpty)
        RowsCard([
          for (final (title, words, bad) in report.points)
            LinkRow(title, sub: words, icon: bad ? KIcons.flag : KIcons.check),
        ]),
      act(
        'Send to all admins',
        () => repo.sendAiReport(report.id),
        'Report sent to all admins',
      ),
      if (!report.reviewed)
        act(
          'Mark as reviewed',
          () => repo.reviewAiReport(report.id),
          'Report marked as reviewed',
          BtnKind.light,
        ),
    ]);
  },
);

class AiReportsView extends StatelessWidget {
  const AiReportsView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<Assistant>(
    load: _repo(context).assistant,
    placeholder: const Assistant(reports: SampleNumbers.reports),
    builder: (context, a, loader) => KPage(
      title: 'AI reports',
      onBack: () => goBack(context, '/a/friday'),
      onRefresh: loader.load,
      footer: [
        Btn('Ask for a report', () async {
          toast(context, 'FRIDAY is working on it', icon: KIcons.star);
          await worked(_repo(context).newAiReport());
        }),
      ],
      children: [
        if (a.reports.isEmpty)
          const NothingCard('Reports')
        else
          RowsCard([
            for (final x in a.reports)
              LinkRow(
                x.title,
                sub: '${x.when} · ${x.reviewed ? 'reviewed' : 'to review'}',
                icon: KIcons.chartBar,
                onTap: () => _report(context, x),
              ),
          ]),
      ],
    ),
  );
}

class KnowledgeView extends StatelessWidget {
  const KnowledgeView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage<List<Learned>>(
    load: _repo(context).knowledge,
    placeholder: SampleNumbers.knowledge,
    builder: (context, all, loader) => KPage(
      title: 'Knowledge',
      onBack: () => goBack(context, '/a/friday'),
      onRefresh: loader.load,
      children: [
        if (all.isEmpty)
          const NothingCard('Lessons')
        else
          RowsCard([
            for (final x in all)
              LinkRow(
                x.text,
                sub: x.used
                    ? '${x.who} · ${x.level.toLowerCase()} confidence'
                    : '${x.who} · not used',
                icon: KIcons.bookmark,
                onTap: () => _open(context, x),
              ),
          ]),
      ],
    ),
  );

  void _open(BuildContext context, Learned x) {
    var reason = '';
    showSheet(
      context,
      x.text,
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            isSample(context)
                ? 'Learned by ${x.who} from 38 emails.'
                : 'Learned by ${x.who}. ${x.proof}.',
            r(14),
            color: sheet.k.muted,
          ),
          RowsCard([
            LinkRow('Confidence', sub: x.level, icon: KIcons.star),
            if (x.source.isNotEmpty)
              LinkRow('Source', sub: x.source, icon: KIcons.documentText),
          ]),
          if (x.used)
            Field(
              'Reason',
              hint: 'Based on old emails',
              onChanged: (v) => set(() => reason = v),
            ),
          Btn(
            x.used ? 'Retire, stop using this' : 'Restore',
            () async {
              Navigator.pop(sheet);
              final ok = await worked(
                _repo(context).useKnowledge(x, !x.used, reason),
              );
              if (ok && context.mounted) {
                toast(
                  context,
                  x.used ? 'Knowledge retired' : 'Knowledge restored',
                );
              }
            },
            kind: x.used ? BtnKind.danger : BtnKind.primary,
            enabled: !x.used || isSample(context) || reason.trim().length > 2,
          ),
        ]),
      ),
    );
  }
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
    header: (context, all) => [
      NumberCards(
        isSample(context)
            ? const [('Found this week', '24'), ('Joined Krietas', '3')]
            : [
                ('Businesses', groupDigits(all.length)),
                (
                  'Interested',
                  groupDigits(
                    all.where((l) => l.stage == LeadStage.interested).length,
                  ),
                ),
              ],
      ),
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
    var country = 'Tanzania', category = '', website = '';
    final sample = isSample(context);
    showSheet(
      context,
      'Find businesses',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            sample ? 'Growth reads public websites and saves what it finds.' : 'Growth reads this website and saves what it finds. It also looks for new businesses on its own.',
            r(14),
            color: sheet.k.muted,
          ),
          KText('Country', b(13), color: sheet.k.muted),
          ChipWrap(
            const ['Tanzania', 'Kenya', 'Uganda'],
            (x) => x == country,
            (x) => set(() => country = x),
          ),
          Field(
            'Category (optional)',
            hint: 'Food',
            onChanged: (v) => category = v,
          ),
          Field(
            sample ? 'Business website (optional)' : 'Business website',
            hint: 'https://',
            keyboard: TextInputType.url,
            onChanged: (v) => set(() => website = v.trim()),
          ),
          Btn('Start search', () async {
            Navigator.pop(sheet);
            final ok = await worked(
              _repo(context).findBusiness(website, country, category),
            );
            if (ok && context.mounted) {
              toast(context, 'Lead search started', icon: KIcons.search);
            }
          }, enabled: sample || website.contains('.')),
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
        if (isSample(context) || l.ready)
          Btn(
            l.stage == LeadStage.toContact ? 'Send email' : 'Send again',
            () => _do(
              context,
              _repo(context).contactLead(l),
              'Email sent',
              KIcons.send,
            ),
          )
        else if (l.stage == LeadStage.toContact)
          Btn(
            'Write the email',
            () => _do(
              context,
              _repo(context).draftLead(l),
              'The email is written',
              KIcons.edit2,
            ),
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
          Fact(
            'Email',
            isSample(context)
                ? 'hello@${l.website}'
                : l.email.isEmpty
                ? 'Not found yet'
                : l.email,
          ),
        ]),
        if (l.text.isNotEmpty) ...[
          KText('Outreach email', b(13), color: context.k.muted),
          KCard([KText(l.subject, b(16)), KText(l.text, r(15))]),
        ],
        RowsCard([
          if (isSample(context))
            LinkRow(
              'Edit the email',
              icon: KIcons.edit2,
              onTap: () => editDraft(
                context,
                l.text,
                (t) => _repo(context).saveLead(l.copyWith(text: t)),
              ),
            )
          else if (l.text.isNotEmpty && l.stage == LeadStage.toContact)
            LinkRow(
              'Write it again',
              sub: 'Growth writes a new email',
              icon: KIcons.edit2,
              onTap: () => _do(
                context,
                _repo(context).draftLead(l),
                'The email is written again',
                KIcons.edit2,
              ),
            ),
          LinkRow(
            'Read the website again',
            sub: 'Finds new contacts',
            icon: KIcons.refresh,
            onTap: () => _do(
              context,
              _repo(context).readLeadAgain(l),
              isSample(context) ? 'Contacts found' : 'Growth reads it again',
              KIcons.refresh,
            ),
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

  Future<void> _do(
    BuildContext context,
    Future<void> work,
    String done,
    KIcons icon,
  ) async {
    final ok = await worked(work);
    if (ok && context.mounted) toast(context, done, icon: icon);
  }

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
    onAnswer: (topic, words) async {
      final ok = await worked(
        _repo(context).saveLead(
          l.copyWith(
            reply: words,
            stage: switch (topic) {
              'Interested' => LeadStage.interested,
              // The API writes "Later" down as someone to ask again.
              'Later' when !isSample(context) => LeadStage.emailed,
              _ => LeadStage.closed,
            },
          ),
        ),
      );
      if (ok && context.mounted) toast(context, 'Reply recorded');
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

  Future<(MailBox, List<MailThread>)> Function() _load(AdminRepository repo) =>
      () async {
        final box = repo.mailBox(), mail = repo.mail();
        await Future.wait<Object>([box, mail]);
        return (await box, await mail);
      };

  @override
  Widget build(BuildContext context) => LoadPage(
    load: _load(_repo(context)),
    placeholder: (
      const MailBox(
        sent: SampleNumbers.mailSent,
        tasks: SampleNumbers.mailTasks,
      ),
      SampleAdmin.mail,
    ),
    builder: (context, v, loader) {
      final (box, mail) = v;
      final tasks = box.tasks;
      // Emails sent from here, and answers in the shared inbox.
      final sent = isSample(context)
          ? mail.where((t) => t.sent)
          : const <MailThread>[];
      return KPage(
        title: 'Email centre',
        onBack: () => goBack(context, '/a'),
        onRefresh: loader.load,
        footer: [Btn('Write an email', () => context.push('/a/email/new'))],
        children: [
          if (box.connected)
            KCard([
              SwitchLine(
                'FRIDAY answers simple emails',
                isSample(context)
                    ? 'You can change any answer first'
                    : 'The rest waits for you',
                box.auto,
                (v) => worked(_repo(context).setAutoMail(v)),
              ),
            ])
          else
            KCard([
              KText(
                'The shared inbox is connected to another admin, so only the emails you sent show here.',
                r(14),
              ),
            ]),
          ChipRow(
            items: const ['Inbox', 'Sent', 'Tasks'],
            value: _show,
            label: (s) => s,
            onChanged: (s) => setState(() => _show = s),
          ),
          switch (_show) {
            'Sent' =>
              sent.isEmpty && box.sent.isEmpty
                  ? const NothingCard('Emails')
                  : RowsCard([
                      for (final t in sent)
                        LinkRow(
                          t.name,
                          sub: t.subject,
                          photo: t.photo,
                          size: 50,
                          onTap: () => context.push('/a/email/${t.id}'),
                        ),
                      for (final t in box.sent)
                        if (isSample(context))
                          LinkRow(
                            t.sub,
                            sub: t.title,
                            photo: t.sub == 'Case Bar'
                                ? Photos.limeCase
                                : Photos.krietasMark,
                            size: 50,
                          )
                        else
                          LinkRow(t.title, sub: t.sub, icon: KIcons.send),
                    ]),
            'Tasks' =>
              tasks.isEmpty
                  ? const NothingCard('Tasks')
                  : RowsCard([
                      for (final t in tasks)
                        LinkRow(
                          t.title,
                          sub: t.sub,
                          icon: t.isDraft ? KIcons.edit2 : KIcons.clock,
                          onTap: () => _task(context, t),
                        ),
                    ]),
            _ when mail.isEmpty => const NothingCard('Emails'),
            _ => RowsCard([
              for (final t in mail)
                LinkRow(
                  t.name,
                  sub: t.subject,
                  icon: t.photo.isEmpty ? KIcons.send : null,
                  photo: t.photo.isEmpty ? null : t.photo,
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

  void _task(BuildContext context, MailTask t) =>
      showSheet(context, t.title, (sheet) {
        final repo = _repo(context);
        Btn act(
          String label,
          Future<void> Function() run,
          String done,
          BtnKind kind,
        ) => Btn(label, () async {
          Navigator.pop(sheet);
          final ok = await worked(run());
          if (ok && context.mounted) toast(context, done);
        }, kind: kind);
        final who = t.sub.split(' · ');
        return VStack(18, [
          KText(
            isSample(context) && who.length == 2
                ? 'Goes to ${who[0]} ${who[1].replaceFirst(',', ' at')}.'
                : t.sub,
            r(14),
            color: sheet.k.muted,
          ),
          if (t.isDraft) ...[
            KCard([KText(t.text, r(15))]),
            act(
              'Send',
              () => repo.writeMail(
                t.to!,
                subject: t.title,
                message: t.text,
                draft: t.id,
              ),
              'Email sent',
              BtnKind.primary,
            ),
          ],
          act(
            t.isDraft ? 'Delete this draft' : 'Cancel this task',
            () => repo.cancelMailTask(t.id),
            t.isDraft ? 'Draft deleted' : 'Email task cancelled',
            BtnKind.danger,
          ),
          Btn('Keep it', () => Navigator.pop(sheet), kind: BtnKind.light),
        ]);
      });
}

class MailView extends StatefulWidget {
  const MailView(this.id, {super.key});

  final String id;

  @override
  State<MailView> createState() => _MailViewState();
}

class _MailViewState extends State<MailView> {
  /// The answer as it was changed here. It goes out when it is sent.
  String? _draft;

  @override
  Widget build(BuildContext context) => AdminOne<MailThread>(
    load: _repo(context).mail,
    placeholder: SampleAdmin.mail.first,
    find: (t) => t.id == widget.id,
    builder: (context, x, _) {
      final t = x.copyWith(draft: _draft);
      return KPage(
        title: t.name,
        onBack: () => goBack(context, '/a/email'),
        footer: [
          if (!t.sent) ...[
            Btn(
              'Send this answer',
              enabled: t.draft.trim().isNotEmpty,
              () async {
                final ok = await worked(
                  _repo(context).saveMail(t.copyWith(sent: true)),
                );
                if (!ok || !context.mounted) return;
                toast(context, 'Reply sent', icon: KIcons.send);
                goBack(context, '/a/email');
              },
            ),
            Btn(
              t.draft.isEmpty ? 'Write an answer' : 'Edit answer',
              () => editDraft(context, t.draft, (d) {
                setState(() => _draft = d);
                if (isSample(context)) {
                  _repo(context).saveMail(t.copyWith(draft: d));
                }
              }),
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
          if (t.draft.isNotEmpty)
            KCard(color: context.k.tint, [
              KText(
                t.sent ? 'Krietas · sent' : 'FRIDAY · draft answer',
                r(13),
                color: context.k.tintText,
              ),
              KText(t.draft, r(15), color: context.k.tintText),
            ]),
        ],
      );
    },
  );
}

class NewMailView extends StatefulWidget {
  const NewMailView({super.key, this.to});

  final String? to;

  @override
  State<NewMailView> createState() => _NewMailViewState();
}

class _NewMailViewState extends State<NewMailView> {
  static const _first =
      'Your payment for Lime case unboxing didn’t go through yesterday. No money was taken. You can try again from the campaign page.';
  static const _answer =
      'Thank you for writing to us. We looked at your question and here is what we found.';

  late MailTarget? _to = !isSample(context)
      ? null
      : widget.to == null
      ? SampleNumbers.targets.first
      : MailTarget('', widget.to!);
  late String _draft = !isSample(context)
      ? ''
      : widget.to == null
      ? _first
      : _answer;
  String _brief = '', _subject = '';
  bool _busy = false;

  Future<void> _pick() async {
    var all = <MailTarget>[];
    final ok = await worked(() async {
      all = await _repo(context).mailTargets('');
    }());
    if (!ok || !mounted) return;
    if (all.isEmpty) {
      toast(context, 'Nobody has an email address yet');
      return;
    }
    final names = [
      if (isSample(context) && widget.to != null) MailTarget('', widget.to!),
      ...all,
    ];
    final x = await pickOne(
      context,
      'Send to',
      names,
      (t) => t.name,
      _to ?? names.first,
    );
    if (x != null) setState(() => _to = x);
  }

  Future<void> _send({required bool draft}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await worked(
      _repo(context).writeMail(
        _to!,
        subject: _subject,
        message: draft ? '' : _draft,
        brief: draft ? _brief : '',
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    toast(
      context,
      draft ? 'FRIDAY is writing. Look in Tasks' : 'Email sent',
      icon: draft ? KIcons.star : KIcons.send,
    );
    goBack(context, '/a/email');
  }

  @override
  Widget build(BuildContext context) {
    final sample = isSample(context);
    final ready =
        !_busy &&
        _to != null &&
        (sample || _draft.isNotEmpty && _subject.trim().length > 2);
    return KPage(
      title: 'New email',
      onBack: () => goBack(context, '/a/email'),
      footer: [
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Btn(
                _draft.isEmpty ? 'Write it' : 'Edit draft',
                () => editDraft(
                  context,
                  _draft,
                  (t) => setState(() => _draft = t),
                  title: _draft.isEmpty ? 'Your email' : 'Edit draft',
                ),
                kind: BtnKind.outline,
              ),
            ),
            Expanded(
              child: !sample && _draft.isEmpty
                  ? Btn(
                      'Ask FRIDAY',
                      () => _send(draft: true),
                      enabled:
                          !_busy && _to != null && _brief.trim().length > 9,
                    )
                  : Btn('Send', () => _send(draft: false), enabled: ready),
            ),
          ],
        ),
      ],
      children: [
        Field(
          'To',
          key: ValueKey(_to?.name),
          value: _to?.name,
          hint: 'Choose a brand or creator',
          icon: KIcons.userAdd,
          onTap: _pick,
        ),
        if (!sample)
          Field(
            'Subject',
            hint: 'Help finishing your payment',
            onChanged: (v) => setState(() => _subject = v),
          ),
        if (sample || _draft.isEmpty)
          Field(
            'Tell the agent what to write',
            lines: 4,
            hint: 'Ask if they need help finishing the payment.',
            onChanged: (v) => setState(() => _brief = v),
          ),
        if (_draft.isNotEmpty)
          KCard([KText('Draft', b(16)), KText(_draft, r(14))]),
      ],
    );
  }
}
