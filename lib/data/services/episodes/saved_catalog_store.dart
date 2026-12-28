import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

/// Keeps the last good catalogue on the phone, so the list shows offline.
///
/// A JSON file in the app support folder, as the main app's decision D52
/// says for cached documents.
class SavedCatalogStore {
  SavedCatalogStore({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  static const fileName = 'episode_catalog.json';

  static const _log = AppLog('episodes');

  /// The saved catalogue, or null if there is none or it is damaged. Never
  /// throws.
  Future<EpisodeCatalog?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      return await _read(file.path);
    } on Object catch (e) {
      _log.event('bad-data', {'source': 'saved', 'error': e.runtimeType});
      return null;
    }
  }

  /// Replaces the saved catalogue. Written to a second file first, so
  /// closing the app halfway never damages the good copy. A failed write is
  /// logged, never thrown.
  Future<void> save(EpisodeCatalog catalog) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      final next = File('${file.path}.new');
      await _write(next.path, catalog);
      await next.rename(file.path);
    } on Object catch (e) {
      _log.event('save-failed', {'error': e.runtimeType});
    }
  }

  // Away from the UI thread, as a long catalogue takes a while.
  static Future<EpisodeCatalog> _read(String path) => Isolate.run(
    () => EpisodeCatalog.fromJson(jsonDecode(File(path).readAsStringSync())),
  );

  static Future<void> _write(String path, EpisodeCatalog catalog) =>
      Isolate.run(
        () =>
            File(path)
                .writeAsStringSync(jsonEncode(catalog.toJson()), flush: true),
      );

  Future<File> _file() async => File('${(await _directory()).path}/$fileName');
}
