import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'package:radiomadhuban/data/services/logging/app_log.dart';
import 'package:radiomadhuban/domain/models/episode.dart';

/// What is kept about a downloaded recording. [artwork] is its picture on
/// the phone, if there is one.
typedef SavedEpisode = ({Episode episode, Uri? artwork});

/// Keeps the details and picture of each downloaded recording, so it can be
/// shown, played and deleted offline, and after the station removes it from
/// the catalogue.
///
/// By episode id, in their own folder: every file in the recordings' folder
/// counts as a recording. No method throws.
class SavedEpisodeStore {
  SavedEpisodeStore({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  /// Inside the app support folder.
  static const folder = 'episode_details';

  static const _details = '.json';
  static const _picture = '.picture';

  static const _log = AppLog('downloads');

  final Future<Directory> Function() _directory;

  /// Everything kept, by episode id. A damaged entry is left out.
  Future<Map<String, SavedEpisode>> load() async {
    final found = <String, SavedEpisode>{};
    try {
      final directory = await _folder();
      if (!await directory.exists()) return found;
      await for (final entry in directory.list()) {
        if (entry is! File || !entry.path.endsWith(_details)) continue;
        try {
          final json = jsonDecode(await entry.readAsString());
          final episode = Episode.fromJson(json);
          final picture = await _file(episode.id, _picture);
          found[episode.id] = (
            episode: episode,
            artwork: await picture.exists() ? picture.absolute.uri : null,
          );
        } on Object catch (e) {
          _log.event('bad-details', {'error': e.runtimeType});
        }
      }
    } on Object catch (e) {
      _log.event('details-failed', {'error': e.runtimeType});
    }
    return found;
  }

  Future<void> save(Episode episode) async {
    try {
      final file = await _file(episode.id, _details);
      await _write(file, utf8.encode(jsonEncode(episode.toJson())));
    } on Object catch (e) {
      _log.event('details-failed', {'error': e.runtimeType});
    }
  }

  /// The saved picture, or null if it couldn't be written.
  Future<Uri?> savePicture(String id, Uint8List bytes) async {
    try {
      final file = await _file(id, _picture);
      await _write(file, bytes);
      return file.absolute.uri;
    } on Object catch (e) {
      _log.event('picture-failed', {'error': e.runtimeType});
      return null;
    }
  }

  Future<void> remove(String id) async {
    for (final ending in [_details, _picture]) {
      try {
        await (await _file(id, ending)).delete();
      } on PathNotFoundException {
        // Never saved, or already gone.
      } on Object catch (e) {
        _log.event('details-failed', {'error': e.runtimeType});
      }
    }
  }

  /// To a second file first, so closing the app halfway damages nothing.
  Future<void> _write(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final next = File('${file.path}.new');
    await next.writeAsBytes(bytes, flush: true);
    await next.rename(file.path);
  }

  Future<Directory> _folder() async =>
      Directory('${(await _directory()).path}/$folder');

  /// The id is encoded, because it may hold characters a file name can't.
  Future<File> _file(String id, String ending) async => File(
    '${(await _folder()).path}/${base64Url.encode(utf8.encode(id))}$ending',
  );
}
