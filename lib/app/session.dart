import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/models/models.dart';
import '../domain/repositories/repositories.dart';

/// Who is signed in, their menu counts and the chosen appearance.
class Session extends ChangeNotifier {
  Session(this._settings, this._profiles, DataChanges data) {
    if (role != null) _refresh();
    _sub = data.changes.listen((_) => _refresh());
  }

  late final StreamSubscription<void> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  final SettingsRepository _settings;
  final ProfileRepository _profiles;

  Counts _counts = const Counts();
  Counts get counts => _counts;
  Role? get role => _settings.role;
  bool get seenIntro => _settings.seenIntro;
  String get theme => _settings.theme;

  /// First page for the current person.
  String get home => switch (role) {
    Role.creator => '/c',
    Role.brand => '/b',
    Role.admin => '/a',
    null => '/welcome',
  };

  String? entryCampaign;

  String finishEntry(String fallback) {
    final campaign = entryCampaign;
    entryCampaign = null;
    return role == Role.creator && campaign != null
        ? '/c/campaigns/${Uri.encodeComponent(campaign)}'
        : fallback;
  }

  Future<void> signIn(Role role) async {
    await _settings.setSeenIntro();
    await _settings.setRole(role);
    notifyListeners();
    await _refresh();
  }

  Future<void> signOut() async {
    await _settings.setRole(null);
    entryCampaign = null;
    _counts = const Counts();
    notifyListeners();
  }

  Future<void> introSeen() => _settings.setSeenIntro();

  Future<void> setTheme(String theme) async {
    await _settings.setTheme(theme);
    notifyListeners();
  }

  Future<void> _refresh() async {
    final r = role;
    if (r == null) return;
    _counts = await _profiles.counts(r);
    notifyListeners();
  }
}
