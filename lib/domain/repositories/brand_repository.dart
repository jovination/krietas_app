import '../models/brand.dart';
import '../models/models.dart';

abstract interface class BrandRepository {
  Future<BrandHomeData> brandHome();
  Future<List<BrandCampaign>> brandCampaigns();
  Future<BrandCampaign?> brandCampaign(String id);
  Future<List<Proposal>> proposals(String campaignId);
  Future<Proposal?> proposal(String campaignId, String creatorId);

  /// Adds the campaign or replaces the one with the same id.
  Future<void> saveCampaign(BrandCampaign campaign);
  Future<void> setProposal(Proposal proposal, ProposalStage stage);
  Future<void> fund(Proposal proposal);
  Future<List<Delivery>> deliveries();
  Future<Delivery?> delivery(String id);
  Future<void> askRevision(
    Delivery delivery,
    String note, {
    List<String> topics = const [],
    String? photo,
  });
  Future<void> release(Delivery delivery);
  Future<void> rate(Delivery delivery, int stars, String review);
  Future<List<Hired>> hired();
  Future<List<Person>> creators();
  Set<Platform> creatorPlatforms(String personId);
  Future<BrandWallet> brandWallet();
  Future<void> setBrandNumber(String network, String phone);
  Future<Business> business();
  Future<void> saveBusiness(Business business);
}
