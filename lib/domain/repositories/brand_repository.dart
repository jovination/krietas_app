import '../models/brand.dart';
import '../models/models.dart';
import '../use_cases/find_creators.dart';

/// Who Krietas may invite for a campaign. A limit of 0 means nobody.
typedef InvitePlan = ({int limit, String location, String language});

abstract interface class BrandRepository {
  Future<BrandHomeData> brandHome();
  Future<List<BrandCampaign>> brandCampaigns();
  Future<BrandCampaign?> brandCampaign(String id);
  Future<List<Proposal>> proposals(String campaignId);
  Future<Proposal?> proposal(String campaignId, String creatorId);

  /// Adds the campaign or replaces the one with the same id.
  /// Returns the id, which a new campaign gets when it is saved.
  Future<String> saveCampaign(BrandCampaign campaign);

  /// Removes a draft for good. Anything that was posted can only be closed.
  Future<void> deleteCampaign(String id);
  Future<InvitePlan> invitePlan(BrandCampaign campaign);
  Future<void> saveInvitePlan(BrandCampaign campaign, InvitePlan plan);

  /// Sends the campaign to a creator in their chat.
  Future<void> invite(Person creator, BrandCampaign campaign);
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

  /// How many days ago each proposal came in. Null when it is not known.
  Future<List<int>?> proposalAges();

  /// Creators this brand can hire, a page at a time. [after] is the end of the
  /// page before.
  Future<CreatorPage> creators([CreatorSearch search, String? after]);
  Future<BrandWallet> brandWallet();
  Future<void> setBrandNumber(
    String network,
    String phone, {
    String twoStep = '',
  });
  Future<Business> business();
  Future<void> saveBusiness(Business business);
}
