import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';

enum SocialStep {
  idle,
  typing,
  checking,
  reading,
  connected,
  open,
  updating,
  removing,
}

/// Connecting, refreshing and removing Instagram, TikTok and YouTube.
class SocialsViewModel extends ChangeNotifier {
  SocialsViewModel(this._profiles, {bool fresh = false}) {
    if (!fresh) _load();
  }

  final ProfileRepository _profiles;
  final Map<Platform, SocialAccount> accounts = {
    for (final p in Platform.values) p: SocialAccount(p),
  };
  final Map<Platform, SocialStep> _steps = {};
  final Map<Platform, String> handles = {};
  bool loaded = false;
  bool _gone = false;

  SocialStep step(Platform p) =>
      _steps[p] ??
      (accounts[p]!.connected ? SocialStep.connected : SocialStep.idle);

  int get connected => accounts.values.where((a) => a.connected).length;

  Future<void> _load() async {
    for (final a in await _profiles.accounts()) {
      accounts[a.platform] = a;
    }
    loaded = true;
    _tell();
  }

  void show(Platform p, SocialStep? s) {
    s == null ? _steps.remove(p) : _steps[p] = s;
    _tell();
  }

  void type(Platform p, String v) {
    handles[p] = v.trim().replaceFirst(RegExp('^@'), '');
    _tell();
  }

  Future<void> connect(Platform p) async {
    final handle = handles[p] ?? '';
    if (handle.isEmpty) return;
    show(p, SocialStep.checking);
    final work = _profiles.connect(p, '@$handle');
    await Future<void>.delayed(const Duration(milliseconds: 600));
    show(p, SocialStep.reading);
    accounts[p] = await work;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    show(p, null);
  }

  Future<void> refresh(Platform p) async {
    show(p, SocialStep.updating);
    accounts[p] = await _profiles.refresh(p);
    show(p, null);
  }

  Future<void> remove(Platform p) async {
    show(p, SocialStep.updating);
    await _profiles.remove(p);
    accounts[p] = SocialAccount(p);
    handles.remove(p);
    show(p, null);
  }

  void _tell() {
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
