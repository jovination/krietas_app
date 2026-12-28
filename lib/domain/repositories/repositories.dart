import '../models/models.dart';

/// What the app needs from the outside world. The screens only know these
/// interfaces, so sample data can be swapped for the Krietas API in one place.
abstract interface class AuthRepository {
  Future<void> sendCode(String email);

  /// Returns false when the code is wrong.
  Future<bool> checkCode(String email, String code);
}

abstract interface class SettingsRepository {
  Role? get role;
  bool get seenIntro;

  /// "system", "light" or "dark".
  String get theme;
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
  Future<SocialAccount> connect(Platform platform, String handle);
  Future<SocialAccount> refresh(Platform platform);
  Future<void> remove(Platform platform);
}

abstract interface class AccountRepository {
  Future<Account> account();
  Future<void> saveAccount(Account account);
  Future<void> submitVerification(Account account);
}

abstract interface class FeedRepository {
  Future<CreatorHomeData> creatorHome();

  /// The creator watched all campaigns of this brand.
  Future<void> seeStories(String brandId);
  Future<List<Notice>> notices(Role role);
  Future<void> readNotice(Role role, Notice notice);
  Future<void> readNotices(Role role);
  Future<List<Person>> people();
  Future<List<Review>> reviews();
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
  Future<MoneyMove> withdraw(int amount);
  Future<void> cancelWithdrawal(String id);
  Future<void> setBank(String name, String holder, String account);
  Future<void> setNumber(String network, String phone);
}

/// Local messaging state. Listeners read a fresh snapshot after [changes].
abstract interface class ChatRepository implements DataChanges {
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

/// Thrown by a repository when the phone has no connection.
class OfflineException implements Exception {
  const OfflineException();
}
