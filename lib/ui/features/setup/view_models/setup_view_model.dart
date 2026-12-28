import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../core/theme/photos.dart';

/// Answers given while setting up a new account, kept across the steps.
class SetupViewModel extends ChangeNotifier {
  Role role = Role.creator;
  String photo = Photos.jovination;
  String username = 'jovination';
  String location = 'Dar es Salaam, Tanzania';
  String bio = '';
  List<String> portfolio = [];
  String legalName = '';
  String nida = '';
  String phone = '';
  String? document;

  String logo = Photos.krietasMark, company = '', industry = 'Food & Beverage';

  /// Website, Instagram and TikTok.
  List<String> links = ['', '', ''];

  bool get canFinish =>
      legalName.trim().contains(' ') &&
      nida.replaceAll('-', '').length == 20 &&
      phone.replaceAll(RegExp(r'\D'), '').length >= 9 &&
      document != null;

  void change(void Function(SetupViewModel) f) {
    f(this);
    notifyListeners();
  }
}
