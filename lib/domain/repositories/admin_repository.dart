import '../models/admin.dart';
import '../models/brand.dart';

/// What the Krietas team can read and decide.
abstract interface class AdminRepository {
  Future<List<AdminUser>> users();
  Future<void> saveUser(AdminUser user);
  Future<void> deleteUser(String id);
  Future<List<IdentityCheck>> checks();
  Future<void> decideCheck(
    IdentityCheck check, {
    required bool approve,
    String reason = '',
  });
  Future<void> deleteCheck(IdentityCheck check);
  Future<List<BrandCampaign>> allCampaigns();
  Future<void> decideCampaign(BrandCampaign campaign, CampaignStage stage);
  Future<List<AdminApplication>> applications();
  Future<void> saveApplication(AdminApplication application);
  Future<List<ProjectFund>> funds();
  Future<void> saveFund(ProjectFund fund);
  Future<List<PayoutRequest>> payouts();
  Future<void> savePayout(PayoutRequest payout);
  Future<List<PlatformMove>> moves();
  Future<void> deleteMove(String id);
  Future<List<Report>> reports();
  Future<void> saveReport(Report report);
  Future<List<ContactNote>> contactNotes();
  Future<void> saveContactNote(ContactNote note);
  Future<List<Lead>> leads();
  Future<void> saveLead(Lead lead);
  Future<List<MailThread>> mail();
  Future<void> saveMail(MailThread thread);

  /// Switches are bool, everything typed is String.
  Future<Map<String, Object>> platform();
  Future<void> savePlatform(Map<String, Object> changes);
}
