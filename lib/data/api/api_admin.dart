import 'dart:math';

import '../../domain/models/admin.dart';
import '../../domain/models/admin_numbers.dart';
import '../../domain/models/brand.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/format.dart';
import '../../domain/use_cases/log_text.dart';
import 'api_auth.dart';
import 'api_brand.dart';
import 'api_creator.dart';
import 'api_json.dart';
import 'api_store.dart';

const _ops = '/admin/operations';

/// What the Krietas team reads and decides. Figures the API has no total for
/// are counted here from its own records.
mixin ApiAdmin on ApiStore, ApiAuth, ApiCreator, ApiBrand
    implements AdminRepository {
  // Users ---------------------------------------------------------------------

  static String _kind(AdminUser u) => u.brand ? 'brand' : 'creator';

  Future<List<Json>> _userRows(String type) =>
      api.list('/admin/users', {'user_type': type});

  Future<Map<String, Json>> _photos() async {
    final parts = [_userRows('creator'), _userRows('brand')];
    return {
      for (final rows in await Future.wait(parts))
        for (final u in rows) u.str('user_id'): u,
    };
  }

  String _photo(Map<String, Json> users, String id) {
    final u = users[id];
    return api.link(u?.text('avatar_url') ?? u?.text('logo_url'));
  }

  Future<List<Json>> _checkRows() => api.list('/admin/kyc', {'status': 'all'});

  /// The newest decision about each person.
  static Map<String, Kyc> _kycOf(List<Json> checks) {
    final all = <String, Kyc>{};
    for (final c in checks) {
      final kyc = ApiAuth.kycOf(c.str('status'));
      final id = c.str('user_id');
      if (!all.containsKey(id) || kyc == Kyc.approved) all[id] = kyc;
    }
    return all;
  }

  AdminUser _user(
    Json u,
    bool brand,
    Kyc kyc, {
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
      kyc: u.flag('verified') ? Kyc.approved : kyc,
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
  Future<List<AdminUser>> users() async {
    final people = _userRows('creator'), brands = _userRows('brand');
    final checks = _checkRows();
    final plain = api.list('/admin/users');
    await Future.wait([people, brands, checks, plain]);
    final kyc = _kycOf(await checks);
    final status = {
      for (final p in await plain) p.str('id'): p.str('account_status'),
    };
    AdminUser one(Json u, bool brand) {
      final id = u.str('user_id');
      return _user(
        {...u, 'account_status': status[id]},
        brand,
        kyc[id] ?? Kyc.none,
      );
    }

    return [
      for (final u in await people) one(u, false),
      for (final u in await brands) one(u, true),
    ];
  }

  final _socialIds = <String, String>{};

  @override
  Future<AdminUser?> user(String id) async {
    final rows = api.list('/admin/users');
    final checks = _checkRows();
    final reported = api.list('/admin/reports');
    await Future.wait([rows, checks, reported]);
    final row = (await rows).where((r) => r.str('id') == id).firstOrNull;
    if (row == null) return null;
    final brand = row.str('role') == 'brand';
    final path = '/admin/users/${brand ? 'brand' : 'creator'}/$id';
    final detail = api.map(path);
    final kyc = _kycOf(await checks)[id] ?? Kyc.none;
    final reports = (await reported)
        .where((r) => r.str('subject_id') == id)
        .length;
    if (brand) {
      final funds = await api.list('/admin/escrow');
      return _user(
        await detail,
        true,
        kyc,
        reports: reports,
        held: funds
            .where((f) => f.str('brand_id') == id)
            .fold(0, (a, f) => a + f.count('balance_locked')),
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
      await detail,
      false,
      kyc,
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
    final row = (await api.list('/admin/users'))
        .where((r) => r.str('id') == id)
        .firstOrNull;
    if (row == null) throw const ApiException('This account is gone.');
    await api.delete('/admin/users/${row.str('role')}/$id');
  });

  // Identity checks -----------------------------------------------------------

  @override
  Future<List<IdentityCheck>> checks() async {
    final rows = _checkRows(), users = _photos();
    await Future.wait([rows, users]);
    final people = await users;
    return [for (final c in await rows) _check(c, people)];
  }

  IdentityCheck _check(Json c, Map<String, Json> people) {
    final brand = c.str('user_type') == 'brand';
    final d = c.child(brand ? 'brand_kyc' : 'creator_kyc') ?? Json();
    final sent = c.time('submitted_at');
    final number = brand ? d.str('tin_number') : d.str('nida_number');
    final id = c.str('user_id');
    final social = people[id]?.child('social') ?? Json();
    String end(String s) => s.length < 4 ? s : s.substring(s.length - 4);
    return IdentityCheck(
      id: c.str('submission_id', c.str('id')),
      userId: id,
      name: c.str(
        'user_name',
        d.str(brand ? 'business_name' : 'legal_name', 'No name'),
      ),
      photo: _photo(people, id),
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
      socials: [
        for (final MapEntry(:key, :value) in social.entries)
          (platformOf(key)?.label ?? key, '@$value'),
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
  Future<List<BrandCampaign>> allCampaigns() async => [
    for (final c in await api.list('/admin/campaigns'))
      // A brand's draft is its own business.
      if (c.str('status') != 'DRAFT') brandCampaignFrom(c),
  ];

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
  Future<List<AdminApplication>> applications() async {
    final rows = pages('/admin/applications'), users = _photos();
    await Future.wait([rows, users]);
    final people = await users;
    return [
      for (final a in await rows)
        AdminApplication(
          a.str('creator_id'),
          a.str('creator_name', 'Creator'),
          _photo(people, a.str('creator_id')),
          a.str('campaign_id'),
          a.str('campaign_title', 'Campaign'),
          a.count('price_bid'),
          switch (a.str('status')) {
            'PENDING' => ProposalStage.pending,
            'REJECTED' => ProposalStage.rejected,
            _ => ProposalStage.accepted,
          },
          id: a.str('id'),
          verified: people[a.str('creator_id')]?.flag('verified') ?? false,
          today: switch (a.time('applied_at')) {
            final t? => daysAgo(t) == 0,
            _ => false,
          },
        ),
    ];
  }

  @override
  Future<void> saveApplication(AdminApplication application) => change(
    () => api.patch('/admin/applications/${application.id}/status', {
      'status': application.stage == ProposalStage.rejected
          ? 'REJECTED'
          : 'ACCEPTED',
    }),
  );

  // Project funds -------------------------------------------------------------

  static const _unpaid = {'initiated', 'cancelled'};

  @override
  Future<List<ProjectFund>> funds() async {
    final parts = [
      api.list('/admin/escrow'),
      api.list('/admin/deliverables'),
      api.list('/admin/campaigns'),
    ];
    final users = _photos();
    await Future.wait([...parts, users, rates()]);
    final [funds, sent, campaigns] = await Future.wait(parts);
    final people = await users;
    final work = {for (final d in sent.reversed) d.str('escrow_id'): d};
    final covers = {
      for (final c in campaigns) c.str('id'): api.link(c.text('thumbnail_url')),
    };
    return [
      for (final f in funds)
        if (!_unpaid.contains(f.str('status')))
          _fund(f, work[f.str('id')], covers, people),
    ];
  }

  ProjectFund _fund(
    Json f,
    Json? d,
    Map<String, String> covers,
    Map<String, Json> people,
  ) {
    final status = f.str('status');
    final paid = f.time('released_at') ?? f.time('created_at');
    return ProjectFund(
      id: f.str('id'),
      title: f.str('campaign_title', 'Project'),
      photo: covers[f.str('campaign_id')] ?? '',
      brand: f.str('brand_name', 'Brand'),
      brandPhoto: _photo(people, f.str('brand_id')),
      creator: f.str('creator_name', 'Creator'),
      creatorPhoto: _photo(people, f.str('creator_id')),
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
      submitted: fullTime(d?.time('submitted_at')),
      closed: fullTime(paid),
      decision: status == 'refunded' ? 'The brand got the money back' : '',
      work: switch (d?.str('status')) {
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
  Future<List<PayoutRequest>> payouts() async {
    final rows = api.list('/admin/withdrawals', {'limit': 200});
    final users = _photos(), checks = _checkRows();
    await Future.wait([rows, users, checks]);
    final people = await users;
    final approved = {
      for (final c in await checks)
        if (c.str('status') == 'verified')
          c.str('user_id'): c.time('reviewed_at'),
    };
    return [for (final w in await rows) _payout(w, people, approved)];
  }

  PayoutRequest _payout(
    Json w,
    Map<String, Json> people,
    Map<String, DateTime?> approved,
  ) {
    final id = w.str('user_id'), at = w.time('created_at');
    final to = w.child('destination_details') ?? Json();
    final phone = w.str('phone', to.str('phone'));
    final checked = approved[id], krietas = w.str('wallet') == 'krietas';
    return PayoutRequest(
      id: w.str('id'),
      name: krietas
          ? dots(['Krietas wallet', w.str('creator_name')])
          : w.str('creator_name', 'Creator'),
      photo: krietas ? '' : _photo(people, id),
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
          : approved.containsKey(id)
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
  Future<List<PlatformMove>> moves() async {
    final rows = pages('/admin/transactions'), users = _photos();
    await Future.wait([rows, users]);
    final people = await users;
    return [for (final t in await rows) _move(t, people)];
  }

  PlatformMove _move(Json t, Map<String, Json> people) {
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
      photo: _photo(people, id),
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

  @override
  Future<MoveStatus> checkMove(String id) => change(() async {
    await api.post('/admin/transactions/$id/sync-status');
    final now = (await pages('/admin/transactions'))
        .where((t) => t.str('id') == id)
        .firstOrNull;
    return ApiCreator.moveStatus(now?.str('status') ?? '');
  });

  // Reports and messages ------------------------------------------------------

  static String _sentence(String key) {
    final s = key.replaceAll('_', ' ').toLowerCase();
    return s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
  }

  @override
  Future<List<Report>> reports() async {
    final rows = api.list('/admin/reports'), users = _photos();
    final campaigns = api.list('/admin/campaigns');
    await Future.wait([rows, users, campaigns]);
    final people = await users;
    final covers = {
      for (final c in await campaigns)
        c.str('id'): api.link(c.text('thumbnail_url')),
    };
    return [
      for (final x in await rows)
        () {
          final about = x.str('subject_id'), at = x.time('created_at');
          final campaign = x.str('subject_type') == 'campaign';
          return Report(
            id: x.str('id'),
            name: x.str('subject_label', campaign ? 'Campaign' : 'Account'),
            photo: campaign ? covers[about] ?? '' : _photo(people, about),
            reason: _sentence(x.str('reason')),
            words: x.str('description'),
            by: x.str('reporter_email', 'a closed account'),
            day: dayTitle(at),
            when: ago(at),
            evidence: const [],
            stage:
                ReportStage.values.asNameMap()[x.str('status')] ??
                ReportStage.open,
            userId: campaign ? null : about,
            campaignId: campaign ? about : null,
            outcome: x.str('admin_notes'),
          );
        }(),
    ];
  }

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

  static List<(String, double)> _parts(Iterable<String> names) {
    final n = <String, int>{};
    var all = 0;
    for (final x in names.where((x) => x.isNotEmpty)) {
      n.update(x, (c) => c + 1, ifAbsent: () => 1);
      all++;
    }
    final top = n.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in top.take(3)) (e.key, e.value / all)];
  }

  @override
  Future<PlatformNumbers> numbers() async {
    final totals = api.map('/admin/dashboard/metrics');
    final parts = [
      api.list('/admin/escrow'),
      pages('/admin/transactions'),
      api.all('/admin/earn/campaigns', {'limit': 50}),
      _userRows('creator'),
      _userRows('brand'),
      _checkRows(),
      pages('/admin/applications'),
    ];
    await Future.wait([totals, ...parts, rates()]);
    final t = await totals;
    final [funds, moves, earn, creators, brands, checks, applied] =
        await Future.wait(parts);

    final paid = [
      for (final f in funds)
        if (!_unpaid.contains(f.str('status'))) f,
    ];
    DateTime funded(Json f) =>
        f.time('funded_at') ?? f.time('created_at') ?? DateTime(2000);

    final income = <(DateTime, FeeLine)>[];
    void earned(DateTime? at, Fee fee, String title, String who, int amount) {
      if (at != null && amount > 0) {
        income.add((at, FeeLine(fee, title, who, amount)));
      }
    }

    for (final f in paid) {
      final title = f.str('campaign_title', 'Project');
      if (f.str('status') != 'refunded') {
        final at = funded(f), who = f.str('brand_name');
        earned(at, Fee.funding, title, who, f.count('brand_service_fee'));
        earned(at, Fee.checkout, title, who, f.count('checkout_fee'));
      }
      earned(
        f.time('released_at'),
        Fee.platform,
        title,
        f.str('creator_name'),
        f.count('amount_total') - f.count('creator_payout'),
      );
    }
    for (final m in moves) {
      if (m.str('transaction_type') == 'kyc_fee' &&
          m.str('status') == 'completed') {
        income.add((
          m.time('completed_at') ?? m.time('created_at') ?? DateTime(2000),
          FeeLine(
            Fee.badge,
            m.str('user_name', 'Verified badge'),
            networkOf(m.str('phone')),
            m.count('amount'),
            moveId: m.str('id'),
          ),
        ));
      }
    }
    for (final c in earn) {
      if (c.time('funded_at') case final at?) {
        earned(
          at,
          Fee.earn,
          c.str('title'),
          c.child('brand')?.str('name') ?? 'Krietas',
          c.count('service_fee'),
        );
      }
    }
    income.sort((a, b) => b.$1.compareTo(a.$1));
    final amounts = [for (final (at, x) in income) (at, x.amount)];
    final first = income.lastOrNull?.$1 ?? DateTime.now();
    final now = DateTime.now();
    final age = (now.year - first.year) * 12 + now.month - first.month + 1;

    EarningsPeriod period(List<Bar> bars, DateTime from) {
      final here = income.where((x) => !x.$1.isBefore(from)).toList();
      return EarningsPeriod(
        here.fold(0, (a, x) => a + x.$2.amount),
        bars,
        shortDay(from),
        {
          for (final fee in Fee.values)
            fee: here
                .where((x) => x.$2.fee == fee)
                .fold(0, (a, x) => a + x.$2.amount),
        },
      );
    }

    final spent = [
      for (final f in paid) (funded(f), f.count('brand_total_payment')),
      for (final c in earn)
        if (c.time('funded_at') case final at?) (at, c.count('total_paid')),
    ];
    final done = [
      for (final m in moves)
        if (ApiCreator.moveStatus(m.str('status')) == MoveStatus.done) m,
    ];
    DateTime moved(Json m) =>
        m.time('completed_at') ?? m.time('created_at') ?? DateTime(2000);
    int thisMonth(String direction) => done
        .where(
          (m) =>
              m.str('direction') == direction &&
              !moved(m).isBefore(_months(1).single),
        )
        .fold(0, (a, m) => a + m.count('amount'));

    final earnHeld = earn.fold(
      0,
      (a, c) => a + (c.child('money')?.count('held') ?? 0),
    );
    final open = {
      for (final f in funds)
        if (f.str('status') != 'cancelled') f.str('application_id'),
    };
    final waiting = [
      for (final a in applied)
        if (a.str('status') == 'ACCEPTED' && !open.contains(a.str('id'))) a,
      for (final f in funds)
        if (f.str('status') == 'initiated') f,
    ];
    final kyc = _kycOf(checks);
    final noBadge = [
      for (final u in creators)
        if (kyc[u.str('user_id')] == Kyc.approved &&
            !u.flag('trusted_verified'))
          Fees.now.creatorBadge,
      for (final u in brands)
        if (kyc[u.str('user_id')] == Kyc.approved &&
            !u.flag('trusted_verified'))
          Fees.now.brandBadge,
    ];
    return PlatformNumbers(
      creators: t.count('creators_count'),
      verifiedCreators: creators.where((u) => u.flag('verified')).length,
      brands: t.count('brands_count'),
      payingBrands: brands.where((u) => u.count('total_spent') > 0).length,
      faces: [
        for (final u in [...creators, ...brands])
          if (u.text('avatar_url') ?? u.text('logo_url') case final p?)
            api.link(p),
      ].take(2).toList(),
      joined: _byMonth([
        for (final u in [...creators, ...brands])
          if (u.time('created_at') case final at?) (at, 1),
      ], 6),
      payments: (
        done: t.count('payments_completed_count'),
        pending: t.count('payments_pending_count'),
        failed: t.count('payments_failed_count'),
      ),
      toCheck: t.count('pending_deliverables'),
      accepted: t.count('application_success_rate'),
      openCampaigns:
          t.count('active_campaigns') +
          earn.where((c) => c.str('stage') == 'open').length,
      held: t.count('escrow_held'),
      heldEarn: earnHeld,
      paidOut: done
          .where((m) => m.str('direction') == 'outbound')
          .fold(0, (a, m) => a + m.count('amount')),
      spent: spent.fold(0, (a, x) => a + x.$2),
      earned: _byMonth(amounts, 6),
      heldAt: [
        for (final m in _months(6))
          (
            _month(m),
            paid
                .where((f) {
                  final end = DateTime(m.year, m.month + 1);
                  final out = f.time('released_at');
                  return funded(f).isBefore(end) &&
                      f.str('status') != 'refunded' &&
                      (out == null || !out.isBefore(end));
                })
                .fold(0, (a, f) => a + f.count('amount_total')),
          ),
      ],
      moved: _byMonth([for (final m in done) (moved(m), m.count('amount'))], 6),
      movedIn: thisMonth('inbound'),
      movedOut: thisMonth('outbound'),
      earnings: {
        'This month': period(_byWeek(amounts), _months(1).single),
        '6 months': period(_byMonth(amounts, 6), _months(6).first),
        'All time': period(_byMonth(amounts, age.clamp(1, 12)), first),
      },
      funded: {
        '6 months': _byMonth(spent, 6),
        '3 months': _byMonth(spent, 3),
        'This month': _byWeek(spent),
      },
      fundingFees: t.count('escrow_brand_fees_collected'),
      platformFees: t.count('escrow_creator_fees_collected'),
      pendingFees: t.count('escrow_creator_fees_pending'),
      notFunded: (
        waiting.length,
        waiting.fold(
          0,
          (a, x) =>
              a +
              Fees.share(
                x.count('amount_total', x.count('price_bid')),
                Fees.now.brandPercent,
              ),
        ),
      ),
      noBadge: (noBadge.length, noBadge.fold(0, (a, b) => a + b)),
      latest: [for (final (_, x) in income.take(4)) x],
      verified: kyc.values.where((k) => k == Kyc.approved).length,
      rejected: kyc.values.where((k) => k == Kyc.declined).length,
      categories: _parts([
        for (final u in creators) ...u.strings('categories'),
      ]),
      industries: _parts([for (final u in brands) u.str('industry')]),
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
    final users = _photos();
    await Future.wait([now, month, users]);
    final r = await now, people = await users;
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
            _photo(people, u.str('user_id')),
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
