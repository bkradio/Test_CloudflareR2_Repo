import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';

/// Remembers the storage limit for downloads. Never throws.
class StorageLimitStore {
  StorageLimitStore({Future<SharedPreferences> Function()? prefs})
    : _prefs = prefs ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _prefs;

  /// The `shared_preferences` key. Holds the limit's name.
  static const key = 'downloads.storageLimit';

  static const _log = AppLog('downloads');

  Future<StorageLimit> load() async {
    try {
      final name = (await _prefs()).getString(key);
      return StorageLimit.values.asNameMap()[name] ?? StorageLimit.standard;
    } on Object catch (e) {
      _log.event('setting-failed', {'error': e.runtimeType});
      return StorageLimit.standard;
    }
  }

  Future<void> save(StorageLimit limit) async {
    try {
      await (await _prefs()).setString(key, limit.name);
    } on Object catch (e) {
      _log.event('setting-failed', {'error': e.runtimeType});
    }
  }
}
