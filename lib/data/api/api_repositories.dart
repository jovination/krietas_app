import 'dart:async';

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

/// All data of the app, from the Krietas API.
class ApiRepositories extends ApiStore
    with ApiAuth, ApiCreator, ApiBrand, ApiEarn, ApiAdmin
    implements AppData {
  ApiRepositories(super.api, {super.readFile}) {
    api.onSignedOut = () {
      forgetPerson();
      _signedOut.add(null);
    };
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
  void forgetPerson() {
    super.forgetPerson();
    messages.forget();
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
