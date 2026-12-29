import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../core/theme/photos.dart';

/// Answers given while setting up a new account, kept across the steps.
class SetupViewModel extends ChangeNotifier {
  /// The design shows a filled-in person, a real account starts empty.
  SetupViewModel({bool sample = true})
    : photo = sample ? Photos.jovination : '',
      logo = sample ? Photos.krietasMark : '',
      username = sample ? 'jovination' : '';

  Role role = Role.creator;
  String photo, logo, username;
  String location = 'Dar es Salaam, Tanzania';
  String bio = '';
  List<String> portfolio = [];
  bool busy = false;
  String legalName = '';
  String nida = '';
  String phone = '';
  String? document;

  String company = '', industry = 'Food & Beverage';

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
