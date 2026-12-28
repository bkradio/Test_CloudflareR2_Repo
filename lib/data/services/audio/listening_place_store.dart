import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';

/// Remembers how far the listener got in each recording, by episode id
/// (the main app's OND-12). Never throws.
class ListeningPlaceStore {
  ListeningPlaceStore({Future<SharedPreferences> Function()? prefs})
    : _prefs = prefs ?? SharedPreferences.getInstance;

  /// The `shared_preferences` key.
  static const key = 'episodes.places';

  /// A place before this is the same as not started.
  static const shortest = Duration(seconds: 10);

  /// How many recordings are remembered; the oldest go first.
  static const limit = 500;

  static const _log = AppLog('episode');

  final Future<SharedPreferences> Function() _prefs;

  /// Milliseconds by episode id, the latest last.
  final Map<String, int> _places = {};

  final _shown = ValueNotifier<Map<String, Duration>>(const {});

  /// By episode id, the latest last.
  ValueListenable<Map<String, Duration>> get places => _shown;

  void _show() => _shown.value = Map.unmodifiable({
    for (final MapEntry(key: id, :value) in _places.entries)
      id: Duration(milliseconds: value),
  });

  /// Call once, before the first recording plays.
  Future<void> load() async {
    try {
      final text = (await _prefs()).getString(key);
      if (text == null) return;
      final json = jsonDecode(text) as Map<String, Object?>;
      _places.addAll({
        for (final MapEntry(key: id, :value) in json.entries)
          if (value is int && value > 0) id: value,
      });
      _show();
    } on Object catch (e) {
      _log.event('places-failed', {'error': e.runtimeType});
    }
  }

  /// Zero when nothing is remembered.
  Duration placeOf(String id) => Duration(milliseconds: _places[id] ?? 0);

  Future<void> keep(String id, Duration place) async {
    if (place < shortest) return forget(id);
    if (_places[id] == place.inMilliseconds) return;
    _places.remove(id);
    _places[id] = place.inMilliseconds;
    while (_places.length > limit) {
      _places.remove(_places.keys.first);
    }
    await _save();
  }

  Future<void> forget(String id) async {
    if (_places.remove(id) != null) await _save();
  }

  Future<void> _save() async {
    _show();
    try {
      final prefs = await _prefs();
      // Read only now, so saves that overlap all write the latest places.
      await prefs.setString(key, jsonEncode(_places));
    } on Object catch (e) {
      _log.event('places-failed', {'error': e.runtimeType});
    }
  }
}
