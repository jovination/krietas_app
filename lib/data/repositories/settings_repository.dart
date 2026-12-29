import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/models.dart';
import '../../domain/repositories/repositories.dart';

/// Choices kept on this device.
class DeviceSettings implements SettingsRepository {
  DeviceSettings(this._prefs);

  final SharedPreferences _prefs;

  static Future<DeviceSettings> load() async =>
      DeviceSettings(await SharedPreferences.getInstance());

  @override
  Role? get role => Role.values.asNameMap()[_prefs.getString('role')];

  @override
  bool get seenIntro => _prefs.getBool('intro') ?? false;

  @override
  String get theme => _prefs.getString('theme') ?? 'system';

  @override
  bool get pushOff => _prefs.getBool('pushOff') ?? false;

  @override
  Future<void> setPushOff(bool off) => _prefs.setBool('pushOff', off);

  @override
  Future<void> setRole(Role? role) => role == null
      ? _prefs.remove('role')
      : _prefs.setString('role', role.name);

  @override
  Future<void> setSeenIntro() => _prefs.setBool('intro', true);

  @override
  Future<void> setTheme(String theme) => _prefs.setString('theme', theme);
}
