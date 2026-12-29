import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../setup/views/pickers.dart';
import '../../socials/views/social_cards.dart';

typedef _Status = ({Account account, List<SocialAccount> socials});

/// Where the creator's identity check stands.
class VerificationView extends StatelessWidget {
  const VerificationView({super.key});

  Future<_Status> Function() _load(AccountRepository a, ProfileRepository p) =>
      () async => (account: await a.account(), socials: await p.accounts());

  @override
  Widget build(BuildContext context) => LoadPage<_Status>(
    load: _load(context.read(), context.read()),
    placeholder: (account: Sample.account, socials: Sample.accounts),
    builder: (context, v, loader) {
      final a = v.account;
      final on = v.socials.where((s) => s.connected).toList();
      final idGiven = a.nida.isNotEmpty && a.document != null;
      final done =
          2 +
          1 +
          (a.nida.isNotEmpty ? 1 : 0) +
          (a.document != null ? 1 : 0) +
          1 +
          on.length +
          (a.kyc == Kyc.review || a.kyc == Kyc.approved ? 1 : 0);
      void edit() => context.push('/c/verification/edit');
      return KPage(
        title: 'Verification',
        onRefresh: loader.load,
        footer: [
          switch (a.kyc) {
            Kyc.approved => Btn(
              a.badge ? 'See my badge' : 'Get the verified badge',
              () => context.push(a.badge ? '/c/badge/active' : '/c/badge'),
            ),
            Kyc.review => Btn('Update details', edit, kind: BtnKind.light),
            Kyc.declined => Btn('Update details', edit),
            Kyc.none => Btn('Start verification', edit),
          },
        ],
        children: [
          switch (a.kyc) {
            Kyc.approved => const StatusHero(
              'You’re verified',
              'Identity approved. Payouts and withdrawals are enabled for your account.',
              icon: KIcons.shieldTick,
              big: true,
            ),
            Kyc.review => const StatusHero(
              'Under review',
              'Our team is checking your documents. You can update details if something changed.',
              icon: KIcons.clock,
            ),
            Kyc.declined => StatusHero(
              'Verification declined',
              a.reviewReason.isEmpty
                  ? 'Update your identity details and send them again.'
                  : a.reviewReason,
            ),
            Kyc.none => const StatusHero(
              'Verification not started',
              'Submit your identity details so we can enable payouts and build trust with brands.',
            ),
          },
          if (a.kyc == Kyc.none)
            KCard([
              Row(
                children: [
                  Expanded(child: KText('${done * 10}%', h(32))),
                  KText('$done of 10 done', r(14), color: context.k.muted),
                ],
              ),
              Track(done / 10, height: 8),
            ]),
          CheckCard('Contact information', true, [
            ('Email', a.email),
            ('Phone number', a.phone),
          ]),
          CheckCard(
            'Identity (NIDA)',
            idGiven && a.kyc != Kyc.declined,
            [
              ('Legal name', a.legalName),
              ('NIDA number', a.nida),
              ('NIDA document', fileNameOf(a.document)),
            ],
            badge: a.kyc == Kyc.declined
                ? const StatusBadge('Rejected', Tone.quiet)
                : const StatusBadge('To complete', Tone.quiet),
          ),
          CheckCard('Social media', on.length >= 2, [
            ('Synced accounts', '${on.length} synced'),
            for (final s in v.socials) (s.platform.label, s.handle ?? ''),
          ]),
          if (a.kyc == Kyc.none || a.kyc == Kyc.review)
            CheckCard(
              'Platform review',
              false,
              [
                (
                  'Verification status',
                  a.kyc == Kyc.none ? 'Not started' : 'Pending review',
                ),
              ],
              badge: a.kyc == Kyc.none
                  ? const StatusBadge('To complete', Tone.quiet)
                  : const StatusBadge('Pending review', Tone.wait),
            ),
          if (a.document != null)
            RowsCard(title: 'Attached documents', [
              LinkRow(
                'NIDA document',
                sub: fileNameOf(a.document),
                icon: KIcons.document,
                onTap: () =>
                    showDocument(context, 'NIDA document', a.document!),
              ),
            ]),
          if (a.kyc == Kyc.approved || a.kyc == Kyc.review)
            RowsCard([
              LinkRow(
                'Update legal name',
                sub: 'You stay verified while we check it',
                icon: KIcons.edit2,
                onTap: () => updateLegalName(context, a.legalName),
              ),
            ]),
        ],
      );
    },
  );
}

