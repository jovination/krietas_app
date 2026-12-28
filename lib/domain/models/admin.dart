import 'brand.dart';
import 'models.dart';

/// An account as the Krietas team sees it.
class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.photo,
    this.brand = false,
    this.city = 'Dar es Salaam',
    this.kyc = Kyc.approved,
    this.suspended = false,
    this.badge = false,
    this.featured = false,
    this.earned = '',
    this.balance = '',
    this.count = '0',
    this.rate = '–',
    this.followers = 0,
    this.er = 0,
    this.bio = '',
    this.socials = const [],
  });

  final String id, name, photo, city, earned, balance, count, rate, bio;
  final bool brand, suspended, badge, featured;
  final Kyc kyc;
  final int followers;
  final double er;
  final List<(Platform, String)> socials;

  AdminUser copyWith({
    String? name,
    String? bio,
    bool? suspended,
    bool? badge,
    bool? featured,
    Kyc? kyc,
    int? followers,
    List<(Platform, String)>? socials,
  }) => AdminUser(
    id: id,
    name: name ?? this.name,
    photo: photo,
    brand: brand,
    city: city,
    kyc: kyc ?? this.kyc,
    suspended: suspended ?? this.suspended,
    badge: badge ?? this.badge,
    featured: featured ?? this.featured,
    earned: earned,
    balance: balance,
    count: count,
    rate: rate,
    followers: followers ?? this.followers,
    er: er,
    bio: bio ?? this.bio,
    socials: socials ?? this.socials,
  );
}

/// Identity or business details waiting for a decision.
class IdentityCheck {
  const IdentityCheck({
    required this.userId,
    required this.name,
    required this.photo,
    required this.number,
    required this.day,
    required this.when,
    required this.files,
    required this.identity,
    required this.contact,
    this.socials = const [],
    this.brand = false,
    this.kyc = Kyc.review,
    this.reviewed = '',
    this.reason = '',
  });

  final String userId, name, photo, number, day, when, reviewed, reason;
  final bool brand;
  final Kyc kyc;
  final List<(String, String)> files, identity, contact, socials;

  IdentityCheck decided(Kyc kyc, {String reason = ''}) => IdentityCheck(
    userId: userId,
    name: name,
    photo: photo,
    number: number,
    day: day,
    when: when,
    files: files,
    identity: identity,
    contact: contact,
    socials: socials,
    brand: brand,
    kyc: kyc,
    reviewed: 'Today',
    reason: reason,
  );
}

class AdminApplication {
  const AdminApplication(
    this.userId,
    this.name,
    this.photo,
    this.campaignId,
    this.campaign,
    this.price,
    this.stage, {
    this.verified = true,
    this.today = false,
  });

  final String userId, name, photo, campaignId, campaign;
  final int price;
  final ProposalStage stage;
  final bool verified, today;

  AdminApplication at(ProposalStage stage) => AdminApplication(
    userId,
    name,
    photo,
    campaignId,
    campaign,
    price,
    stage,
    verified: verified,
    today: today,
  );
}

enum FundStage { waiting, progress, disputed, released }

/// Money Krietas holds between a brand and a creator.
class ProjectFund {
  const ProjectFund({
    required this.id,
    required this.title,
    required this.photo,
    required this.brand,
    required this.brandPhoto,
    required this.creator,
    required this.creatorPhoto,
    required this.amount,
    required this.stage,
    required this.funded,
    this.submitted = '',
    this.work = JobStatus.accepted,
    this.decision = '',
  });

  final String id, title, photo, brand, brandPhoto, creator, creatorPhoto;
  final String funded, submitted;

  /// Why a disputed project was released.
  final String decision;
  final int amount;
  final FundStage stage;
  final JobStatus work;

  /// Only finished or disputed work can be paid, and only once.
  bool get canRelease =>
      stage == FundStage.waiting || stage == FundStage.disputed;

