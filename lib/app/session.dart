import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/models/models.dart';
import '../domain/repositories/repositories.dart';
import '../domain/use_cases/both.dart';
import '../ui/core/loader.dart';
import 'phone_alerts.dart';

/// Who is signed in, their menu counts and the chosen appearance.
class Session extends ChangeNotifier {
  Session(this._settings, this._data, {this.alerts, this._version = ''}) {
    if (role != null) _refresh();
    _subs = [
      _data.changes.listen((_) => _refresh()),
      // The sign-in ran out, so only this phone has to forget it.
      _data.signedOut.listen((_) => _leave()),
    ];
    _back = Back(() {
      _refresh();
      unawaited(_checkVersion());
      // They may have allowed notifications in the phone's settings.
      if (role != null) unawaited(alerts?.start());
    }, here: _present);
    unawaited(_checkVersion());
    if (role != null) unawaited(alerts?.start(ask: true));
    _present(true);
  }

  /// Push notifications on this phone.
  final PhoneAlerts? alerts;

  final String _version;

  /// The store page, once this version is too old to use.
  String? get update => _update;
  String? _update;

  /// Whether passkeys can be used here. The server decides, so a passkey is
  /// never offered where the phone would refuse it.
  bool get passkeys => _passkeys;
  bool _passkeys = false;

  Future<void> _checkVersion() async {
    final data = _data;
    if (data is! AppVersions) return;
    final versions = data as AppVersions;
    try {
      final passkeys = await versions.passkeysReady();
      final update = _version.isEmpty
          ? null
          : await versions.updateFor(_version);
      if (_gone || update == _update && passkeys == _passkeys) return;
      _update = update;
      _passkeys = passkeys;
      notifyListeners();
    } on Exception {
      // Without an answer the app stays usable.
    }
  }

  bool _here = true;

  /// Others see this person as active while the app is open.
  void _present([bool? here]) {
    _here = here ?? _here;
    if (_data case final Present data) data.present(_here && role != null);
  }

  late final List<StreamSubscription<void>> _subs;
  late final Back _back;
  bool _gone = false;

  @override
  void dispose() {
    _gone = true;
    _present(false);
    _back.dispose();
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

  /// [askAlerts] is false when a page of its own asks about notifications.
  Future<void> signIn(Role role, {bool askAlerts = true}) async {
    await _settings.setSeenIntro();
    await _settings.setRole(role);
    _present();
    notifyListeners();
    unawaited(alerts?.start(ask: askAlerts));
    await _refresh();
  }

  Future<void> signOut() async {
    // First, while the server still knows who this is.
    await alerts?.leave();
    await _data.signOut();
    await _leave();
  }

  Future<void> _leave() async {
    unawaited(alerts?.leave());
    await _settings.setRole(null);
    _present();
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
      final (_, counts) = await both<void, Counts>(
        _known ? Future<void>.value() : _data.me(r),
        _data.counts(r),
      );
      if (role == r) {
        _known = true;
        _counts = counts;
      }
    } on Exception {
      // The old numbers stay until the next try.
      return;
    }
    notifyListeners();
    if (role != r) return;
    if (_data case final KnownBefore data) unawaited(data.ready(r));
  }
}
