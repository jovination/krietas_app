import '../../domain/models/admin.dart';
import '../../domain/models/admin_numbers.dart';
import '../../domain/models/admin_page.dart';
import '../../domain/models/brand.dart';
import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/repositories/repositories.dart' show ApiException;
import '../services/sample_admin.dart';
import '../services/sample_admin_numbers.dart';
import 'attachment_records.dart';
import 'sample_earn_repository.dart';
import 'sample_store.dart';

mixin SampleAdminRepository on SampleStore, SampleEarnRepository
    implements AdminRepository {
  List<AdminUser> _users = SampleAdmin.users;
  List<IdentityCheck> _checks = SampleAdmin.checks;
  List<BrandCampaign> _all = SampleAdmin.campaigns;
  List<AdminApplication> _applications = SampleAdmin.applications;
  List<ProjectFund> _funds = SampleAdmin.funds;
  List<PayoutRequest> _payouts = SampleAdmin.payouts;
  List<PlatformMove> _moves = SampleAdmin.moves;
  List<Report> _reports = SampleAdmin.reports;
  List<ContactNote> _notes = SampleAdmin.notes;
  List<Lead> _leads = SampleAdmin.leads;
  List<MailThread> _mail = SampleAdmin.mail;
  Map<String, Object> _platform = SampleAdmin.platform;

  @override
  RecordMap attachmentRecords() => {
    ...super.attachmentRecords(),
    'checks': _checks
        .map(encodeIdentityCheck)
        .where(
          (row) => keepOwner('checks', row['userId'], containsDeviceFile(row)),
        )
        .toList(),
  };

  @override
  void restoreAttachments(RecordMap state) {
    super.restoreAttachments(state);
    for (final check in records(state, 'checks').map(decodeIdentityCheck)) {
      _checks = _put(_checks, check, (x) => x.userId == check.userId);
      _setKyc(check.userId, check.kyc);
    }
  }

  Set<Platform> publicPlatforms(String id) => {
    for (final user in _users.where((u) => !u.brand && u.id == id))
      for (final account in user.socials) account.platform,
  };

  String? completedGigs(String id) =>
      _users.where((u) => !u.brand && u.id == id).firstOrNull?.count;

  Counts adminCounts(int chats, int notices) => Counts(
    chats: chats,
    notices: notices,
    work: _checks.where((c) => c.kyc == Kyc.review).length,
    toFix: _all.where((c) => c.stage == CampaignStage.review).length,
    payouts: _payouts.where((p) => p.status == MoveStatus.pending).length,
    reports: _reports.where((r) => r.stage == ReportStage.open).length,
  );

  /// Replaces the items that match, or adds the new one first.
  List<T> _put<T>(List<T> list, T item, bool Function(T) same) => list.any(same)
      ? [for (final x in list) same(x) ? item : x]
      : [item, ...list];

  @override
  Future<AdminPage<AdminUser>> users([AdminSearch search = everything]) =>
      after(() => AdminPage.whole(_users));
  @override
  Future<void> saveUser(AdminUser user) => _editUser(
    user.id,
    (stored) => stored.copyWith(
      name: user.name,
      username: user.username,
      bio: user.bio,
      suspended: user.suspended,
      badge: user.badge,
      featured: user.featured,
      kyc: user.kyc,
    ),
  );

  Future<void> _editUser(String id, AdminUser Function(AdminUser) edit) =>
      change(() {
        final index = _users.indexWhere((u) => u.id == id);
        if (index < 0) throw const ApiException('This account is gone.');
        _users = [..._users]..[index] = edit(_users[index]);
      });
  @override
  Future<void> deleteUser(String id) =>
      change(() => _users = _users.where((x) => x.id != id).toList());

  @override
  Future<AdminPage<IdentityCheck>> checks([AdminSearch search = everything]) =>
      after(() => AdminPage.whole(_checks));
  @override
  Future<IdentityCheck?> oneCheck(String id) =>
      after(() => _checks.where((x) => x.userId == id).firstOrNull);
  @override
  Future<void> decideCheck(
    IdentityCheck check, {
    required bool approve,
    String reason = '',
  }) => change(() {
    final kyc = approve ? Kyc.approved : Kyc.declined;
    _checks = _put(
      _checks,
      check.decided(kyc, reason: approve ? '' : reason.trim()),
      (x) => x.userId == check.userId,
    );
    _setKyc(check.userId, kyc);
  });
  @override
  Future<void> deleteCheck(IdentityCheck check) => change(() {
    _checks = _checks.where((x) => x.userId != check.userId).toList();
    _setKyc(check.userId, Kyc.none);
  });

  IdentityCheck? verificationFor(String id) =>
      _checks.where((c) => c.userId == id).firstOrNull;

  void resubmitBusiness(Person owner, Business business) {
    final check = IdentityCheck(
      userId: owner.id,
      name: business.name,
      brand: true,
      photo: owner.photo,
      number: business.tin.length >= 4
          ? 'TIN ···${business.tin.substring(business.tin.length - 4)}'
          : 'TIN',
      day: 'Today',
      when: 'just now',
      files: [
        if (business.tinFile != null) ('TIN certificate', business.tinFile!),
        if (business.nidaFile != null) ('NIDA document', business.nidaFile!),
        if (business.brelaFile != null)
          ('BRELA certificate', business.brelaFile!),
      ],
      identity: [
        ('Legal business name', business.name),
        ('TIN', business.tin),
        ('NIDA number', business.nida),
      ],
      contact: [('Email', business.email), ('Phone', business.phone)],
    );
    _checks = _put(_checks, check, (c) => c.userId == owner.id);
    _setKyc(owner.id, Kyc.review);
  }

  void resubmitCreator(
    Person person,
    Account account,
    Iterable<SocialAccount> socials,
  ) {
    final check = IdentityCheck(
      userId: person.id,
      name: person.name,
      photo: person.photo,
      number: account.nida.length >= 4
          ? 'NIDA ···${account.nida.substring(account.nida.length - 4)}'
          : 'NIDA',
      day: 'Today',
      when: 'just now',
      files: [
        if (account.document != null) ('NIDA document', account.document!),
      ],
      identity: [
        ('Legal name', account.legalName),
        ('NIDA number', account.nida),
      ],
      contact: [('Email', account.email), ('Phone', account.phone)],
      socials: [
        for (final s in socials)
          if (s.connected) (s.platform.label, s.handle!),
      ],
    );
    _checks = _put(_checks, check, (c) => c.userId == person.id);
    _setKyc(person.id, Kyc.review);
  }

  void _setKyc(String id, Kyc kyc) =>
      _users = [for (final u in _users) u.id == id ? u.copyWith(kyc: kyc) : u];

  void applyOwnedDecision(BrandCampaign campaign);
  void syncBrandCampaign(BrandCampaign campaign) {
    if (campaign.stage == CampaignStage.draft) {
      _all = _all.where((c) => c.id != campaign.id).toList();
    } else {
      _all = _put(_all, campaign, (c) => c.id == campaign.id);
    }
  }

  @override
  Future<AdminPage<AnyCampaign>> campaigns([AdminSearch search = everything]) =>
      after(
        () => AdminPage.whole([
          for (final c in _all) (hire: c, earn: null),
          for (final c in earnAll)
            // A brand's draft is its own business.
            if (c.stage != EarnStage.draft || c.byKrietas)
              (hire: null, earn: c),
        ]),
      );
  @override
  Future<BrandCampaign?> oneCampaign(String id) =>
      after(() => _all.where((x) => x.id == id).firstOrNull);
  @override
  Future<void> decideCampaign(BrandCampaign campaign, CampaignStage stage) =>
      change(() {
        final updated = campaign.copyWith(stage: stage);
        syncBrandCampaign(updated);
        applyOwnedDecision(updated);
      });

  @override
  Future<AdminPage<AdminApplication>> applications([
    AdminSearch search = everything,
  ]) => after(() => AdminPage.whole(_applications));
  @override
  Future<void> saveApplication(AdminApplication application) => change(
    () => _applications = _put(
      _applications,
      application,
      (x) =>
          x.userId == application.userId &&
          x.campaignId == application.campaignId,
    ),
  );

  @override
  Future<AdminPage<ProjectFund>> funds([AdminSearch search = everything]) =>
      after(() => AdminPage.whole(_funds));
  @override
  Future<ProjectFund?> oneFund(String id) =>
      after(() => _funds.where((x) => x.id == id).firstOrNull);
  @override
  Future<void> saveFund(ProjectFund fund) => change(() {
    final now = _funds.where((x) => x.id == fund.id).firstOrNull;
    if (fund.stage == FundStage.released) {
      if (now == null || !now.canRelease) {
        throw StateError('This project cannot be released.');
      }
      if (now.stage == FundStage.disputed && fund.decision.trim().length < 3) {
        throw StateError('A disputed project needs a decision first.');
      }
    }
    _funds = _put(_funds, fund, (x) => x.id == fund.id);
  });

  @override
  Future<AdminPage<PayoutRequest>> payouts([AdminSearch search = everything]) =>
      after(() => AdminPage.whole(_payouts));
  @override
  Future<PayoutRequest?> onePayout(String id) =>
      after(() => _payouts.where((x) => x.id == id).firstOrNull);
  @override
  Future<void> savePayout(PayoutRequest payout, {String reason = ''}) =>
      change(() => _payouts = _put(_payouts, payout, (x) => x.id == payout.id));
  @override
  Future<void> markPaid(PayoutRequest payout, String reference, String note) =>
      savePayout(payout.at(MoveStatus.done));

  @override
  Future<AdminPage<PlatformMove>> moves([AdminSearch search = everything]) =>
      after(() => AdminPage.whole(_moves));
  @override
  Future<PlatformMove?> oneMove(String id) =>
      after(() => _moves.where((x) => x.id == id).firstOrNull);
  @override
  Future<void> deleteMove(String id) =>
      change(() => _moves = _moves.where((x) => x.id != id).toList());

  @override
  Future<AdminPage<Report>> reports([AdminSearch search = everything]) =>
      after(() => AdminPage.whole(_reports));
  @override
  Future<Report?> oneReport(String id) =>
      after(() => _reports.where((x) => x.id == id).firstOrNull);
  @override
  Future<void> saveReport(Report report) => change(() {
    final current = _reports.where((r) => r.id == report.id).firstOrNull;
    if (current == null ||
        current.stage == ReportStage.resolved ||
        current.stage == ReportStage.dismissed) {
      return;
    }
    _reports = _put(_reports, report, (x) => x.id == report.id);
  });

  @override
  Future<List<ContactNote>> contactNotes() => after(() => _notes);
  @override
  Future<void> saveContactNote(ContactNote note) =>
      change(() => _notes = _put(_notes, note, (x) => x.email == note.email));

  @override
  Future<List<Lead>> leads() => after(() => _leads);
  @override
  Future<void> saveLead(Lead lead) =>
      change(() => _leads = _put(_leads, lead, (x) => x.id == lead.id));

  @override
  Future<List<MailThread>> mail() => after(() => _mail);
  @override
  Future<void> saveMail(MailThread thread) =>
      change(() => _mail = _put(_mail, thread, (x) => x.id == thread.id));

  @override
  Future<AdminUser?> user(String id) =>
      after(() => _users.where((u) => u.id == id).firstOrNull);

  @override
  Future<List<LogEntry>> userLog(AdminUser user) => after(
    () => [
      const LogEntry('Signed in', 'Today, 08:51', LogKind.security),
      LogEntry(
        user.brand ? 'Funded a project' : 'Sent work',
        '27 Dec, 14:02',
        user.brand ? LogKind.money : LogKind.campaigns,
      ),
      LogEntry(
        'Sent identity details',
        '16 Dec, 10:40',
        LogKind.security,
        route: '/a/reviews/${user.id}',
      ),
    ],
  );

  @override
  Future<void> syncSocial(String userId, String accountId) => change(() {});

  @override
  Future<void> saveSocialUsername(
    String userId,
    String accountId,
    String username,
  ) => _editUser(userId, (u) {
    final accounts = [...u.socials];
    final index = accounts.indexWhere((a) => a.id == accountId);
    if (index < 0) {
      throw const ApiException('This account is not connected any more.');
    }
    accounts[index] = accounts[index].renamed(username);
    return u.copyWith(socials: accounts);
  });

  @override
  Future<void> disconnectSocial(String userId, String accountId) => _editUser(
    userId,
    (u) =>
        u.copyWith(socials: u.socials.where((a) => a.id != accountId).toList()),
  );

  @override
  Future<void> contactLead(Lead lead) => saveLead(
    lead.stage == LeadStage.toContact
        ? lead.copyWith(stage: LeadStage.emailed)
        : lead,
  );
  @override
  Future<void> draftLead(Lead lead) => change(() {});
  @override
  Future<void> readLeadAgain(Lead lead) => change(() {});
  @override
  Future<void> findBusiness(String website, String country, String category) =>
      change(() {});

  var _mailTasks = SampleNumbers.mailTasks;
  @override
  Future<MailBox> mailBox() => after(
    () => MailBox(
      auto: _platform['simpleMail'] == true,
      sent: SampleNumbers.mailSent,
      tasks: _mailTasks,
    ),
  );
  @override
  Future<void> setAutoMail(bool on) => savePlatform({'simpleMail': on});
  @override
  Future<void> cancelMailTask(String id) =>
      change(() => _mailTasks = _mailTasks.where((t) => t.id != id).toList());
  @override
  Future<List<MailTarget>> mailTargets(String search) =>
      after(() => SampleNumbers.targets);
  @override
  Future<void> writeMail(
    MailTarget to, {
    String? draft,
    String subject = '',
    String message = '',
    String brief = '',
  }) => change(() {});

  @override
  Future<List<String>> topics() => after(
    () => {
      for (final u in _users)
        if (!u.brand && !u.suspended) ...u.topics,
    }.toList()..sort(),
  );

  @override
  Future<AdminWaiting> waiting() => after(() {
    final checks = _checks.where((c) => c.kyc == Kyc.review);
    final funds = _funds.where((f) => f.stage == FundStage.waiting);
    final payouts = _payouts.where((p) => p.status == MoveStatus.pending);
    return AdminWaiting(
      checks: checks.length,
      checkFaces: [for (final c in checks.take(2)) c.photo],
      campaigns: _all.where((c) => c.stage == CampaignStage.review).length,
      earnCampaigns: earnAll.where((c) => c.stage == EarnStage.review).length,
      earnVideos: earnForKrietas,
      funds: funds.length,
      fundsAmount: funds.fold(0, (a, f) => a + f.amount),
      payouts: payouts.length,
      payoutsAmount: payouts.fold(0, (a, p) => a + p.amount),
      reports: _reports.where((r) => r.stage == ReportStage.open).length,
    );
  });

  @override
  Future<PlatformNumbers> numbers() => after(() => SampleNumbers.platform);

  var _held = SampleNumbers.referrals.held;
  @override
  Future<ReferralNumbers> referralNumbers() => after(() {
    final r = SampleNumbers.referrals;
    return ReferralNumbers(
      earned: r.earned,
      budget: r.budget,
      visits: r.visits,
      joined: r.joined,
      verified: r.verified,
      badges: r.badges,
      trends: r.trends,
      places: r.places,
      top: r.top,
      held: _held,
    );
  });
  @override
  Future<void> decideReward(
    HeldReward reward, {
    required bool approve,
    required String reason,
  }) => change(() => _held = _held.where((r) => r.id != reward.id).toList());

  @override
  Future<SourceNumbers> sources(int days) =>
      after(() => SampleNumbers.sources(days));
  @override
  Future<SocialNumbers> socialNumbers() => after(() => SampleNumbers.social);
  @override
  Future<List<LogEntry>> activityLog() => after(() => SampleNumbers.log);
  @override
  Future<List<ServiceUse>> budgets() => after(() => SampleNumbers.budgets);

  var _aiReports = SampleNumbers.reports;
  var _knowledge = SampleNumbers.knowledge;

  @override
  Future<Assistant> assistant() => after(
    () => Assistant(
      on: _platform['agents'] == true,
      tools: _platform['tools'] == true,
      routines: [
        for (final (name, next) in SampleNumbers.routines)
          Routine(name, name, next, _platform[name] == true),
      ],
      runs: SampleNumbers.runs,
      calls: 214,
      cost: .41,
      tokens: 412000,
      emailsLeft: '61 of 100',
      growth: SampleNumbers.growth,
      reports: _aiReports,
    ),
  );
  @override
  Future<String> ask(String question, {String? before}) =>
      after(() => 'I’m working on it. The answer shows here.');
  @override
  Future<AiReport> aiReport(String id) =>
      after(() => _aiReports.firstWhere((r) => r.id == id));
  @override
  Future<void> newAiReport() => change(() {});
  @override
  Future<void> reviewAiReport(String id) => change(
    () => _aiReports = [
      for (final r in _aiReports)
        r.id == id
            ? AiReport(
                id: r.id,
                title: r.title,
                when: r.when,
                summary: r.summary,
                points: r.points,
                reviewed: true,
              )
            : r,
    ],
  );
  @override
  Future<void> sendAiReport(String id) => after(() {});
  @override
  Future<List<Learned>> knowledge() => after(() => _knowledge);
  @override
  Future<void> useKnowledge(Learned item, bool on, String reason) => change(
    () => _knowledge = [
      for (final k in _knowledge)
        k.id == item.id
            ? Learned(
                id: k.id,
                text: k.text,
                who: k.who,
                level: k.level,
                proof: k.proof,
                source: k.source,
                used: on,
              )
            : k,
    ],
  );
  @override
  Future<void> turnAgent(String id, bool on) => savePlatform({id: on});
  @override
  Future<void> retryAgent(String agent) => after(() {});

  @override
  Future<Map<String, Object>> platform() => after(() => _platform);
  @override
  Future<void> savePlatform(Map<String, Object> changes, {String code = ''}) =>
      change(() => _platform = {..._platform, ...changes});
  @override
  Future<void> saveKeys(Map<String, String> keys, {String code = ''}) =>
      after(() {});
  @override
  Future<void> testService(String name) => after(() {});
  @override
  Future<void> testPayment(String phone, int amount) => after(() {});

  List<String> get _invited => '${_platform['invited'] ?? ''}'
      .split('\n')
      .where((x) => x.contains(','))
      .toList();
  @override
  Future<void> inviteAdmin(String email, String role) => savePlatform({
    'invited': [
      '$email,$role,7',
      ..._invited.where((x) => !x.startsWith('$email,')),
    ].join('\n'),
  });
  @override
  Future<void> cancelAdminInvite(String email) => savePlatform({
    'invited': _invited.where((x) => !x.startsWith('$email,')).join('\n'),
  });
}
