import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../core/answers.dart';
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

  /// Pictures taken out again, which may be on the account already.
  final Set<String> removed = {};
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

  /// Saves a step. False when it didn't work, after the reason was shown.
  Future<bool> work(Future<void> Function() save) async {
    if (busy) return false;
    change((v) => v.busy = true);
    final done = await worked(save());
    if (!_gone) change((v) => v.busy = false);
    return done && !_gone;
  }

  /// Shows what the account has already, for someone who comes back.
  void fill(Person p) => change((v) {
    if (p.photo.isNotEmpty) p.isBrand ? v.logo = p.photo : v.photo = p.photo;
    if (p.city.isNotEmpty) v.location = p.city;
    if (p.bio.isNotEmpty) v.bio = p.bio;
    if (p.isBrand) {
      // A new account has the person's own name here, and no industry yet.
      if (p.handle.isEmpty) return;
      v.company = p.name;
      v.industry = p.handle;
      v.links = [p.website ?? '', ...v.links.skip(1)];
    } else {
      if (p.handle.isNotEmpty) v.username = p.handle.replaceFirst('@', '');
      showPortfolio(p.portfolio);
    }
  });

  void showPortfolio(List<Work> work) {
    removed.clear();
    portfolio = [
      for (final w in work)
        if (w.photo.isNotEmpty) w.photo,
    ];
  }

  bool _gone = false;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  void change(void Function(SetupViewModel) f) {
    f(this);
    notifyListeners();
  }
}