  ProjectFund at(FundStage stage, {String? decision}) => ProjectFund(
    id: id,
    title: title,
    photo: photo,
    brand: brand,
    brandPhoto: brandPhoto,
    creator: creator,
    creatorPhoto: creatorPhoto,
    amount: amount,
    stage: stage,
    funded: funded,
    submitted: submitted,
    work: stage == FundStage.released ? JobStatus.approved : work,
    decision: decision ?? this.decision,
  );
}

class PayoutRequest {
  const PayoutRequest({
    required this.id,
    required this.name,
    required this.photo,
    required this.network,
    required this.phone,
    required this.amount,
    this.left = 0,
    this.day = 'Today',
    this.time = '',
    this.checked = 'Approved 16 Dec',
    this.status = MoveStatus.pending,
  });

  final String id, name, photo, network, phone, day, time, checked;
  final int amount, left;
  final MoveStatus status;

  PayoutRequest at(MoveStatus status) => PayoutRequest(
    id: id,
    name: name,
    photo: photo,
    network: network,
    phone: phone,
    amount: amount,
    left: left,
    day: day,
    time: time,
    checked: checked,
    status: status,
  );
}

enum MoneyType { funding, payout, badge }

class PlatformMove {
  const PlatformMove({
    required this.id,
    required this.name,
    required this.photo,
    required this.type,
    required this.network,
    required this.amount,
    required this.day,
    required this.date,
    this.campaign = '',
    this.phone = '+255 612 345 678',
    this.status = MoveStatus.done,
    this.record = '',
  });

  final String id, name, photo, network, day, date, campaign, phone;

  /// Address of the full record.
  final String record;
  final MoneyType type;
  final int amount;
  final MoveStatus status;

  String get what => switch (type) {
    MoneyType.funding => 'Project funds',
    MoneyType.payout => 'Withdrawal',
    MoneyType.badge => 'Verified badge',
  };
}

enum ReportStage { open, reviewing, resolved, dismissed }

class Report {
  const Report({
    required this.id,
    required this.name,
    required this.photo,
    required this.reason,
    required this.words,
    required this.by,
    required this.day,
    required this.when,
    required this.evidence,
    required this.stage,
    this.userId,
    this.campaignId,
    this.outcome = '',
  });

  final String id, name, photo, reason, words, by, day, when;
  final String? userId, campaignId;
  final String outcome;
  final List<String> evidence;
  final ReportStage stage;

  Report at(ReportStage stage, {required String outcome}) => Report(
    id: id,
    name: name,
    photo: photo,
    reason: reason,
    words: words,
    by: by,
    day: day,
    when: when,
    evidence: evidence,
    stage: stage,
    outcome: outcome,
    userId: userId,
    campaignId: campaignId,
  );
}

enum ContactStage { fresh, progress, resolved, spam }

class ContactNote {
  const ContactNote(
    this.name,
    this.email,
    this.text,
    this.when, [
    this.stage = ContactStage.fresh,
  ]);

  final String name, email, text, when;
  final ContactStage stage;

  ContactNote at(ContactStage stage) =>
      ContactNote(name, email, text, when, stage);
}

enum LeadStage { toContact, emailed, interested, closed }

class Lead {
  const Lead({
    required this.id,
    required this.name,
    required this.about,
    required this.website,
    required this.subject,
    required this.text,
    required this.stage,
  });

  final String id, name, about, website, subject, text;
  final LeadStage stage;

  Lead copyWith({String? text, LeadStage? stage}) => Lead(
    id: id,
    name: name,
    about: about,
    website: website,
    subject: subject,
    text: text ?? this.text,
    stage: stage ?? this.stage,
  );
}

class MailThread {
  const MailThread({
    required this.id,
    required this.name,
    required this.photo,
    required this.subject,
    required this.when,
    required this.text,
    required this.draft,
    this.sent = false,
  });

  final String id, name, photo, subject, when, text, draft;

  /// The team or FRIDAY has written the last message.
  final bool sent;

  MailThread copyWith({String? draft, bool? sent}) => MailThread(
    id: id,
    name: name,
    photo: photo,
    subject: subject,
    when: when,
    text: text,
    draft: draft ?? this.draft,
    sent: sent ?? this.sent,
  );
}
