import 'brand.dart';
import 'models.dart';

/// A provider account shown in Admin. Its follower count is display-only.
class AdminSocialAccount {
  const AdminSocialAccount({
    required this.id,
    required this.platform,
    required this.username,
    required this.followerLabel,
  });

  final String id, username, followerLabel;
  final Platform platform;

  String get summary =>
      username.isEmpty ? followerLabel : '@$username · $followerLabel';

  AdminSocialAccount renamed(String name) => AdminSocialAccount(
    id: id,
    platform: platform,
    username: name,
    followerLabel: followerLabel,
  );
}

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
    this.trust = 0,
    this.topics = const [],
    this.spent = 0,
    this.joined,
    this.bio = '',
    this.socials = const [],
    this.username = '',
    this.email = '',
    this.phone = '',
    this.reports = 0,
    this.lastLogin = '',
  });

  final String id, name, photo, city, earned, balance, count, rate, bio;
  final String username, email, phone, lastLogin;
  final bool brand, suspended, badge, featured;
  final Kyc kyc;
  final int followers, reports;
  final double er;

  /// How sure Krietas is of the numbers, from 0 to 100.
  final int trust;
  final List<AdminSocialAccount> socials;

  /// What a creator makes, or the industry of a brand.
  final List<String> topics;

  /// What a brand has paid for its projects.
  final int spent;
  final DateTime? joined;

  AdminUser copyWith({
    String? name,
    String? username,
    String? bio,
    bool? suspended,
    bool? badge,
    bool? featured,
    Kyc? kyc,
    List<AdminSocialAccount>? socials,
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
    followers: followers,
    er: er,
    trust: trust,
    topics: topics,
    spent: spent,
    joined: joined,
    bio: bio ?? this.bio,
    socials: socials ?? this.socials,
    username: username ?? this.username,
    email: email,
    phone: phone,
    reports: reports,
    lastLogin: lastLogin,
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
    this.id = '',
  });

  final String id, userId, name, photo, number, day, when, reviewed, reason;
  final bool brand;
  final Kyc kyc;
  final List<(String, String)> files, identity, contact, socials;

  IdentityCheck decided(Kyc kyc, {String reason = ''}) => IdentityCheck(
    id: id,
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
    this.id = '',
  });

  final String id, userId, name, photo, campaignId, campaign;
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
    id: id,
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
    this.creatorId = '',
    this.fee,
    this.closed = '',
    this.fundingFee,
    this.checkoutFee,
    this.paid,
  });

  /// What the brand paid on top of the price, and in all. Null counts
  /// today’s fees.
  final int? fundingFee, checkoutFee, paid;

  final String id, title, photo, brand, brandPhoto, creator, creatorPhoto;
  final String funded, submitted, creatorId;

  /// When the money was paid out.
  final String closed;

  /// What Krietas keeps. Null counts today’s fee.
  final int? fee;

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
    creatorId: creatorId,
    fee: fee,
    closed: closed,
    fundingFee: fundingFee,
    checkoutFee: checkoutFee,
    paid: paid,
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
    this.closed = '',
    this.agreed = false,
    this.canDecide = true,
  });

  final String id, name, photo, network, phone, day, time, checked;

  /// When the money was sent.
  final String closed;
  final int amount;

  /// What stays in the balance. Null when it is not known.
  final int? left;
  final MoveStatus status;

  /// Approved by the team, but not paid yet.
  final bool agreed;

  /// False while the payment provider is sending it.
  final bool canDecide;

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
    closed: closed,
    agreed: agreed,
    canDecide: canDecide,
  );
}

enum MoneyType { funding, payout, badge, earn }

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
    this.at,
  });

  final String id, name, photo, network, day, date, campaign, phone;

  /// Address of the full record.
  final String record;
  final DateTime? at;
  final MoneyType type;
  final int amount;
  final MoveStatus status;

  String get what => switch (type) {
    MoneyType.funding => 'Project funds',
    MoneyType.payout => 'Withdrawal',
    MoneyType.badge => 'Verified badge',
    MoneyType.earn => 'Create and earn',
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
    this.id = '',
  ]);

  final String id, name, email, text, when;
  final ContactStage stage;

  ContactNote at(ContactStage stage) =>
      ContactNote(name, email, text, when, stage, id);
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
    this.email = '',
    this.ready = true,
    this.reply = '',
  });

  final String id, name, about, website, subject, text, email;

  /// What the business said when someone wrote it down.
  final String reply;

  /// An email is written and there is an address to send it to.
  final bool ready;
  final LeadStage stage;

  Lead copyWith({String? text, LeadStage? stage, String? reply}) => Lead(
    id: id,
    name: name,
    about: about,
    website: website,
    subject: subject,
    text: text ?? this.text,
    stage: stage ?? this.stage,
    email: email,
    ready: ready,
    reply: reply ?? this.reply,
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
    this.revision = '',
  });

  final String id, name, photo, subject, when, text, draft;

  /// Changes when a new message comes in.
  final String revision;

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
    revision: revision,
  );
}