/// Coloured card with the overall status.
class StatusHero extends StatelessWidget {
  const StatusHero(
    this.title,
    this.sub, {
    super.key,
    this.icon,
    this.big = false,
  });

  final String title, sub;
  final KIcons? icon;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final good = icon != null;
    final fg = good ? context.k.tintText : null;
    return KCard(
      radius: big ? 36 : 32,
      color: good ? context.k.tint : context.k.quiet,
      gap: 12,
      [
        if (icon != null)
          Align(
            alignment: Alignment.centerLeft,
            child: IconDot(
              icon!,
              size: big ? 64 : 56,
              iconSize: 26,
              bg: Brand.green,
              fg: Colors.black,
            ),
          ),
        KText(title, h(big ? 32 : 24), color: fg),
        KText(sub, r(big ? 16 : 15), color: fg),
      ],
    );
  }
}

/// One group of the identity check, with a tick when nothing is missing.
class CheckCard extends StatelessWidget {
  const CheckCard(this.title, this.done, this.rows, {super.key, this.badge});

  final String title;
  final bool done;
  final List<(String, String)> rows;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => KCard([
    Row(
      children: [
        Expanded(child: KText(title, b(16))),
        if (done)
          const CheckDot()
        else
          badge ?? const StatusBadge('To complete', Tone.quiet),
      ],
    ),
    for (final (l, v) in rows)
      Row(
        spacing: 12,
        children: [
          KText(l, r(14), color: context.k.muted),
          Expanded(
            child: KText(
              v.isEmpty ? 'Not provided' : v,
              v.isEmpty ? r(14) : b(14),
              color: v.isEmpty ? context.k.muted : null,
              align: TextAlign.end,
            ),
          ),
        ],
      ),
  ]);
}

/// Files that were sent have a long key, of which only the end is a name.
String fileNameOf(String? ref) => attachmentName(ref ?? '').split('/').last;

void showDocument(BuildContext context, String title, String file) => showSheet(
  context,
  title,
  (sheet) => VStack(18, [
    if (isLocalAttachment(file) && isImageAttachment(file))
      Photo(file, height: 230, radius: 32)
    else
      ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Container(
          height: 230,
          decoration: const BoxDecoration(gradient: Brand.money),
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              const KIcon(KIcons.document, size: 28, color: Brand.green),
              const Spacer(),
              KText(fileNameOf(file), b(18), color: Colors.white),
              KText(
                'Only you and the Krietas review team can open this.',
                r(13),
                color: const Color(0xB3FFFFFF),
              ),
            ],
          ),
        ),
      ),
    if (!isLocalAttachment(file) && !isSample(context))
      Btn('Open document', () => openStoredFile(context, file)),
    Btn('Close', () => Navigator.pop(sheet), kind: BtnKind.light),
  ]),
);

void updateLegalName(BuildContext context, String name) {
  var next = name;
  showSheet(
    context,
    'Update legal name',
    (sheet) => VStack(18, [
      Field(
        'Name as on your NIDA',
        icon: KIcons.profile,
        value: name,
        onChanged: (v) => next = v,
      ),
      KText(
        'Our team checks the new name against your NIDA. You stay verified while they review it.',
        r(14),
        color: sheet.k.muted,
      ),
      Btn('Send for review', () {
        if (next.trim().length < 3) return;
        Navigator.pop(sheet);
        sendLegalName(context, next.trim());
      }),
    ]),
  );
}

