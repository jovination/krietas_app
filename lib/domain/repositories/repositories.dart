import '../models/earn.dart';
import '../models/models.dart';
import 'admin_repository.dart';
import 'brand_repository.dart';
import 'earn_repository.dart';
import 'mobile_money.dart';

/// Everything the app reads and writes, from sample data or the Krietas API.
abstract interface class AppData
    implements
        AuthRepository,
        AccountRepository,
        ProfileRepository,
        FeedRepository,
        CampaignRepository,
        WorkRepository,
        MoneyRepository,
        WalletRepository,
        BrandRepository,
        AdminRepository,
        EarnRepository,
        DataChanges {
  ChatRepository get messages;
  MobileMoney get mobileMoney;

  /// True for the made-up people and numbers of the design.
  bool get isSample;

  /// An address that shows a stored file, also a private one.
  Future<String> fileLink(String ref);

  /// Sentences about something that did not work, to show to the person.
  Stream<String> get problems;

  /// Fires when the sign-in ran out.
  Stream<void> get signedOut;
}

/// What the app needs from the outside world. The screens only know these
/// interfaces, so sample data can be swapped for the Krietas API in one place.
abstract interface class AuthRepository {
  /// A [name] opens a new account, without one the account must exist.
  Future<void> sendCode(String email, {String? name});

  /// [invitation] is the code of the link that brought a new person.
  Future<SignInStep> checkCode(
    String email,
    String code, {
    String? name,
    String? invitation,
  });

  /// First name of who invited, null when the invitation is not active.
  Future<String?> inviter(String code);

  /// Null when the person changed their mind.
  Future<SignInStep?> signInWithPasskey();

  /// The code from an authenticator app, or a backup code.
  Future<SignInStep> checkTwoStep(String code);

  /// Where a sign-in from before leads, or null without one. The app may have
  /// closed before the account was set up.
  Future<SignInStep?> resume();

  /// A new account picks this once, before it is set up.
  Future<void> chooseRole(Role role);
  Future<void> finishSetup();
  Future<void> signOut();
}

/// What follows after a code was checked.
sealed class SignInStep {
  const SignInStep();
}

class WrongCode extends SignInStep {
  const WrongCode();
}

class NeedsTwoStep extends SignInStep {
  const NeedsTwoStep();
}

class NeedsSetup extends SignInStep {
  const NeedsSetup();
}

class SignedIn extends SignInStep {
  const SignedIn(this.role);
  final Role role;
}

typedef Blocked = ({String id, String name});

abstract interface class SettingsRepository {
  Role? get role;
  bool get seenIntro;

  /// "system", "light" or "dark".
  String get theme;

  /// Push notifications were turned off on this phone.
  bool get pushOff;
  Future<void> setPushOff(bool off);
  Future<void> setRole(Role? role);
  Future<void> setSeenIntro();
  Future<void> setTheme(String theme);
}

abstract interface class ProfileRepository {
  Future<Person> me(Role role);
  Person ownerProfile(Role role);
  Future<void> editOwner(Role role, Person Function(Person current) update);
  Future<Person> person(String id);
  Future<PublicProfile> publicProfile(String id);
  Future<Counts> counts(Role role);
  Future<List<SocialAccount>> accounts();
  Future<CreatorInsights> insights();

  /// Up to four posts with the most views from each connected account.
  Future<List<AccountPosts>> topPosts();
  Future<SocialAccount> connect(Platform platform, String handle);
  Future<SocialAccount> refresh(Platform platform);
  Future<void> remove(Platform platform);
}

abstract interface class AccountRepository {
  Future<Account> account();
  Future<void> saveAccount(Account account);
  Future<void> submitVerification(Account account);

  /// The name other people see.
  Future<void> rename(Role role, String name);
  Future<void> changeLegalName(String name);
  Future<void> sendEmailCode(String email);
  Future<void> changeEmail(String email, String code, {String twoStep = ''});

  /// Starts 2-step verification and returns the key for the other app.
  Future<String> setupKey();

  /// Both return new backup codes.
  Future<List<String>> turnOnTwoStep(String code);
  Future<List<String>> newBackupCodes(String code);
  Future<void> turnOffTwoStep(String code);
  Future<void> removePasskey(int index);

  /// False when the person changed their mind.
  Future<bool> addPasskey();

  /// People who can't contact this person any more.
  Future<List<Blocked>> blocked();
  Future<void> block(String id, String name);
  Future<void> unblock(String id);

