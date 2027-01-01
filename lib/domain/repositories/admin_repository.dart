import '../models/admin.dart';
import '../models/admin_numbers.dart';
import '../models/admin_page.dart';
import '../models/brand.dart';

/// What the Krietas team can read and decide.
abstract interface class AdminRepository {
  /// Long lists come a page at a time, searched by the API.
  Future<AdminPage<AdminUser>> users([AdminSearch search = everything]);

  /// What creators make, to pick from.
  Future<List<String>> topics();

  /// One account with its money and social accounts.
  Future<AdminUser?> user(String id);
  Future<List<LogEntry>> userLog(AdminUser user);
  Future<void> saveSocialUsername(
    String userId,
    String accountId,
    String username,
  );
  Future<void> syncSocial(String userId, String accountId);
  Future<void> disconnectSocial(String userId, String accountId);
  Future<void> saveUser(AdminUser user);
  Future<void> deleteUser(String id);
  Future<AdminPage<IdentityCheck>> checks([AdminSearch search = everything]);

  /// The newest check of this person.
  Future<IdentityCheck?> oneCheck(String userId);
  Future<void> decideCheck(
    IdentityCheck check, {
    required bool approve,
    String reason = '',
  });
  Future<void> deleteCheck(IdentityCheck check);
  Future<AdminPage<AnyCampaign>> campaigns([AdminSearch search = everything]);
  Future<BrandCampaign?> oneCampaign(String id);
  Future<void> decideCampaign(BrandCampaign campaign, CampaignStage stage);
  Future<AdminPage<AdminApplication>> applications([
    AdminSearch search = everything,
  ]);
  Future<void> saveApplication(AdminApplication application);
  Future<AdminPage<ProjectFund>> funds([AdminSearch search = everything]);
  Future<ProjectFund?> oneFund(String id);
  Future<void> saveFund(ProjectFund fund);
  Future<AdminPage<PayoutRequest>> payouts([AdminSearch search = everything]);
  Future<PayoutRequest?> onePayout(String id);

  /// Sends the money with Snippe, or rejects it with a reason.
  Future<void> savePayout(PayoutRequest payout, {String reason = ''});

  /// The team paid outside of Snippe.
  Future<void> markPaid(PayoutRequest payout, String reference, String note);
  Future<AdminPage<PlatformMove>> moves([AdminSearch search = everything]);
  Future<PlatformMove?> oneMove(String id);
  Future<void> deleteMove(String id);
  Future<AdminPage<Report>> reports([AdminSearch search = everything]);
  Future<Report?> oneReport(String id);
  Future<void> saveReport(Report report);
  Future<List<ContactNote>> contactNotes();
  Future<void> saveContactNote(ContactNote note);
  Future<List<Lead>> leads();
  Future<void> saveLead(Lead lead);

  /// Emails the business.
  Future<void> contactLead(Lead lead);

  /// Lets Growth write the email again.
  Future<void> draftLead(Lead lead);
  Future<void> readLeadAgain(Lead lead);
  Future<void> findBusiness(String website, String country, String category);
  Future<List<MailThread>> mail();
  Future<void> saveMail(MailThread thread);

  Future<MailBox> mailBox();
  Future<void> setAutoMail(bool on);
  Future<void> cancelMailTask(String id);
  Future<List<MailTarget>> mailTargets(String search);

  /// Without a [message], the agent writes a draft from the [brief].
  /// [draft] is the saved draft that goes out with this.
  Future<void> writeMail(
    MailTarget to, {
    String? draft,
    String subject = '',
    String message = '',
    String brief = '',
  });

  // Figures
  Future<AdminWaiting> waiting();
  Future<PlatformNumbers> numbers();
  Future<ReferralNumbers> referralNumbers();
  Future<void> decideReward(
    HeldReward reward, {
    required bool approve,
    required String reason,
  });
  Future<SourceNumbers> sources(int days);
  Future<SocialNumbers> socialNumbers();
  Future<List<LogEntry>> activityLog();
  Future<List<ServiceUse>> budgets();

  // FRIDAY and the agents
  Future<Assistant> assistant();
  Future<String> ask(String question, {String? before});
  Future<AiReport> aiReport(String id);
  Future<void> newAiReport();
  Future<void> reviewAiReport(String id);
  Future<void> sendAiReport(String id);
  Future<List<Learned>> knowledge();
  Future<void> useKnowledge(Learned item, bool on, String reason);

  /// [id] is a routine, "agents" for all or "tools".
  Future<void> turnAgent(String id, bool on);
  Future<void> retryAgent(String agent);

  /// Switches are bool, everything typed is String.
  Future<Map<String, Object>> platform();

  /// [code] comes from the authenticator app.
  Future<void> savePlatform(Map<String, Object> changes, {String code = ''});

  /// Saves keys by their field name. An empty value removes the key.
  Future<void> saveKeys(Map<String, String> keys, {String code = ''});

  /// Throws when the service does not answer.
  Future<void> testService(String name);
  Future<void> testPayment(String phone, int amount);
  Future<void> inviteAdmin(String email, String role);
  Future<void> cancelAdminInvite(String email);
}
