import '../models/earn.dart';
import '../models/models.dart';

/// Create and earn, shared by creators, brands and the Krietas team.
abstract interface class EarnRepository {
  Future<List<EarnCampaign>> earnCampaigns();
  Future<EarnCampaign?> earnCampaign(String id);
  Future<void> saveEarn(EarnCampaign campaign);
  Future<void> setEarnStage(String id, EarnStage stage, {String note = ''});

  Future<List<EarnVideo>> earnVideos({String? campaignId});
  Future<List<EarnVideo>> myEarnVideos();
  Future<void> approveVideo(String id);
  Future<void> askVideoFix(
    String id,
    String note, {
    List<String> topics = const [],
    String? file,
  });
  Future<void> rejectVideo(
    String id,
    String note, {
    List<String> topics = const [],
    String? file,
  });

  /// Looks up the numbers behind a link.
  Future<FoundVideo> findVideo(Platform platform, String link);

  /// Sends a video for review and returns its id. A video that needed a fix
  /// is replaced.
  Future<String> sendVideo(
    EarnCampaign campaign,
    Platform platform,
    String link,
    FoundVideo found,
  );
}
