import '../use_cases/fees.dart';
import 'models.dart';

enum CampaignStage { draft, review, changes, open, progress, closed }

/// A campaign as the brand that posted it sees it.
class BrandCampaign {
  const BrandCampaign({
    required this.id,
    required this.campaign,
    required this.stage,
    this.places = 1,
    this.applications = 0,
    this.note = '',
    this.daysLeft = 16,
    this.approved = '',
    this.inviting = false,
  });

  final String id, note, approved;
  final Campaign campaign;
  final CampaignStage stage;
  final int places, applications, daysLeft;

  /// Krietas invites matching creators for this campaign.
  final bool inviting;

  BrandCampaign copyWith({
    Campaign? campaign,
    CampaignStage? stage,
    int? places,
    String? note,
    int? daysLeft,
    bool? inviting,
  }) => BrandCampaign(
    id: id,
    campaign: campaign ?? this.campaign,
    stage: stage ?? this.stage,
    places: places ?? this.places,
    applications: applications,
    note: note ?? this.note,
    daysLeft: daysLeft ?? this.daysLeft,
    approved: approved,
    inviting: inviting ?? this.inviting,
  );
}

/// [accepted] waits for project funds, [funded] can start working.
enum ProposalStage { pending, accepted, funded, rejected }

class Proposal {
  const Proposal({
    required this.campaignId,
    required this.creator,
    required this.price,
    required this.short,
    required this.idea,
    this.rating = 4.8,
    this.stage = ProposalStage.pending,
    this.age = 0,
    this.id = '',
    this.fundId = '',
    this.pastWork = const [],
    this.bill,
  });

  /// [fundId] names the money of this project, once the creator was accepted.
  final String id, fundId;
  final List<Work> pastWork;
  final String campaignId, short, idea;
  final Person creator;
  final int price, age;
  final double rating;
  final ProposalStage stage;

  /// What the API charges, fixed on the day the creator was accepted.
  final FundingTotal? bill;
  FundingTotal get cost => bill ?? FundingTotal(price);

  /// The brand said yes. The project funds come after that.
  bool get hired =>
      stage == ProposalStage.accepted || stage == ProposalStage.funded;

  Proposal at(ProposalStage stage) => Proposal(
    campaignId: campaignId,
    creator: creator,
    price: price,
    short: short,
    idea: idea,
    rating: rating,
    age: age,
    stage: stage,
    id: id,
    fundId: fundId,
    pastWork: pastWork,
    bill: bill,
  );
}

/// Work a creator sent to the brand.
class Delivery {
  const Delivery({
    required this.id,
    required this.campaign,
    required this.creator,
    required this.price,
    required this.status,
    required this.when,
    required this.photo,
    this.cover,
    this.files = const [],
    this.version = 1,
    this.note = '',
    this.revisionNote = '',
    this.revisionTopics = const [],
    this.revisionPhoto,
    this.link = 'instagram.com/reel/…',
    this.rated = false,
  });

  final String id, when, photo, note, link, revisionNote;
  final String? cover, revisionPhoto;
  final List<String> revisionTopics, files;
  final Campaign campaign;
  final Person creator;
  final int price, version;
  final JobStatus status;
  final bool rated;

  Delivery copyWith({
    JobStatus? status,
    String? when,
    String? note,
    String? link,
    int? version,
    List<String>? files,
    bool? rated,
    String? revisionNote,
    List<String>? revisionTopics,
    String? revisionPhoto,
  }) => Delivery(
    id: id,
    campaign: campaign,
    creator: creator,
    price: price,
    photo: photo,
    cover: cover,
    version: version ?? this.version,
    files: files ?? this.files,
    note: note ?? this.note,
    link: link ?? this.link,
    status: status ?? this.status,
    when: when ?? this.when,
    rated: rated ?? this.rated,
    revisionNote: revisionNote ?? this.revisionNote,
    revisionTopics: revisionTopics ?? this.revisionTopics,
    revisionPhoto: revisionNote == null ? this.revisionPhoto : revisionPhoto,
  );
}

class Hired {
  const Hired(this.person, this.photo, this.campaigns, this.rating);

  final Person person;
  final String photo;
  final int campaigns;
  final double rating;

  String get times => campaigns == 1 ? '1 campaign' : '$campaigns campaigns';
}

/// What the brand has spent and what Krietas holds for its creators.
class BrandWallet {
  const BrandWallet({
    required this.spent,
    required this.paidOut,
    required this.held,
    required this.payments,
    this.unused = 0,
    this.network = 'M-Pesa',
    this.phone = '+255 612 345 678',
  });

  final int spent, paidOut;

  /// Left over from campaigns that ended, ready to withdraw.
  final int unused;

  /// Campaign title and the amount held for it.
  final List<(String, int)> held;
  final List<BrandPayment> payments;
  final String network, phone;

  int get heldTotal => held.fold(0, (a, h) => a + h.$2);
}

class BrandPayment {
  const BrandPayment({
    required this.id,
    required this.title,
    required this.amount,
    required this.day,
    required this.date,
    required this.reference,
    required this.lines,
    this.photo,
    this.network = 'M-Pesa',
    this.time = '',
    this.status = MoveStatus.done,
  });

  final String id, title, day, date, time, reference, network;
  final int amount;
  final String? photo;
  final MoveStatus status;

  /// What the total is made of.
  final List<(String, int)> lines;
}

class Business {
  const Business({
    this.type = 'Registered company',
    this.name = '',
    this.address = '',
    this.industry = 'Food & Beverage',
    this.email = '',
    this.phone = '',
    this.tin = '',
    this.nida = '',
    this.tinFile,
    this.nidaFile,
    this.brela = '',
    this.brelaFile,
    this.kyc = Kyc.approved,
    this.badge = false,
    this.instagram = '',
    this.tiktok = '',
  });

  final String instagram, tiktok;
  final String type, name, address, industry, email, phone, tin, nida, brela;
  final String? tinFile, nidaFile, brelaFile;
  final Kyc kyc;
  final bool badge;

  Business copyWith({
    String? type,
    String? name,
    String? address,
    String? industry,
    String? email,
    String? phone,
    String? tin,
    String? nida,
    String? Function()? tinFile,
    String? Function()? nidaFile,
    String? brela,
    String? Function()? brelaFile,
    Kyc? kyc,
    String? instagram,
    String? tiktok,
    bool? badge,
  }) => Business(
    type: type ?? this.type,
    name: name ?? this.name,
    address: address ?? this.address,
    industry: industry ?? this.industry,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    tin: tin ?? this.tin,
    nida: nida ?? this.nida,
    tinFile: tinFile == null ? this.tinFile : tinFile(),
    nidaFile: nidaFile == null ? this.nidaFile : nidaFile(),
    brela: brela ?? this.brela,
    brelaFile: brelaFile == null ? this.brelaFile : brelaFile(),
    kyc: kyc ?? this.kyc,
    badge: badge ?? this.badge,
    instagram: instagram ?? this.instagram,
    tiktok: tiktok ?? this.tiktok,
  );
}

class BrandHomeData {
  const BrandHomeData({
    required this.creators,
    required this.next,
    required this.campaigns,
  });

  final List<Person> creators;
  final List<NextStep> next;
  final List<BrandCampaign> campaigns;
}
