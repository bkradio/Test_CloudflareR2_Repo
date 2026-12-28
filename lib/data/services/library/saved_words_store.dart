import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';

/// Remembers one list of ids or words, in order and without repeats, on the
/// phone only. Never throws.
class SavedWordsStore {
  SavedWordsStore(this.key, {Future<SharedPreferences> Function()? prefs})
    : _prefs = prefs ?? SharedPreferences.getInstance;

  /// The `shared_preferences` key.
  final String key;

  final Future<SharedPreferences> Function() _prefs;

  static const _log = AppLog('library');

  Future<Set<String>> load() async {
    try {
      return {...?(await _prefs()).getStringList(key)};
    } on Object catch (e) {
      _log.event('load-failed', {'list': key, 'error': e.runtimeType});
      return {};
    }
  }

  Future<void> save(Set<String> words) async {
    try {
      await (await _prefs()).setStringList(key, [...words]);
    } on Object catch (e) {
      _log.event('save-failed', {'list': key, 'error': e.runtimeType});
    }
  }
}
