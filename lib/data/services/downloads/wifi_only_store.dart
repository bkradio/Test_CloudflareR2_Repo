import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';

/// Remembers the "Download on Wi-Fi only" setting. Never throws.
class WifiOnlyStore {
  WifiOnlyStore({Future<SharedPreferences> Function()? prefs})
    : _prefs = prefs ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _prefs;

  /// The `shared_preferences` key.
  static const key = 'downloads.wifiOnly';

  static const _log = AppLog('downloads');

  /// On until the listener turns it off, and when it can't be read: mobile
  /// data costs money.
  Future<bool> load() async {
    try {
      return (await _prefs()).getBool(key) ?? true;
    } on Object catch (e) {
      _log.event('setting-failed', {'error': e.runtimeType});
      return true;
    }
  }

  Future<void> save(bool wifiOnly) async {
    try {
      await (await _prefs()).setBool(key, wifiOnly);
    } on Object catch (e) {
      _log.event('setting-failed', {'error': e.runtimeType});
    }
  }
}
