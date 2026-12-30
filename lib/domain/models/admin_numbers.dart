import 'models.dart';

/// One column of a chart: its name and the exact amount behind it.
typedef Bar = (String label, int amount);

/// Where Krietas earns money.
enum Fee { funding, platform, badge, checkout, earn }

class EarningsPeriod {
  const EarningsPeriod(this.total, this.bars, this.from, this.parts);

  final int total;
  final List<Bar> bars;

  /// First day of the period, "1 Dec".
  final String from;
  final Map<Fee, int> parts;
}

/// One fee that came in. [moveId] is the payment behind it.
class FeeLine {
  const FeeLine(this.fee, this.title, this.who, this.amount, {this.moveId});

  final Fee fee;
  final String title, who;
  final int amount;
  final String? moveId;
}

/// The figures on the overview, money and analytics pages.
class PlatformNumbers {
  const PlatformNumbers({
    this.creators = 0,
    this.verifiedCreators = 0,
    this.brands = 0,
    this.payingBrands = 0,
    this.faces = const [],
    this.openCampaigns = 0,
    this.held = 0,
    this.heldEarn = 0,
    this.paidOut = 0,
    this.spent = 0,
    this.earned = const [],
    this.heldAt = const [],
    this.moved = const [],
    this.movedIn = 0,
    this.movedOut = 0,
    this.earnings = const {},
    this.funded = const {},
    this.fundingFees = 0,
    this.platformFees = 0,
    this.pendingFees = 0,
    this.notFunded = (0, 0),
    this.noBadge = (0, 0),
    this.latest = const [],
    this.verified = 0,
    this.rejected = 0,
    this.categories = const [],
    this.industries = const [],
    this.joined = const [],
    this.payments = (done: 0, pending: 0, failed: 0),
    this.toCheck = 0,
    this.accepted = 0,
  });

  /// New people by month, the newest last.
  final List<Bar> joined;
  final ({int done, int pending, int failed}) payments;

  /// Work that waits for a brand, and accepted proposals in percent.
  final int toCheck, accepted;

  final int creators, verifiedCreators, brands, payingBrands, openCampaigns;

  /// [held] is for projects, [heldEarn] for Create and earn.
  final int held, heldEarn, paidOut, spent, movedIn, movedOut;
  final int fundingFees, platformFees, pendingFees, verified, rejected;
  final List<String> faces;

  /// By month, the newest last. [earned] is empty when it isn't known.
  final List<Bar> earned, heldAt, moved;

  /// "This month", "6 months" and "All time", or empty when it isn't known.
  final Map<String, EarningsPeriod> earnings;

  /// "6 months", "3 months" and "This month".
  final Map<String, List<Bar>> funded;

  /// How many, and the fees that would bring.
  final (int, int) notFunded, noBadge;
  final List<FeeLine> latest;

  /// Part of all, from 0 to 1.
  final List<(String, double)> categories, industries;

  int get users => creators + brands;
}

class HeldReward {
  const HeldReward({
    required this.id,
    required this.amount,
    required this.inviter,
    required this.invited,
    required this.reached,
    required this.why,
  });

  final String id, inviter, invited, reached, why;
  final int amount;
}

/// A place links were shared: visits, and how many joined and were verified.
class InvitePlace {
  const InvitePlace(this.name, this.visits, this.joined, this.verified);

  final String name;
  final int visits, joined, verified;
}

class ReferralNumbers {
  const ReferralNumbers({
    this.earned = 0,
    this.budget = 0,
    this.visits = 0,
    this.joined = 0,
    this.verified = 0,
    this.badges = 0,
    this.trends = const [[], [], [], []],
    this.places = const [],
    this.top = const [],
    this.held = const [],
  });

  final int earned, budget, visits, joined, verified, badges;

  /// Visits, joined, verified and badges for the last 30 days.
  final List<List<Bar>> trends;
  final List<InvitePlace> places;

