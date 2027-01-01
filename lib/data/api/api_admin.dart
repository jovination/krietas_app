import 'dart:math';

import '../../domain/models/admin.dart';
import '../../domain/models/admin_numbers.dart';
import '../../domain/models/admin_page.dart';
import '../../domain/models/brand.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/format.dart';
import '../../domain/use_cases/log_text.dart';
import '../../ui/core/theme/photos.dart';
import 'api_auth.dart';
import 'api_brand.dart';
import 'api_creator.dart';
import 'api_earn.dart';
import 'api_json.dart';
import 'api_store.dart';

const _ops = '/admin/operations';
const _lists = '/admin/lists';

/// What the Krietas team reads and decides. The API searches, orders and counts
/// its lists, so a phone only loads what it shows.
mixin ApiAdmin on ApiStore, ApiAuth, ApiCreator, ApiBrand, ApiEarn
    implements AdminRepository {
  // Users ---------------------------------------------------------------------

  static String _kind(AdminUser u) => u.brand ? 'brand' : 'creator';

  Future<AdminPage<T>> _page<T>(
    String name,
    AdminSearch search,
    T Function(Json) row,
  ) async {
    final body = await api.map('$_lists/$name', {
      'limit': 50,
      ...search.ask,
      'page': search.page,
    });
    final sums = body.child('sums') ?? Json();
    return AdminPage(
      [for (final x in body.rows('items')) row(x)],
      total: body.count('total'),
      more: body.flag('has_more'),
      sums: {for (final name in sums.keys) name: sums.count(name)},
    );
  }

  AdminUser _user(
    Json u,
    bool brand, {
    Json? more,
    List<Json> socials = const [],
    int reports = 0,
    int held = 0,
  }) {
    final sum = more?.child('summary');
    final er = [for (final s in socials) ?s.decimal('engagement_rate')];
    return AdminUser(
      id: u.str('user_id'),
      name: u.str('name', u.str('email')),
      username: u.str('username'),
      email: u.str('email'),
      photo: api.link(u.text('avatar_url') ?? u.text('logo_url')),
      brand: brand,
      city: u.str('location'),
      kyc: u.flag('verified')
          ? Kyc.approved
          : ApiAuth.kycOf(u.str('kyc_status')),
      suspended: u.str('account_status', 'active') != 'active',
      badge: u.flag('trusted_verified'),
      featured: u.flag('featured'),
      earned: brand
          ? tsh(u.count('total_spent'))
          : sum == null
          ? ''
          : tsh(sum.count('lifetime_earnings')),
      balance: brand
          ? tsh(held)
          : sum == null
          ? ''
          : tsh(sum.count('available_balance')),
      count: brand
          ? '${u.count('active_campaigns')}'
          : '${u.count('completed_gigs')}',
      rate: brand || u.count('completed_gigs') == 0
          ? '–'
          : percent(u.decimal('success_rate') ?? 0),
      followers: u.count('followers'),
      er: er.isEmpty
          ? u.decimal('engagement_rate') ?? 0
          : er.reduce((a, b) => a + b) / er.length,
      trust: u.count('trust_score'),
      topics: brand ? [?u.text('industry')] : u.strings('categories'),
      spent: u.count('total_spent'),
      joined: u.time('created_at'),
      bio: u.str('bio', u.str('description')),
      reports: reports,
      lastLogin: fullTime(u.time('last_login_at')),
      socials: [
        for (final s in socials)
          if (platformOf(s.str('platform')) case final p?)
            (p, '${shortCount(s.count('followers'))} followers'),
      ],
    );
  }

  @override
  Future<AdminPage<AdminUser>> users([AdminSearch search = everything]) =>
      _page('people', search, (u) => _user(u, u.str('role') == 'brand'));

  @override
  Future<List<String>> topics() async =>
      (await api.map('$_lists/topics')).strings('items');

  /// Role, identity check, reports and held money. Null for a closed account.
  Future<Json?> _person(String id) async {
    try {
      return await api.map('$_lists/people/$id');
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  final _socialIds = <String, String>{};

  @override
  Future<AdminUser?> user(String id) async {
    final row = await _person(id);
    if (row == null) return null;
    final brand = row.str('role') == 'brand';
    final path = '/admin/users/${brand ? 'brand' : 'creator'}/$id';
    final detail = api.map(path);
    final kyc = {'kyc_status': row.str('kyc_status')};
    final reports = row.count('reports');
    if (brand) {
      return _user(
        {...await detail, ...kyc},
        true,
        reports: reports,
        held: row.count('held'),
      );
    }
    final more = api.map('$path/activity');
    final socials = api.map('$path/social-accounts');
    await Future.wait([detail, more, socials]);
    final all = (await socials).rows('accounts');
    for (final a in all) {
      _socialIds['$id ${a.str('platform')}'] = a.str('id');
    }
    return _user(
      {...await detail, ...kyc},
      false,
      more: await more,
      socials: all,
      reports: reports,
    );
  }

  @override
  Future<List<LogEntry>> userLog(AdminUser user) async => [
    for (final a in (await api.map('/admin/activity', {
      'actor_id': user.id,
      'limit': 50,
    })).rows('items'))
      _log(a, who: false),
  ];

  String _socialPath(AdminUser u, Platform p) {
    final id = _socialIds['${u.id} ${p.name}'];
    if (id == null) {
      throw const ApiException('This account is not connected any more.');
    }
    return '/admin/users/creator/${u.id}/social-accounts/$id';
  }

  @override
  Future<void> syncSocial(AdminUser user, Platform platform) => change(
    () => api.write(
      'POST',
      '${_socialPath(user, platform)}/resync',
      query: {'wait': true},
      wait: const Duration(seconds: 90),
    ),
  );

  /// Sends only what is different from what the API has.
  @override
  Future<void> saveUser(AdminUser user) => change(() async {
    final old = await this.user(user.id);
    if (old == null) throw const ApiException('This account is gone.');
    final path = '/admin/users/${_kind(user)}/${user.id}';
    Future<void> set(String what, Object value) =>
        api.write('PATCH', '$path/$what', query: {what: value});
    if (old.suspended != user.suspended) {
      await set('status', user.suspended ? 'suspended' : 'active');
    }
    if (old.featured != user.featured) await set('featured', user.featured);
    if (old.badge != user.badge) await set('verified', user.badge);
    final profile = {
      if (old.name != user.name) 'name': user.name,
      if (old.bio != user.bio) user.brand ? 'description' : 'bio': user.bio,
      if (!user.brand && old.username != user.username)
        'username': user.username,
    };
    if (profile.isNotEmpty) await api.patch('$path/profile', profile);
    for (final (platform, _) in old.socials) {
      if (!user.socials.any((s) => s.$1 == platform)) {
        await api.delete(_socialPath(user, platform));
      }
    }
    for (final (platform, text) in user.socials) {
      final before = old.socials.where((s) => s.$1 == platform).firstOrNull;
      if (before == null || before.$2 == text) continue;
      final n = parseCount(text);
      if (n == null) {
        throw const ApiException('Write followers as a number, like 34,200.');
      }
      await api.patch(_socialPath(user, platform), {'followers': n});
    }
  });

  @override
  Future<void> deleteUser(String id) => change(() async {
    final row = await _person(id);
    if (row == null) throw const ApiException('This account is gone.');
    await api.delete('/admin/users/${row.str('role')}/$id');
  });

  // Identity checks -----------------------------------------------------------

  @override
  Future<AdminPage<IdentityCheck>> checks([AdminSearch search = everything]) =>
      _page('checks', search, _check);

  @override
  Future<IdentityCheck?> oneCheck(String userId) async =>
      (await checks((ask: {'user_id': userId}, page: 1))).firstOrNull;

  IdentityCheck _check(Json c) {
    final brand = c.str('user_type') == 'brand';
    final d = c.child(brand ? 'brand_kyc' : 'creator_kyc') ?? Json();
    final sent = c.time('submitted_at');
    final number = brand ? d.str('tin_number') : d.str('nida_number');
    final id = c.str('user_id');
    String end(String s) => s.length < 4 ? s : s.substring(s.length - 4);
    return IdentityCheck(
      id: c.str('submission_id', c.str('id')),
      userId: id,
      name: c.str(
        'user_name',
        d.str(brand ? 'business_name' : 'legal_name', 'No name'),
      ),
      photo: api.link(c.text('photo_url')),
      brand: brand,
      number: '${brand ? 'TIN' : 'NIDA'} ···${end(number)}',
      day: dayTitle(sent),
      when: sent == null ? '' : clock(sent),
      files: [
        for (final (title, key) in const [
          ('NIDA document', 'nida_document_path'),
          ('TIN certificate', 'tax_certificate_document_path'),
          ('NIDA document', 'id_document_path'),
          ('BRELA certificate', 'certificate_document_path'),
          ('Business licence', 'licence_document_path'),
        ])
          if (d.text(key) case final path?) (title, path),
      ],
      identity: [
        for (final (title, key) in const [
          ('Legal name', 'legal_name'),
          ('Legal business name', 'business_name'),
          ('TIN', 'tin_number'),
          ('NIDA number', 'nida_number'),
          ('BRELA number', 'business_reg_number'),
          ('Industry', 'industry'),
          ('Address', 'address'),
        ])
          if (d.text(key) case final value?) (title, value),
      ],
      contact: [
        ('Email', d.str('email', c.str('user_email'))),
        if (d.text('phone') case final phone?) ('Phone', phoneText(phone)),
      ],
      kyc: ApiAuth.kycOf(c.str('status')),
      reviewed: fullTime(c.time('reviewed_at')),
      reason: c.str('rejection_reason'),
    );
  }

  @override
  Future<void> decideCheck(
    IdentityCheck check, {
    required bool approve,
    String reason = '',
  }) => change(
    () => approve
        ? api.post('/admin/kyc/${check.id}/approve')
        : api.post('/admin/kyc/${check.id}/reject', {
            'rejection_reason': reason.trim(),
          }),
  );

  @override
  Future<void> deleteCheck(IdentityCheck check) =>
      change(() => api.delete('/admin/kyc/${check.id}'));

  // Campaigns and applications ------------------------------------------------

  @override
  Future<AdminPage<AnyCampaign>> campaigns([AdminSearch search = everything]) =>
      _page('campaigns', search, (x) {
        final c = x.child('campaign') ?? Json();
        return x.str('kind') == 'earn'
            ? (hire: null, earn: earnCampaignFrom(c))
            : (hire: brandCampaignFrom(c), earn: null);
      });

  @override
  Future<BrandCampaign?> oneCampaign(String id) => brandCampaign(id);

  @override
  Future<void> decideCampaign(BrandCampaign campaign, CampaignStage stage) =>
      change(
        () => api.write(
          'PATCH',
          '/admin/campaigns/${campaign.id}/status',
          query: {
            'status': switch (stage) {
              CampaignStage.open => 'OPEN',
              CampaignStage.closed => 'CLOSED',
              CampaignStage.progress => 'IN_PROGRESS',
              _ => 'DRAFT',
            },
          },
        ),
      );

  @override
  Future<AdminPage<AdminApplication>> applications([
    AdminSearch search = everything,
  ]) => _page(
    'applications',
    search,
    (a) => AdminApplication(
      a.str('creator_id'),
      a.str('creator_name', 'Creator'),
      api.link(a.text('creator_avatar_url')),
      a.str('campaign_id'),
      a.str('campaign_title', 'Campaign'),
      a.count('price_bid'),
      switch (a.str('status')) {
        'PENDING' => ProposalStage.pending,
        'REJECTED' => ProposalStage.rejected,
        _ => ProposalStage.accepted,
      },
      id: a.str('id'),
      verified: a.flag('creator_verified'),
      today: switch (a.time('applied_at')) {
        final t? => daysAgo(t) == 0,
        _ => false,
      },
    ),
  );

  @override
  Future<void> saveApplication(AdminApplication application) => change(
    () => api.patch('/admin/applications/${application.id}/status', {
      'status': application.stage == ProposalStage.rejected
          ? 'REJECTED'
          : 'ACCEPTED',
    }),
  );

  // Project funds -------------------------------------------------------------

  @override
  Future<AdminPage<ProjectFund>> funds([
    AdminSearch search = everything,
  ]) async {
    final page = _page('projects', search, _fund);
    await Future.wait([page, rates()]);
    return page;
  }

  @override
  Future<ProjectFund?> oneFund(String id) async =>
      (await funds((ask: {'project_id': id}, page: 1))).firstOrNull;

  ProjectFund _fund(Json f) {
    final status = f.str('status');
    final paid = f.time('released_at') ?? f.time('created_at');
    return ProjectFund(
      id: f.str('id'),
      title: f.str('campaign_title', 'Project'),
      photo: api.link(f.text('campaign_thumbnail_url')),
      brand: f.str('brand_name', 'Brand'),
      brandPhoto: api.link(f.text('brand_logo_url')),
      creator: f.str('creator_name', 'Creator'),
      creatorPhoto: api.link(f.text('creator_avatar_url')),
      creatorId: f.str('creator_id'),
      amount: f.count('amount_total'),
      // Before the payout the fee is only written down when it is known.
      fee:
          status == 'released' ||
              f.count('amount_total') > f.count('creator_payout')
          ? f.count('amount_total') - f.count('creator_payout')
          : null,
      fundingFee: f.count('brand_service_fee'),
      checkoutFee: f.count('checkout_fee') + f.count('provider_fee'),
      paid: f.count('brand_total_payment'),
      stage: switch (status) {
        'released' || 'refunded' => FundStage.released,
        'disputed' => FundStage.disputed,
        'approved' || 'deliverable_submitted' => FundStage.waiting,
        _ => FundStage.progress,
      },
      funded: fullTime(f.time('funded_at') ?? f.time('created_at')),
      submitted: fullTime(f.time('work_submitted_at')),
      closed: fullTime(paid),
      decision: status == 'refunded' ? 'The brand got the money back' : '',
      work: switch (f.text('work_status')) {
        null => JobStatus.accepted,
        'APPROVED' => JobStatus.approved,
        'REVISION_REQUESTED' => JobStatus.revision,
        _ => JobStatus.review,
      },
    );
  }

  @override
  Future<void> saveFund(ProjectFund fund) => change(() async {
    if (fund.stage != FundStage.released) return;
    await api.post('/admin/escrow/${fund.id}/release');
  });

  // Withdrawals ---------------------------------------------------------------

  @override
  Future<AdminPage<PayoutRequest>> payouts([AdminSearch search = everything]) =>
      _page('withdrawals', search, _payout);

  @override
  Future<PayoutRequest?> onePayout(String id) async =>
      (await payouts((ask: {'withdrawal_id': id}, page: 1))).firstOrNull;

  PayoutRequest _payout(Json w) {
    final at = w.time('created_at');
    final to = w.child('destination_details') ?? Json();
    final phone = w.str('phone', to.str('phone'));
    final checked = w.time('kyc_reviewed_at'),
        krietas = w.str('wallet') == 'krietas';
    return PayoutRequest(
      id: w.str('id'),
      name: krietas
          ? dots(['Krietas wallet', w.str('creator_name')])
          : w.str('creator_name', 'Creator'),
      photo: krietas ? Photos.krietasMark : api.link(w.text('photo_url')),
      network: to.str('bank_name', networkOf(phone)),
      phone: to.str('account_number', phoneText(phone)),
      amount: w.count('amount'),
      left: null,
      day: dayTitle(at),
      time: at == null ? '' : clock(at),
      checked: krietas
          ? 'Asked by the Krietas team'
          : checked != null
          ? 'Approved ${shortDay(checked)}'
          : w.flag('kyc_approved')
          ? 'Approved'
          : 'Not approved',
      status: ApiCreator.moveStatus(w.str('status')),
      agreed: w.str('status') == 'processing',
      canDecide: w.flag('manual_resolution_allowed'),
      closed: fullTime(w.time('completed_at') ?? w.time('admin_paid_at')),
    );
  }

  @override
  Future<void> savePayout(PayoutRequest payout, {String reason = ''}) => change(
    () => payout.status == MoveStatus.rejected
        ? api.post('/admin/withdrawals/${payout.id}/reject', {
            'rejection_reason': reason.trim(),
          })
        : api.post('/admin/withdrawals/${payout.id}/approve'),
  );

  @override
  Future<void> markPaid(PayoutRequest payout, String reference, String note) =>
      change(
        () => api.post('/admin/withdrawals/${payout.id}/mark-paid', {
          'external_payment_ref': reference.trim(),
          if (note.trim().isNotEmpty) 'admin_notes': note.trim(),
        }),
      );

  // Transactions --------------------------------------------------------------

  @override
  Future<AdminPage<PlatformMove>> moves([AdminSearch search = everything]) =>
      _page('transactions', search, _move);

  @override
  Future<PlatformMove?> oneMove(String id) async =>
      (await moves((ask: {'transaction_id': id}, page: 1))).firstOrNull;

  PlatformMove _move(Json t) {
    final at = t.time('completed_at') ?? t.time('created_at');
    final id = t.str('user_id'), kind = t.str('transaction_type');
    final type = t.str('direction') == 'outbound'
        ? MoneyType.payout
        : kind == 'kyc_fee'
        ? MoneyType.badge
        : kind == 'earn_fund'
        ? MoneyType.earn
        : MoneyType.funding;
    return PlatformMove(
      id: t.str('id'),
      name: t.str('user_name', t.str('user_email', 'Closed account')),
      // Krietas pays for its own campaigns and wallet.
      photo: t.flag('by_krietas') && t.str('user_name') == 'Krietas'
          ? Photos.krietasMark
          : api.link(t.text('photo_url')),
      type: type,
      network: networkOf(t.str('phone')),
      amount: t.count('amount'),
      day: dayTitle(at),
      date: fullTime(at),
      at: at,
      campaign: t.str('campaign_title'),
      phone: phoneText(t.str('phone')),
      status: ApiCreator.moveStatus(t.str('status')),
      record: switch (type) {
        MoneyType.payout when kind == 'manual_withdrawal' =>
          '/a/withdrawals/${t.str('id')}',
        MoneyType.funding || MoneyType.payout
            when t.text('escrow_id') != null =>
          '/a/funds/${t.str('escrow_id')}',
        MoneyType.earn => '/a/earn',
        _ => '/a/users/$id',
      },
    );
  }

  @override
  Future<void> deleteMove(String id) =>
      change(() => api.delete('/admin/transactions/$id'));

  // Reports and messages ------------------------------------------------------

  static String _sentence(String key) {
    final s = key.replaceAll('_', ' ').toLowerCase();
    return s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
  }

  @override
  Future<AdminPage<Report>> reports([AdminSearch search = everything]) => _page(
    'reports',
    search,
    (x) {
      final about = x.str('subject_id'), at = x.time('created_at');
      final campaign = x.str('subject_type') == 'campaign';
      return Report(
        id: x.str('id'),
        name: x.str('subject_label', campaign ? 'Campaign' : 'Account'),
        photo: api.link(x.text('photo_url')),
        reason: _sentence(x.str('reason')),
        words: x.str('description'),
        by: x.str('reporter_email', 'a closed account'),
        day: dayTitle(at),
        when: ago(at),
        evidence: const [],
        stage:
            ReportStage.values.asNameMap()[x.str('status')] ?? ReportStage.open,
        userId: campaign ? null : about,
        campaignId: campaign ? about : null,
        outcome: x.str('admin_notes'),
      );
    },
  );

  @override
  Future<Report?> oneReport(String id) async =>
      (await reports((ask: {'report_id': id}, page: 1))).firstOrNull;

  @override
  Future<void> saveReport(Report report) => change(
    () => api.patch('/admin/reports/${report.id}', {
      'status': report.stage.name,
      'admin_notes': report.outcome,
    }),
  );

  static const _noteStages = {
    'new': ContactStage.fresh,
    'in_progress': ContactStage.progress,
    'resolved': ContactStage.resolved,
    'spam': ContactStage.spam,
  };

  @override
  Future<List<ContactNote>> contactNotes() async => [
    for (final n in await api.list('/admin/submissions'))
      ContactNote(
        n.str('name', n.str('email')),
        n.str('email'),
        n.str('message'),
        ago(n.time('created_at')),
        _noteStages[n.str('status')] ?? ContactStage.fresh,
        n.str('id'),
      ),
  ];

  @override
  Future<void> saveContactNote(ContactNote note) => change(
    () => api.patch('/admin/submissions/${note.id}', {
      'status': _noteStages.entries
          .firstWhere((e) => e.value == note.stage)
          .key,
    }),
  );

  // Leads ---------------------------------------------------------------------

  Future<List<Json>> _leadRows() async =>
      (await api.map('$_ops/growth/prospects')).rows('items');

  @override
  Future<List<Lead>> leads() async => [
    for (final l in await _leadRows())
      Lead(
        id: l.str('id'),
        name: l.str('business'),
        about: [
          l.str('category'),
          l.str('market'),
        ].where((x) => x.isNotEmpty && x != 'Unclassified').join(' · '),
        website: l.str('domain'),
        email: l.str('contact_email'),
        subject: l.str('outreach_subject'),
        text: l.str('outreach_body'),
        ready:
            l.str('state') == 'draft_ready' && l.text('contact_email') != null,
        stage: switch (l.str('state')) {
          'contacted' || 'no_reply' => LeadStage.emailed,
          'responded' || 'joined' || 'onboarding' => LeadStage.interested,
          'do_not_contact' || 'delivery_review' => LeadStage.closed,
          final s when s.startsWith('archived') => LeadStage.closed,
          _ =>
            l.text('joined_profile_id') != null
                ? LeadStage.interested
                : LeadStage.toContact,
        },
      ),
  ];

  /// Records what the business said.
  @override
  Future<void> saveLead(Lead lead) => change(
    () => api.patch('$_ops/growth/prospects/${lead.id}/response', {
      'status': switch (lead.stage) {
        LeadStage.interested => 'interested',
        LeadStage.closed => 'not_interested',
        _ => 'follow_up',
      },
      if (lead.reply.trim().isNotEmpty) 'notes': lead.reply.trim(),
    }),
  );

  @override
  Future<void> contactLead(Lead lead) => change(
    () => api.post('$_ops/growth/prospects/${lead.id}/contact', {
      'recipient': lead.email,
      'reason': 'Reviewed and sent from the Krietas app',
    }, _long),
  );

  static const _long = Duration(seconds: 90);

  @override
  Future<void> draftLead(Lead lead) => change(
    () => api.post('$_ops/growth/prospects/${lead.id}/draft', null, _long),
  );

  @override
  Future<void> readLeadAgain(Lead lead) => change(
    () => api.post('$_ops/growth/prospects/${lead.id}/refresh', {
      'reason': 'Asked for again in the Krietas app',
    }),
  );

  @override
  Future<void> findBusiness(String website, String country, String category) =>
      change(
        () => api.post('$_ops/growth/prospects/research', {
          'website': website.trim(),
          'market': country,
          if (category.trim().length > 1) 'category': category.trim(),
        }),
      );

  // Email ---------------------------------------------------------------------

  @override
  Future<List<MailThread>> mail() async {
    final Json inbox;
    try {
      inbox = await api.map('/admin/emails/inbox');
    } on ApiException catch (e) {
      // Only the owner of the shared inbox can read it.
      if (e.status == 403) return const [];
      rethrow;
    }
    return [
      for (final t in inbox.rows('items'))
        () {
          final all = t.rows('messages');
          final theirs = all.where((m) => m.flag('inbound')).lastOrNull;
          final ours = all.where((m) => !m.flag('inbound')).lastOrNull;
          final open = const {
            'attention',
            'unknown',
            'flagged',
          }.contains(t.str('status'));
          return MailThread(
            id: t.str('id'),
            name: theirs?.str('sender') ?? ours?.str('to') ?? 'Email',
            photo: '',
            subject: t.str('subject', 'No subject'),
            when: ago(t.time('received_at')),
            text: theirs?.str('body') ?? '',
            draft: open ? t.str('reply') : ours?.str('body') ?? '',
            sent: !open,
            revision: t.str('revision'),
          );
        }(),
    ];
  }

  @override
  Future<void> saveMail(MailThread thread) => change(() async {
    if (!thread.sent) return;
    await api.post('/admin/emails/inbox/${thread.id}', {
      'revision': thread.revision,
      'action': 'reply',
      'body': thread.draft,
    }, _long);
  });

  MailTask _task(Json m, {bool sent = false}) {
    final at = m.time('updated_at');
    final who = m.str('name', m.str('to'));
    return MailTask(
      m.str('id'),
      m.str('subject', m.str('brief', 'Email')),
      '$who · ${sent ? 'sent' : m.str('status')} ${daysAgoText(at)}',
      sent: sent,
      text: m.str('message'),
      to: m.str('status') == 'draft' && m.text('recipient_id') != null
          ? MailTarget(
              m.str('recipient_id'),
              who,
              brand: m.str('audience') == 'brand',
            )
          : null,
    );
  }

  @override
  Future<MailBox> mailBox() async {
    final box = await api.map('/admin/emails/center', {'folder': 'sent'});
    final queue = await api.map('/admin/emails/center', {'folder': 'queue'});
    final drafts = await api.map('/admin/emails/center', {'folder': 'drafts'});
    Json? inbox;
    try {
      inbox = await api.map('/admin/emails/inbox');
    } on ApiException catch (e) {
      if (e.status != 403) rethrow;
    }
    return MailBox(
      auto: inbox?.flag('enabled') ?? false,
      connected: inbox?.flag('connected') ?? false,
      sent: [for (final m in box.rows('items')) _task(m, sent: true)],
      tasks: [
        for (final m in [...queue.rows('items'), ...drafts.rows('items')])
          _task(m),
      ],
    );
  }

  @override
  Future<void> setAutoMail(bool on) => change(
    () => api.post('/admin/emails/inbox/autopilot', {'enabled': on}, _long),
  );

  @override
  Future<void> cancelMailTask(String id) =>
      change(() => api.post('/admin/emails/messages/$id/cancel'));

  @override
  Future<List<MailTarget>> mailTargets(String search) async => [
    for (final audience in const ['brand', 'creator'])
      for (final p in (await api.map('/admin/emails/recipients', {
        'audience': audience,
        if (search.trim().isNotEmpty) 'query': search.trim(),
      })).rows('items'))
        MailTarget(
          p.str('id'),
          p.str('name', p.str('email')),
          brand: audience == 'brand',
          email: p.str('email'),
        ),
  ];

  @override
  Future<void> writeMail(
    MailTarget to, {
    String? draft,
    String subject = '',
    String message = '',
    String brief = '',
  }) => change(
    () => api.post('/admin/emails/tasks', {
      'task_id': uuid(),
      'audience': to.brand ? 'brand' : 'creator',
      'purpose': 'account_notification',
      'mode': message.trim().isEmpty ? 'ai_draft' : 'send',
      'recipient_ids': [to.id],
      'draft_id': ?draft,
      'subject': subject.trim(),
      'message': message.trim(),
      'brief': brief.trim(),
    }, _long),
  );

  // Figures -------------------------------------------------------------------

  static String _month(DateTime d) => monthName(d).substring(0, 3);

  /// First days of the last [n] months, the newest last.
  static List<DateTime> _months(int n) {
    final now = DateTime.now();
    return [for (var i = n - 1; i >= 0; i--) DateTime(now.year, now.month - i)];
  }

  static List<Bar> _byMonth(Iterable<(DateTime, int)> all, int months) => [
    for (final m in _months(months))
      (
        _month(m),
        all
            .where((x) => x.$1.year == m.year && x.$1.month == m.month)
            .fold(0, (a, x) => a + x.$2),
      ),
  ];

  static List<Bar> _byWeek(Iterable<(DateTime, int)> all) {
    final now = DateTime.now();
    final here = all.where(
      (x) => x.$1.year == now.year && x.$1.month == now.month,
    );
    return [
      for (var w = 0; w <= (now.day - 1) ~/ 7; w++)
        (
          'Wk ${w + 1}',
          here
              .where((x) => (x.$1.day - 1) ~/ 7 == w)
              .fold(0, (a, x) => a + x.$2),
        ),
    ];
  }

  static Fee? _feeOf(String name) => Fee.values.asNameMap()[name];

  Future<Json> _figures() => api.map('$_lists/figures');

  @override
  Future<AdminWaiting> waiting() async {
    final w = (await _figures()).child('waiting') ?? Json();
    return AdminWaiting(
      checks: w.count('checks'),
      checkFaces: [
        for (final x in w['check_faces'] as List? ?? const [])
          api.link(x as String?),
      ],
      earnCampaigns: w.count('earn_campaigns'),
      earnVideos: w.count('earn_videos'),
      funds: w.count('funds'),
      fundsAmount: w.count('funds_amount'),
      payouts: w.count('withdrawals'),
      payoutsAmount: w.count('withdrawals_amount'),
      reports: w.count('reports'),
    );
  }

  /// "2026-12" becomes "Dec", with its amount.
  static List<Bar> _bars(List<Json> months, int Function(Json) amount) => [
    for (final m in months)
      (_month(DateTime.parse('${m.str('month')}-01')), amount(m)),
  ];

  static List<(String, double)> _parts(List<Json> all) => [
    for (final x in all) (x.str('name'), x.decimal('part') ?? 0),
  ];

  @override
  Future<PlatformNumbers> numbers() async {
    final totals = api.map('/admin/dashboard/metrics');
    // The other figures still show when this one doesn't come.
    final income = _orNull(api.map('/admin/dashboard/earnings'));
    final counted = _figures();
    await Future.wait<Object?>([totals, income, counted, rates(again: true)]);
    final t = await totals, all = await income, f = await counted;

    // Counted by the server over everything there ever was.
    final byDay = [
      for (final d in all?.rows('days') ?? const <Json>[])
        if (_feeOf(d.str('fee')) case final fee?)
          (DateTime.parse(d.str('day')), fee, d.count('amount')),
    ];
    final amounts = [for (final (day, _, amount) in byDay) (day, amount)];
    final first = byDay.firstOrNull?.$1 ?? DateTime.now();
    final now = DateTime.now();
    final age = (now.year - first.year) * 12 + now.month - first.month + 1;

    EarningsPeriod period(List<Bar> bars, DateTime from) {
      final here = byDay.where((x) => !x.$1.isBefore(from)).toList();
      return EarningsPeriod(
        here.fold(0, (a, x) => a + x.$3),
        bars,
        shortDay(from),
        {
          for (final fee in Fee.values)
            fee: here.where((x) => x.$2 == fee).fold(0, (a, x) => a + x.$3),
        },
      );
    }

    final spent = f.child('spent') ?? Json();
    final spentBy = [
      for (final d in spent.rows('days'))
        (DateTime.parse(d.str('day')), d.count('amount')),
    ];
    final moved = f.rows('moved'), latest = moved.lastOrNull ?? Json();
    final earn = f.child('earn') ?? Json();
    final unpaid = f.child('not_funded') ?? Json();
    final noBadge = f.child('no_badge') ?? Json();
    final plainCreators = noBadge.count('creators');
    final plainBrands = noBadge.count('brands');
    return PlatformNumbers(
      creators: t.count('creators_count'),
      verifiedCreators: f.count('verified_creators'),
      brands: t.count('brands_count'),
      payingBrands: f.count('paying_brands'),
      faces: [for (final p in f.strings('faces')) api.link(p)],
      joined: _bars(f.rows('joined'), (m) => m.count('count')),
      payments: (
        done: t.count('payments_completed_count'),
        pending: t.count('payments_pending_count'),
        failed: t.count('payments_failed_count'),
      ),
      toCheck: t.count('pending_deliverables'),
      accepted: t.count('application_success_rate'),
      openCampaigns: t.count('active_campaigns') + earn.count('open'),
      held: t.count('escrow_held'),
      heldEarn: earn.count('held'),
      paidOut: f.count('paid_out'),
      spent: spent.count('total'),
      earned: all == null ? const [] : _byMonth(amounts, 6),
      heldAt: _bars(f.rows('held_at'), (m) => m.count('amount')),
      moved: _bars(moved, (m) => m.count('in') + m.count('out')),
      movedIn: latest.count('in'),
      movedOut: latest.count('out'),
      earnings: all == null
          ? const {}
          : {
              'This month': period(_byWeek(amounts), _months(1).single),
              '6 months': period(_byMonth(amounts, 6), _months(6).first),
              'All time': period(_byMonth(amounts, age.clamp(1, 12)), first),
            },
      funded: {
        '6 months': _byMonth(spentBy, 6),
        '3 months': _byMonth(spentBy, 3),
        'This month': _byWeek(spentBy),
      },
      fundingFees: t.count('escrow_brand_fees_collected'),
      platformFees: t.count('escrow_creator_fees_collected'),
      pendingFees: t.count('escrow_creator_fees_pending'),
      notFunded: (unpaid.count('count'), unpaid.count('fees')),
      noBadge: (
        plainCreators + plainBrands,
        plainCreators * Fees.now.creatorBadge +
            plainBrands * Fees.now.brandBadge,
      ),
      latest: [
        for (final x in all?.rows('latest') ?? const <Json>[])
          if (_feeOf(x.str('fee')) case final fee?)
            FeeLine(
              fee,
              x.str('title', fee == Fee.badge ? 'Verified badge' : 'Project'),
              fee == Fee.badge ? networkOf(x.str('who')) : x.str('who'),
              x.count('amount'),
              moveId: x.text('transaction_id'),
            ),
      ],
      verified: f.count('verified'),
      rejected: f.count('rejected'),
      categories: _parts(f.rows('categories')),
      industries: _parts(f.rows('industries')),
    );
  }

  static const _milestones = {
    'kyc_verified': 'Was verified',
    'badge_paid': 'Got the verified badge',
  };

  @override
  Future<ReferralNumbers> referralNumbers() async {
    final now = api.map('/admin/referrals');
    final month = api.map('/admin/referrals/sources', {'days': 30});
    await Future.wait([now, month]);
    final r = await now;
    final f = r.child('funnel') ?? Json();
    final days = (await month).rows('daily');
    return ReferralNumbers(
      earned: r.count('spent'),
      budget: r.count('budget'),
      visits: f.count('clicks'),
      joined: f.count('joined'),
      verified: f.count('verified'),
      badges: f.count('badges'),
      trends: [
        for (final key in const ['clicks', 'joined', 'verified', 'badges'])
          _threeDays(days, key),
      ],
      places: [
        for (final s in r.rows('sources').take(4))
          InvitePlace(
            _sentence(s.str('source')),
            s.count('clicks'),
            s.count('joined'),
            s.count('verified'),
          ),
      ],
      top: [
        for (final u in r.rows('top_referrers').take(2))
          (
            u.str('user_id'),
            u.str('name'),
            api.link(u.text('photo_url')),
            u.count('earned'),
          ),
      ],
      held: [
        for (final h in r.rows('held'))
          HeldReward(
            id: h.str('id'),
            amount: h.count('amount'),
            inviter: h.str('referrer_name'),
            invited: h.str('referred_name'),
            reached:
                _milestones[h.str('milestone')] ??
                _sentence(h.str('milestone')),
            why: h.str('reason', 'Krietas wants to look at it first.'),
          ),
      ],
    );
  }

  /// Joins days until ten columns are left.
  static List<Bar> _threeDays(List<Json> days, String key) {
    if (days.isEmpty) return const [];
    final size = (days.length / 10).ceil();
    return [
      for (var i = 0; i < days.length; i += size)
        (
          shortDay(DateTime.tryParse(days[i].str('date')) ?? DateTime.now()),
          days.skip(i).take(size).fold(0, (a, d) => a + d.count(key)),
        ),
    ];
  }

  @override
  Future<void> decideReward(
    HeldReward reward, {
    required bool approve,
    required String reason,
  }) => change(
    () => api.post('/admin/referrals/rewards/${reward.id}', {
      'action': approve ? 'release' : 'reverse',
      'reason': reason.trim(),
    }),
  );

  static const _channelNames = {
    'invitation': 'Invitations',
    'referral': 'Invitations',
    'social': 'Social media',
    'search': 'Search',
    'direct': 'Direct',
    'website': 'Other websites',
  };

  @override
  Future<SourceNumbers> sources(int days) async {
    final s = await api.map('/admin/referrals/sources', {'days': days});
    final grown = await api.map('/admin/dashboard/user-growth', {
      'range': days <= 7
          ? 'week'
          : days <= 30
          ? 'month'
          : 'quarter',
    });
    final clicks = s.child('invitation_clicks') ?? Json();
    List<(String, int)> names(String list, String key) => [
      for (final x in s.rows(list)) (_sentence(x.str(key)), x.count('signups')),
    ];
    return SourceNumbers(
      accounts: _threeDays(grown.rows('points'), 'new_users'),
      channels: [
        for (final x in s.rows('signups_by_channel'))
          (
            _channelNames[x.str('channel')] ?? _sentence(x.str('channel')),
            x.count('signups'),
          ),
      ],
      clicks: clicks.count('clicks'),
      visitors: clicks.count('visitors'),
      repeats: clicks.count('repeat_clicks'),
      bots: clicks.count('bot_clicks'),
      links: [
        for (final l in s.rows('top_links').take(5))
          (
            l.str('owner', 'Someone'),
            _sentence(l.str('source')),
            l.count('clicks'),
            l.count('joined'),
          ),
      ],
      sites: [
        for (final x in s.rows('invitation_clicks_by_site').take(5))
          (x.str('site'), x.count('clicks'), x.count('joined')),
      ],
      countries: [
        for (final x in s.rows('signups_by_country').take(4))
          (_country(x.str('country')), x.count('signups')),
      ],
      devices: names('signups_by_device', 'device'),
    );
  }

  static String _country(String code) =>
      const {
        'TZ': 'Tanzania',
        'KE': 'Kenya',
        'UG': 'Uganda',
        'RW': 'Rwanda',
        'BI': 'Burundi',
        'ZA': 'South Africa',
        'US': 'United States',
        'GB': 'United Kingdom',
      }[code] ??
      code;

  @override
  Future<SocialNumbers> socialNumbers() async {
    final o = await api.map('/admin/insights/overview');
    return SocialNumbers(
      followers: o.count('total_verified_followers'),
      accounts: o.count('connected_accounts'),
      verified: o.count('verified_creators'),
      er: o.decimal('avg_engagement_rate'),
      platforms: {
        for (final MapEntry(:key, :value)
            in (o.child('platform_distribution') ?? Json()).entries)
          ?platformOf(key): value as int,
      },
    );
  }

  LogEntry _log(Json a, {bool who = true}) {
    final kind = switch (a.str('category')) {
      'auth' || 'security' || 'kyc' || 'admin' => LogKind.security,
      'payment' ||
      'payments' ||
      'escrow' ||
      'withdrawal' ||
      'financial' => LogKind.money,
      'campaign' ||
      'campaigns' ||
      'application' ||
      'deliverable' => LogKind.campaigns,
      _ => LogKind.other,
    };
    final id = a.text('subject_id');
    return LogEntry(
      plainLog(a.str('summary', _sentence(a.str('action')))),
      [
        if (who) a.str('actor_name'),
        chatTime(a.time('created_at')),
      ].where((x) => x.isNotEmpty).join(' · '),
      kind,
      amount: a.child('metadata')?.count('amount') ?? 0,
      route: id == null
          ? null
          : switch (a.str('subject_type')) {
              'escrow' => '/a/funds/$id',
              'withdrawal' => '/a/withdrawals/$id',
              'campaign' => '/a/campaigns/$id',
              'user' || 'profile' || 'creator' || 'brand' => '/a/users/$id',
              'report' => '/a/reports/$id',
              _ => null,
            },
    );
  }

  @override
  Future<List<LogEntry>> activityLog() async => [
    for (final a in (await api.map('/admin/activity', {
      'limit': 200,
    })).rows('items'))
      _log(a),
  ];

  static String _dollars(double v) => '\$${v.toStringAsFixed(2)}';

  @override
  Future<List<ServiceUse>> budgets() async {
    final all =
        (await api.map('$_ops/settings/service-budgets')).child('services') ??
        Json();
    double? part(num used, num limit) =>
        limit <= 0 ? null : (used / limit).clamp(0, 1).toDouble();
    return [
      for (final (key, name) in const [
        ('resend', 'Email, one-way'),
        ('mailmoose', 'Email with replies'),
      ])
        if (all.child(key) case final m?)
          ServiceUse(
            name,
            '${m.count('day_used')} of ${m.count('day_limit')}',
            'today',
            part(m.count('day_used'), m.count('day_limit')),
          ),
      if (all.child('firecrawl') case final f?)
        ServiceUse(
          'Web research',
          // Extra credits can leave more than the plan has.
          '${max(0, f.count('plan') - f.count('remaining'))} of ${f.count('plan')}',
          'this month',
          part(f.count('plan') - f.count('remaining'), f.count('plan')),
        ),
      if (all.child('groq') case final g?)
        ServiceUse(
          'AI',
          '${shortCount(g.count('used'))} of ${shortCount(g.count('limit'))} '
              'tokens',
          'last 24 hours',
          part(g.count('used'), g.count('limit')),
        ),
      if (all.child('apify') case final a?)
        ServiceUse(
          'Instagram data',
          '${_dollars(a.decimal('used_usd') ?? 0)} of '
              '${_dollars(a.decimal('limit_usd') ?? 0)}',
          'this month',
          part(a.decimal('used_usd') ?? 0, a.decimal('limit_usd') ?? 0),
        ),
    ];
  }

  // FRIDAY --------------------------------------------------------------------

  AiReport _report(Json r) => AiReport(
    id: r.str('id'),
    title: r.str('title', 'Report'),
    when: _sentence(daysAgoText(r.time('created_at'))),
    summary: r.str('summary'),
    reviewed: r.str('status') == 'reviewed',
    points: [
      for (final b in r.rows('blocks'))
        if (b.str('type') == 'text')
          (b.str('heading', 'Note'), b.str('body'), false)
        else if (b.str('type') == 'callout')
          (
            b.str('tone') == 'good'
                ? 'Good news'
                : b.str('tone') == 'warning'
                ? 'Needs attention'
                : 'Good to know',
            b.str('body'),
            b.str('tone') == 'warning',
          ),
    ],
  );

  static const _runNames = {
    'completed': 'Finished',
    'failed': 'Stopped',
    'running': 'Running',
  };

  @override
  Future<Assistant> assistant() async {
    final board = api.map('$_ops/agents');
    final used = api.map('$_ops/usage', {'days': 1});
    final leads = api.map('$_ops/growth/prospects');
    final reports = api.list('$_ops/insights', {'limit': 30});
    final runs = api.list('$_ops/runs', {'limit': 20});
    final budget = budgets();
    await Future.wait([board, used, leads, reports, runs, budget]);
    final b = await board, u = (await used).child('totals') ?? Json();
    final c = (await leads).child('counts') ?? Json();
    final mail = (await budget)
        .where((x) => x.name.startsWith('Email'))
        .firstOrNull;
    return Assistant(
      on: b.child('suite')?.str('mode') == 'live',
      tools: b.child('tool_loop')?.str('mode') == 'live',
      routines: [
        for (final a in b.rows('agents'))
          Routine(
            a.str('agent'),
            _sentence(a.str('agent')),
            a.str('description', _every(a.count('interval_seconds'))),
            a.str('mode') == 'live',
          ),
      ],
      runs: [
        for (final r in await runs)
          AgentRun(
            _sentence(r.str('agent')),
            [
              _runNames[r.str('status')] ?? _sentence(r.str('status')),
              chatTime(r.time('created_at') ?? r.time('started_at')),
            ].where((x) => x.isNotEmpty).join(' · '),
            agent: r.str('agent'),
            failed: r.str('status') == 'failed',
          ),
      ],
      calls: u.count('calls'),
      cost: u.decimal('estimated_usd'),
      tokens: u.count('prompt_tokens') + u.count('completion_tokens'),
      emailsLeft: mail == null ? '' : '${mail.used} sent today',
      growth: [
        ('Businesses found', '${c.count('visible')}'),
        ('Brands contacted', '${c.count('contacted')}'),
        ('Replies', '${c.count('responded')}'),
        ('Joined', '${c.count('joined')}'),
        ('First campaigns', '${c.count('launched')}'),
      ],
      reports: [for (final r in await reports) _report(r)],
    );
  }

  static String _every(int seconds) => seconds < 3600
      ? 'Every ${seconds ~/ 60} minutes'
      : seconds < 86400
      ? 'Every ${seconds ~/ 3600} hours'
      : 'Every day';

  @override
  Future<String> ask(String question, {String? before}) => attempt(
    () async => Json.from(
      await api.post('$_ops/ask', {
        'question': question,
        if (before != null && before.length > 2) 'previous_question': before,
      }, _long) as Map,
    ).str('answer').replaceAll(RegExp(r'\s*\[\d{1,2}\]'), ''),
  );

  @override
  Future<AiReport> aiReport(String id) async =>
      _report(await api.map('$_ops/insights/$id'));

  @override
  Future<void> newAiReport() => change(
    () => api.post('$_ops/insights/generate', const <String, Object>{}, _long),
  );

  @override
  Future<void> reviewAiReport(String id) => change(
    () => api.post('$_ops/insights/$id/review', {'status': 'reviewed'}),
  );

  @override
  Future<void> sendAiReport(String id) =>
      change(() => api.post('$_ops/insights/$id/email', {'to': 'all'}, _long));

  @override
  Future<List<Learned>> knowledge() async {
    final parts = [
      for (final s in const ['active', 'retired'])
        api.list('$_ops/knowledge', {'status': s, 'limit': 100}),
    ];
    return [
      for (final rows in await Future.wait(parts))
        for (final k in rows)
          Learned(
            id: k.str('id'),
            text: k.str('statement'),
            who: _sentence(k.str('agent')),
            level: switch (k.decimal('confidence') ?? 0) {
              >= .8 => 'High',
              >= .5 => 'Medium',
              _ => 'Low',
            },
            proof: k.count('times_confirmed') < 2
                ? 'Seen once'
                : 'Confirmed ${k.count('times_confirmed')} times',
            source: _sentence(k.str('source')),
            used: k.str('status') == 'active',
          ),
    ];
  }

  @override
  Future<void> useKnowledge(Learned item, bool on, String reason) => change(
    () => on
        ? api.post('$_ops/knowledge/${item.id}/restore')
        : api.post('$_ops/knowledge/${item.id}/retire', {
            'reason': reason.trim(),
          }),
  );

  @override
  Future<void> turnAgent(String id, bool on) => change(() async {
    final name = switch (id) {
      'agents' => 'suite',
      'tools' => 'tool_loop',
      _ => id,
    };
    final b = await api.map('$_ops/agents');
    final now = name == 'suite' || name == 'tool_loop'
        ? b.child(name)
        : b.rows('agents').where((a) => a.str('agent') == name).firstOrNull;
    if (now == null) throw const ApiException('This agent is gone.');
    final limit = now.count('daily_limit');
    await api.put('$_ops/settings/suite/$name', {
      'mode': on ? 'live' : 'off',
      'expected_version': now.count('version'),
      'daily_limit': limit > 0 ? limit : now.count('recommended_limit'),
      'reason': 'Turned ${on ? 'on' : 'off'} in the Krietas app',
    });
  });

  @override
  Future<void> retryAgent(String agent) =>
      change(() => api.post('$_ops/agents/$agent/retry'));

  // Platform settings ---------------------------------------------------------

  /// The name on a page and the one of the API.
  static const _numbersOf = {
    'brandFee': 'brand_escrow_fee_percent',
    'creatorFee': 'creator_fee_percent',
    'checkoutFee': 'customer_checkout_fee_percent',
    'providerFee': 'checkout_provider_fee_percent',
    'payoutPercent': 'collector_provider_cost_percent',
    'creatorBadge': 'creator_kyc_fee_amount',
    'brandBadge': 'brand_kyc_fee_amount',
    'creatorReward': 'referral_kyc_reward',
    'brandReward': 'referral_brand_kyc_reward',
    'holdDays': 'referral_hold_days',
    'monthLimit': 'referral_referrer_monthly_cap',
    'minWithdrawal': 'min_creator_withdrawal_amount',
    'minBudget': 'min_campaign_budget',
    'maxBudget': 'max_campaign_budget',
    'payoutFixed': 'collector_provider_cost_fixed',
  };
  static const _switches = {
    'snippe': 'snippe_mobile_enabled',
    'autoPayouts': 'creator_auto_withdrawals_enabled',
    'withdrawals': 'creator_manual_withdrawals_enabled',
    'rewardCreators': 'referrals_creator_enabled',
    'rewardBrands': 'referrals_brand_enabled',
    'autoVerify': 'auto_verify_creators',
  };
  static const _sourceNames = {
    'auto': 'Automatic',
    'apify': 'Apify',
    'session': 'Session',
  };

  @override
  Future<Map<String, Object>> platform() async {
    final all = api.map('/admin/settings');
    final setup = api.map('$_ops/ai-setup');
    final invited = _orNull(api.list('/admin/settings/invitations'));
    final balance = _orNull(api.map('/admin/settings/snippe-balance'));
    final suite = api.map('$_ops/agents');
    await Future.wait([all, setup, invited, balance, suite]);
    final s = await all, ai = await setup, a = await suite;
    final keys = s.child('payment_secrets') ?? Json();
    final money = await balance;
    return {
      for (final MapEntry(:key, :value) in _numbersOf.entries)
        key: value.endsWith('percent')
            ? percent(s.decimal(value) ?? 0).replaceAll('%', '')
            : groupDigits(s.count(value)),
      for (final MapEntry(:key, :value) in _switches.entries)
        key: s.flag(value),
      'chargeBadge': s.str('kyc_mode') == 'kyc_with_fee',
      'categories': s.strings('supported_categories').join(','),
      'source':
          _sourceNames[keys.str('instagram_data_provider')] ?? 'Automatic',
      'agents': a.child('suite')?.str('mode') == 'live',
      'tools': a.child('tool_loop')?.str('mode') == 'live',
      'balance': money?.count('available', -1) ?? -1,
      for (final (name, on) in [
        ('snippeKey', keys.flag('snippe_api_key_set')),
        ('snippeSigning', keys.flag('snippe_webhook_secret_set')),
        ('apifyKey', keys.flag('apify_api_token_set')),
        ('Groq', ai.flag('configured')),
        ('Firecrawl', ai.flag('firecrawl_configured')),
        ('Mailmoose', ai.flag('mailmoose_configured')),
      ])
        name: on,
      'model': ai.str('model', 'auto'),
      'webhook':
          s.child('payment_providers')?.child('snippe')?.str('webhook_url') ??
          '',
      'invited': [
        for (final i in await invited ?? const <Json>[])
          if (i.str('status', 'pending') == 'pending')
            '${i.str('email')},'
                '${i.str('role', i.str('admin_role')) == 'ops' ? 'Operations' : 'Support'},'
                '${-daysAgo(i.time('expires_at') ?? DateTime.now())}',
      ].join('\n'),
    };
  }

  /// Parts only the owner may see are left out for the rest of the team.
  Future<T?> _orNull<T>(Future<T> load) async {
    try {
      return await load;
    } on ApiException {
      return null;
    }
  }

  @override
  Future<void> savePlatform(Map<String, Object> changes, {String code = ''}) =>
      change(() async {
        num number(String key) {
          final n = num.tryParse(
            '${changes[key]}'.replaceAll(RegExp(r'[\s,]'), ''),
          );
          if (n == null || n < 0) {
            throw const ApiException('Check the numbers and try again.');
          }
          return n;
        }

        final body = <String, Object>{
          for (final MapEntry(:key, :value) in _numbersOf.entries)
            if (changes.containsKey(key))
              value: value.endsWith('percent')
                  ? number(key)
                  : number(key).round(),
          for (final MapEntry(:key, :value) in _switches.entries)
            value: ?changes[key],
          if (changes['chargeBadge'] case final bool on)
            'kyc_mode': on ? 'kyc_with_fee' : 'kyc_only',
          if (changes['categories'] case final String list)
            'supported_categories': [
              for (final x in list.split(','))
                if (x.trim().isNotEmpty) x.trim(),
            ],
        };
        if (body.isEmpty) return;
        await api.patch('/admin/settings', {
          ...body,
          if (code.isNotEmpty) 'totp_code': code,
        });
        forgetRates();
      });

  static const _platformKeys = {
    'snippe_api_key',
    'snippe_webhook_secret',
    'apify_api_token',
  };

  @override
  Future<void> saveKeys(Map<String, String> keys, {String code = ''}) =>
      change(() async {
        final platform = {
          for (final MapEntry(:key, :value) in keys.entries)
            if (_platformKeys.contains(key)) key: value,
        };
        final ai = {
          for (final MapEntry(:key, :value) in keys.entries)
            if (!_platformKeys.contains(key))
              if (value.isEmpty) 'clear_$key': true else key: value,
        };
        final proof = {if (code.isNotEmpty) 'totp_code': code};
        if (platform.isNotEmpty) {
          await api.patch('/admin/settings', {...platform, ...proof});
        }
        if (ai.isNotEmpty) {
          await api.write(
            'PUT',
            '$_ops/settings/ai-setup',
            body: {...ai, ...proof},
            wait: _long,
          );
        }
      });

  @override
  Future<void> testService(String name) => attempt(
    () => api.post(
      switch (name) {
        'Firecrawl' => '$_ops/settings/ai-setup/firecrawl/test',
        'Mailmoose' => '$_ops/settings/ai-setup/mailmoose/test',
        'Instagram' => '/admin/settings/instagram-api/test',
        _ => '$_ops/settings/ai-setup/test',
      },
      null,
      _long,
    ),
  );

  @override
  Future<void> testPayment(String phone, int amount) => attempt(
    () => api.post('/admin/settings/snippe-test-push', {
      'phone': phoneDigits(phone),
      'amount': amount,
    }, _long),
  );

  @override
  Future<void> inviteAdmin(String email, String role) => change(
    () => api.post('/admin/settings/invitations', {
      'email': email.trim(),
      'role': role == 'Operations' ? 'ops' : 'support',
    }, _long),
  );

  @override
  Future<void> cancelAdminInvite(String email) =>
      change(() => api.delete('/admin/settings/invitations', {'email': email}));
}

/// "34,200", "34.2K followers" or "1.2M" as a number.
int? parseCount(String text) {
  final m = RegExp(r'^\s*([\d.,\s]*\d)\s*([KkMm]?)')
      .firstMatch(text.replaceAll(',', ''));
  final n = num.tryParse(m?.group(1)?.replaceAll(' ', '') ?? '');
  if (n == null) return null;
  return (n *
          switch (m!.group(2)!.toLowerCase()) {
            'k' => 1000,
            'm' => 1000000,
            _ => 1,
          })
      .round();
}