Future<void> sendLegalName(BuildContext context, String name) async {
  final done = await worked(
    context.read<AccountRepository>().changeLegalName(name),
  );
  if (done && context.mounted) toast(context, 'Sent for review');
}

/// Three steps: contact, NIDA, socials.
class VerifyStepsView extends StatelessWidget {
  const VerifyStepsView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<AccountRepository>().account,
    placeholder: Sample.account,
    builder: (context, a, _) => SocialsScope(
      child: _VerifySteps(a, key: ValueKey(Skeleton.of(context))),
    ),
  );
}

class _VerifySteps extends StatefulWidget {
  const _VerifySteps(this.account, {super.key});

  final Account account;

  @override
  State<_VerifySteps> createState() => _VerifyStepsState();
}

class _VerifyStepsState extends State<_VerifySteps> {
  int _step = 1;
  late Account _a = widget.account;
  late String? _file = widget.account.document;
  bool _agreed = false, _busy = false;

  void _to(int s) => setState(() => _step = s);

  @override
  Widget build(BuildContext context) => StepBack(
    step: _step,
    onStep: _to,
    child: switch (_step) {
      1 => StepPage(
        key: const ValueKey(1),
        step: 1,
        of: 3,
        title: 'Contact information',
        sub: 'Used for login codes, payout alerts and account recovery.',
        next: 'Continue',
        enabled: _a.email.contains('@') && _a.phone.length > 8,
        onNext: () => _to(2),
        children: [
          Field(
            'Email',
            icon: KIcons.send,
            value: _a.email,
            keyboard: TextInputType.emailAddress,
            onChanged: (v) => setState(() => _a = _a.copyWith(email: v.trim())),
          ),
          Field(
            'Phone number',
            icon: KIcons.mobile,
            value: _a.phone,
            keyboard: TextInputType.phone,
            onChanged: (v) => setState(() => _a = _a.copyWith(phone: v.trim())),
          ),
        ],
      ),
      2 => StepPage(
        key: const ValueKey(2),
        step: 2,
        of: 3,
        title: 'Identity (NIDA)',
        sub: 'Required by Tanzanian regulations before we can release project payments.',
        next: 'Continue',
        enabled:
            _a.legalName.trim().contains(' ') &&
            _a.nida.length == 23 &&
            _file != null,
        onNext: () => _to(3),
        onBack: () => _to(1),
        children: [
          Field(
            'Full legal name',
            icon: KIcons.profile,
            value: _a.legalName,
            onChanged: (v) => setState(() => _a = _a.copyWith(legalName: v)),
          ),
          Field(
            'NIDA number',
            icon: KIcons.shieldTick,
            value: _a.nida,
            hint: '19851213-12345-00001-12',
            keyboard: TextInputType.number,
            formatters: <TextInputFormatter>[NidaFormatter()],
            onChanged: (v) => setState(() => _a = _a.copyWith(nida: v)),
          ),
          DocumentField(
            label: 'NIDA document',
            file: _file,
            onChanged: (f) => setState(() => _file = f),
          ),
        ],
      ),
      _ => StepPage(
        key: const ValueKey(3),
        step: 3,
        of: 3,
        title: 'Social media',
        sub: 'Sync at least 2 accounts, so brands see verified numbers.',
        next: 'Submit',
        enabled: _agreed,
        busy: _busy,
        onBack: () => _to(2),
        aboveButton: Consent(
          'I agree to Krietas using my ID details to verify my account.',
          _agreed,
          (v) => setState(() => _agreed = v),
        ),
        onNext: () async {
          setState(() => _busy = true);
          final done = await worked(
            context.read<AccountRepository>().submitVerification(
              _a.copyWith(document: _file, kyc: Kyc.review),
            ),
          );
          if (!mounted) return;
          setState(() => _busy = false);
          if (!done || !context.mounted) return;
          toast(context, 'Sent for review');
          goBack(context, '/c/verification');
        },
        children: const [SocialCards()],
      ),
    },
  );
}
