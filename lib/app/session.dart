import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/models/models.dart';
import '../domain/repositories/repositories.dart';
import '../ui/core/loader.dart';

/// Who is signed in, their menu counts and the chosen appearance.
class Session extends ChangeNotifier {
  Session(this._settings, this._data) {
    if (role != null) _refresh();
    _subs = [
      _data.changes.listen((_) => _refresh()),
      // The sign-in ran out, so only this phone has to forget it.
      _data.signedOut.listen((_) => _leave()),
    ];
  }

  late final List<StreamSubscription<void>> _subs;
  bool _gone = false;

  @override
  void dispose() {
    _gone = true;
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  final SettingsRepository _settings;
  final AppData _data;

  /// Whether the menu knows the name and photo already.
  bool _known = false;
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
    await _data.signOut();
    await _leave();
  }

  Future<void> _leave() async {
    await _settings.setRole(null);
    entryCampaign = null;
    _counts = const Counts();
    _known = false;
    LoadPage.forget(_data);
    notifyListeners();
  }

  Future<void> introSeen() => _settings.setSeenIntro();

  Future<void> setTheme(String theme) async {
    await _settings.setTheme(theme);
    notifyListeners();
  }

  /// An answer may still arrive after the app was closed.
  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners();
  }

  Future<void> _refresh() async {
    final r = role;
    if (r == null) return;
    try {
      if (!_known) {
        await _data.me(r);
        _known = true;
      }
      final counts = await _data.counts(r);
      if (role == r) _counts = counts;
    } on Exception {
      // The old numbers stay until the next try.
      return;
    }
    notifyListeners();
  }
}