  Future<void> sendDeleteCode();
  Future<void> deleteAccount(String email, String code, {String twoStep = ''});

  Future<Invites> invites(Role role);

  /// Returns the address to share.
  Future<String> makeLink(String place, String use, String name);
  Future<void> removeLink(TrackedLink link);

  Future<void> contactSupport(String topic, String email, String message);

  /// Tells the Krietas team about a person or a campaign.
  Future<void> report(
    String id,
    String reason,
    String words, {
    bool campaign = false,
  });
}

abstract interface class FeedRepository {
  Future<CreatorHomeData> creatorHome();

  /// The creator watched all campaigns of this brand.
  Future<void> seeStories(String brandId);
  Future<List<Notice>> notices(Role role);
  Future<void> readNotice(Role role, Notice notice);
  Future<void> readNotices(Role role);

  /// Takes one notification, or all of them, out of the list for good.
  Future<void> clearNotice(Role role, Notice notice);
  Future<void> clearNotices(Role role);

  /// People this account can meet, or the ones called [name]. Not everyone:
  /// the API sends the first ones. Creators only meet brands.
  Future<List<Person>> people([String name = '']);
  Future<List<Review>> reviews();
  Future<List<GrowthTip>> tips();
}

abstract interface class CampaignRepository {
  Future<List<Campaign>> open();
  Future<Campaign> byId(String id);
}

abstract interface class WorkRepository {
  Future<List<Job>> jobs();
  Future<Job?> job(String campaignId);
  Future<void> apply(
    Campaign campaign,
    int price,
    String idea, {
    List<String> pastWork = const [],
  });
  Future<void> submit(
    String campaignId,
    List<String> files, {
    String note = '',
    String postedOn = '',
    String link = '',
  });
}

abstract interface class MoneyRepository {
  Future<Wallet> wallet();
  Future<MoneyMove> withdraw(int amount, {String twoStep = ''});
  Future<void> cancelWithdrawal(String id);
  Future<void> setBank(
    String name,
    String holder,
    String account, {
    String twoStep = '',
  });
  Future<void> setNumber(String network, String phone, {String twoStep = ''});
}

/// What creators did not use of Create and earn campaigns that are over. A
/// brand has its own wallet, and the Krietas team shares one.
abstract interface class WalletRepository {
  Future<Wallet> unusedMoney(Role role);
  Future<MoneyMove> withdrawUnused(
    Role role,
    int amount,
    PayTo to, {
    String twoStep = '',
  });
  Future<void> cancelUnused(Role role, String id);
}

/// Conversations as they are known now. Listeners read again after [changes].
abstract interface class ChatRepository implements DataChanges {
  /// False until the conversations came in for the first time.
  bool get loaded;

  /// Keeps one open conversation up to date. Null when it closes.
  void watch(String? id);
  List<Chat> chats(Role role);
  Chat? chat(Role role, String id);
  Future<void> send(Role role, String id, ChatMessage message);
  Future<void> seen(Role role, String id);
  Future<void> update(Role role, String id, List<ChatMessage> messages);
}

/// Fires after something changed, so open pages can load again.
abstract interface class DataChanges {
  Stream<void> get changes;
}

/// Knows what was loaded before, so pages can show it while they load again.
abstract interface class KnownBefore {
  /// What [load] would say from the last answers alone. Null when it can't.
  Future<T?> early<T>(Future<T> Function() load);

  /// Loads what the next pages of [role] need, once the first one is there.
  Future<void> ready(Role role);
}

/// Tells the server where push notifications go.
abstract interface class PushDevices {
  Future<void> savePushDevice(String token);
  Future<void> dropPushDevice(String token);
}

/// Knows which versions of the app still work.
abstract interface class AppVersions {
  /// The page in the store when [version] is too old, else null.
  Future<String?> updateFor(String version);

  /// Whether krietas.com lets this kind of phone use passkeys in the app.
  Future<bool> passkeysReady();
}

/// Lets others see that this person is active.
abstract interface class Present {
  /// True while someone is signed in and has the app open.
  void present(bool here);
}

/// Thrown by a repository when the phone has no connection.
class OfflineException implements Exception {
  const OfflineException();
}

/// Thrown when the API said no. [message] can be shown as it is.
class ApiException implements Exception {
  const ApiException(this.message, {this.status = 0});
  final String message;
  final int status;

  @override
  String toString() => message;
}
