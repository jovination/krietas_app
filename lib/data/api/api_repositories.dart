import 'dart:async';

import '../../domain/models/models.dart';
import '../../domain/repositories/mobile_money.dart';
import '../../domain/repositories/repositories.dart';
import 'api_admin.dart';
import 'api_auth.dart';
import 'api_brand.dart';
import 'api_chats.dart';
import 'api_creator.dart';
import 'api_earn.dart';
import 'api_json.dart';
import 'api_money.dart';
import 'api_store.dart';
import 'api_wallet.dart';

/// All data of the app, from the Krietas API.
class ApiRepositories extends ApiStore
    with ApiAuth, ApiCreator, ApiWallet, ApiBrand, ApiEarn, ApiAdmin
    implements AppData, Present {
  ApiRepositories(super.api, {super.readFile}) {
    api.onSignedOut = () {
      forgetPerson();
      _signedOut.add(null);
    };
  }

  @override
  Future<void> block(String id, String name) async {
    await super.block(id, name);
    unawaited(messages.refresh());
  }

  @override
  Future<void> unblock(String id) async {
    await super.unblock(id);
    unawaited(messages.refresh());
  }

  final _signedOut = StreamController<void>.broadcast();

  @override
  Stream<void> get signedOut => _signedOut.stream;

  @override
  bool get isSample => false;

  @override
  late final ApiChats messages = ApiChats(this);

  @override
  late final MobileMoney mobileMoney = ApiMobileMoney(this);

  @override
  void present(bool here) => messages.live.want(here);

  /// The change that the next pages were last loaded after.
  int? _readyAt;

  @override
  Future<void> ready(Role role) async {
    final now = api.age;
    // An admin's pages are always asked for anew.
    if (_readyAt == now || role == Role.admin) return;
    final first = _readyAt == null;
    _readyAt = now;
    // One after the other, so what the person opens goes first.
    for (final next in <Future<Object?> Function()>[
      if (role == Role.creator) jobs,
      if (role == Role.brand) ...[brandCampaigns, deliveries],
      earnCampaigns,
      // These long lists don't change with what the person does.
      if (first) ...[
        messages.refresh,
        if (role == Role.creator) people,
        if (role == Role.brand) creators,
      ],
    ]) {
      // Something changed or someone signed out: these answers are not wanted.
      if (api.age != now) return;
      try {
        await next();
      } on Object {
        // The page asks again when it opens, and tells what is wrong.
      }
    }
  }

  @override
  void forgetPerson() {
    super.forgetPerson();
    messages.forget();
    _readyAt = null;
  }

  /// Files of an identity check only open for a short time, and each opening
  /// is written down, so the address is asked for when someone taps.
  @override
  Future<String> fileLink(String ref) async => ref.startsWith('http')
      ? ref
      : attempt(
          () async =>
              Json.from(await api.get('/files/access-url', {'key': ref}) as Map)
                  .str('url'),
        );
}
