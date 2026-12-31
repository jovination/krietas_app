import '../models/earn.dart';
import '../models/models.dart';
import '../use_cases/fees.dart';

/// Create and earn, shared by creators, brands and the Krietas team.
abstract interface class EarnRepository {
  Future<List<EarnCampaign>> earnCampaigns();
  Future<EarnCampaign?> earnCampaign(String id);

  /// Returns the id, which a new campaign gets when it is saved.
  Future<String> saveEarn(EarnCampaign campaign);

  /// What the views of a campaign cost, with the fees.
  Future<FundingTotal> earnCost(EarnCampaign campaign);

  /// Removes a draft that was not paid for.
  Future<void> deleteEarn(String id);

  /// How many creators can join with these rules.
  Future<int> earnMatches(EarnWho who, int followers, List<String> makes);
  Future<void> setEarnStage(String id, EarnStage stage, {String note = ''});

  Future<List<EarnVideo>> earnVideos({String? campaignId});
  Future<List<EarnVideo>> myEarnVideos();

  /// One video with its views for each day.
  Future<EarnVideo?> earnVideo(String id);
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
  Future<FoundVideo> findVideo(EarnCampaign campaign, String link);

  /// Sends a video for review and returns its id. A video that needed a fix
  /// is replaced.
  Future<String> sendVideo(
    EarnCampaign campaign,
    Platform platform,
    String link,
    FoundVideo found,
  );

  /// Takes back the creator's own video, until it is approved.
  Future<void> removeVideo(String id);
}