  /// User id, name, photo and what they earned this month.
  final List<(String, String, String, int)> top;
  final List<HeldReward> held;
}

/// Where new accounts and clicks on invitation links came from.
class SourceNumbers {
  const SourceNumbers({
    this.accounts = const [],
    this.channels = const [],
    this.clicks = 0,
    this.visitors = 0,
    this.repeats = 0,
    this.bots = 0,
    this.links = const [],
    this.sites = const [],
    this.countries = const [],
    this.devices = const [],
  });

  final List<Bar> accounts;
  final List<(String, int)> channels, countries, devices;
  final int clicks, visitors, repeats, bots;

  /// Owner, place, clicks and joined.
  final List<(String, String, int, int)> links;

  /// Site, clicks and joined.
  final List<(String, int, int)> sites;
}

class SocialNumbers {
  const SocialNumbers({
    this.followers = 0,
    this.accounts = 0,
    this.verified = 0,
    this.er,
    this.platforms = const {},
  });

  final int followers, accounts, verified;
  final double? er;
  final Map<Platform, int> platforms;
}

enum LogKind { security, money, campaigns, other }

class LogEntry {
  const LogEntry(
    this.title,
    this.sub,
    this.kind, {
    this.amount = 0,
    this.route,
  });

  final String title, sub;
  final LogKind kind;
  final int amount;
  final String? route;
}

/// What a service we pay for has used.
class ServiceUse {
  const ServiceUse(this.name, this.used, this.span, [this.part]);

  final String name, used, span;

  /// From 0 to 1. Null when there is no limit to compare with.
  final double? part;
}

class AiReport {
  const AiReport({
    required this.id,
    required this.title,
    required this.when,
    required this.summary,
    this.reviewed = false,
    this.points = const [],
  });

  final String id, title, when, summary;
  final bool reviewed;

  /// A short title, the words and whether it needs attention.
  final List<(String, String, bool)> points;
}

/// Something the agents learned.
class Learned {
  const Learned({
    required this.id,
    required this.text,
    required this.who,
    required this.level,
    this.proof = '',
    this.source = '',
    this.used = true,
  });

  final String id, text, who, level, proof, source;
  final bool used;
}

class AgentRun {
  const AgentRun(this.title, this.sub, {this.agent = '', this.failed = false});

  final String title, sub, agent;
  final bool failed;
}

/// One agent that works on its own.
class Routine {
  const Routine(this.id, this.name, this.next, this.on);

  final String id, name, next;
  final bool on;
}

/// How FRIDAY and the agents are doing.
class Assistant {
  const Assistant({
    this.on = false,
    this.tools = false,
    this.routines = const [],
    this.runs = const [],
    this.calls = 0,
    this.cost,
    this.tokens = 0,
    this.emailsLeft = '',
    this.growth = const [],
    this.reports = const [],
  });

  final bool on, tools;
  final List<Routine> routines;
  final List<AgentRun> runs;
  final int calls, tokens;

  /// In dollars. Null when prices are not set.
  final double? cost;
  final String emailsLeft;
  final List<(String, String)> growth;
  final List<AiReport> reports;
}

class MailTask {
  const MailTask(
    this.id,
    this.title,
    this.sub, {
    this.sent = false,
    this.text = '',
    this.to,
  });

  final String id, title, sub, text;
  final bool sent;

  /// Set on a draft, which only goes out when someone sends it.
  final MailTarget? to;
  bool get isDraft => to != null && text.isNotEmpty;
}

/// A person an email can go to.
class MailTarget {
  const MailTarget(this.id, this.name, {this.brand = true, this.email = ''});

  final String id, name, email;
  final bool brand;
}

/// Sent emails and those still waiting.
class MailBox {
  const MailBox({
    this.auto = false,
    this.connected = true,
    this.sent = const [],
    this.tasks = const [],
  });

  /// FRIDAY answers simple emails on its own.
  final bool auto;

  /// False when this admin does not own the shared inbox.
  final bool connected;
  final List<MailTask> sent, tasks;
}
