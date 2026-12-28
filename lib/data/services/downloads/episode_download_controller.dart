import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'package:radiomadhuban/data/services/downloads/download_engine.dart';
import 'package:radiomadhuban/data/services/downloads/episode_download_service.dart';
import 'package:radiomadhuban/data/services/downloads/picture_source.dart';
import 'package:radiomadhuban/data/services/downloads/saved_episode_store.dart';
import 'package:radiomadhuban/data/services/downloads/storage_limit_store.dart';
import 'package:radiomadhuban/data/services/downloads/wifi_only_store.dart';
import 'package:radiomadhuban/data/services/logging/app_log.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';

/// The rules for keeping recordings on the phone, free of the download
/// plugin so each can be tested.
///
/// The files themselves are the record of what is downloaded: each is named
/// after its episode id, and exists only once it is complete. What it is
/// called and looks like is kept apart, in [SavedEpisodeStore].
class EpisodeDownloadController implements EpisodeDownloadService {
  EpisodeDownloadController(
    this._engine, {
    Future<Directory> Function()? directory,
    PictureSource? pictures,
    WifiOnlyStore? setting,
    StorageLimitStore? limitSetting,
  }) : _directory = directory ?? getApplicationSupportDirectory,
       _store = SavedEpisodeStore(directory: directory),
       _pictures = pictures ?? PictureSource(),
       _setting = setting ?? WifiOnlyStore(),
       _limitSetting = limitSetting ?? StorageLimitStore() {
    _engine.updates.listen(_onUpdate);
  }

  /// Inside the app support folder, which other apps can't see.
  static const folder = 'episodes';

  static const _log = AppLog('downloads');

  final DownloadEngine _engine;
  final Future<Directory> Function() _directory;
  final SavedEpisodeStore _store;
  final PictureSource _pictures;
  final WifiOnlyStore _setting;
  final StorageLimitStore _limitSetting;

  final _downloads = ValueNotifier<Map<String, EpisodeDownload>>(const {});

  final _wifiOnly = ValueNotifier<bool>(true);
  final _limit = ValueNotifier<StorageLimit>(StorageLimit.standard);

  /// Kept for each recording in [downloads].
  final Map<String, SavedEpisode> _saved = {};

  /// Where each unfinished download will be.
  final Map<String, File> _targets = {};

  /// Cancelled and not started again since: late updates are ignored.
  final Set<String> _cancelled = {};

  Future<void>? _starting;

  @override
  ValueListenable<Map<String, EpisodeDownload>> get downloads => _downloads;

  @override
  ValueListenable<bool> get wifiOnly => _wifiOnly;

  @override
  Future<void> setWifiOnly(bool value) async {
    await start();
    if (_wifiOnly.value == value) return;
    _wifiOnly.value = value;
    await _setting.save(value);
    if (value) return;
    for (final MapEntry(key: id, value: download)
        in _downloads.value.entries.toList()) {
      if (download.status == DownloadStatus.waiting ||
          download.status == DownloadStatus.waitingForWifi) {
        await _engine.useMobileData(id);
      }
    }
  }

  @override
  ValueListenable<StorageLimit> get storageLimit => _limit;

  @override
  Future<void> setStorageLimit(StorageLimit limit) async {
    await start();
    if (_limit.value == limit) return;
    _limit.value = limit;
    await _limitSetting.save(limit);
  }

  @override
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    _wifiOnly.value = await _setting.load();
    _limit.value = await _limitSetting.load();
    _saved.addAll(await _store.load());
    try {
      final directory = await _folder();
      if (await directory.exists()) {
        final found = <String, EpisodeDownload>{};
        await for (final entry in directory.list()) {
          final id = entry is File ? _idOf(entry) : null;
          if (id != null) found[id] = await _downloaded(id, entry as File);
        }
        _downloads.value = Map.unmodifiable(found);
      }
      final unfinished = await _engine.start();
      // Left by a download that failed or was stopped with the app closed.
      for (final id in _saved.keys.toList()) {
        if (!unfinished.contains(id) && await _find(id) == null) {
          await _forget(id);
        }
      }
    } on Object catch (e) {
      _log.event('start-failed', {'error': e.runtimeType});
    }
  }

  @override
  Future<bool> download(Episode episode, Uri url, {Uri? artwork}) async {
    await start();
    final id = episode.id;
    final status = _downloads.value[id]?.status;
    if (status != null && status != DownloadStatus.failed) return true;
    if (!_hasRoomFor(episode)) return false;
    _cancelled.remove(id);
    _saved[id] = (episode: episode, artwork: _saved[id]?.artwork);
    _show(id, DownloadStatus.waiting);
    try {
      await _store.save(episode);
      final file = await _fileFor(episode);
      if (_cancelled.contains(id)) {
        await _forgetIfGone(id);
        return true;
      }
      _targets[id] = file;
      await _engine.download(
        id: id,
        url: url,
        folder: folder,
        fileName: file.uri.pathSegments.last,
        wifiOnly: _wifiOnly.value,
      );
      if (artwork != null) unawaited(_savePicture(id, artwork));
      // Cancelled before the engine knew about it.
      if (_cancelled.contains(id)) await _engine.cancel(id);
    } on Object catch (e) {
      _targets.remove(id);
      _log.event('download-failed', {'error': e.runtimeType});
      if (_isActive(id)) {
        _show(id, DownloadStatus.failed);
      }
    }
    return true;
  }

  /// Counts what is on the phone and what is on its way. The catalogue may
  /// not give a size; then there is room until the limit is reached.
  bool _hasRoomFor(Episode episode) {
    final used = _downloads.value.values
        .where((download) => download.status != DownloadStatus.failed)
        .fold(
          0,
          (sum, download) =>
              sum + (download.sizeBytes ?? download.episode?.sizeBytes ?? 0),
        );
    final limit = _limit.value.bytes;
    return used < limit && used + (episode.sizeBytes ?? 0) <= limit;
  }

  /// The recording doesn't wait for it.
  Future<void> _savePicture(String id, Uri url) async {
    final bytes = await _pictures.fetch(url);
    if (bytes == null || !_downloads.value.containsKey(id)) return;
    final picture = await _store.savePicture(id, bytes);
    final download = _downloads.value[id];
    final saved = _saved[id];
    if (download == null || saved == null) return _forgetIfGone(id);
    if (picture == null) return;
    _saved[id] = (episode: saved.episode, artwork: picture);
    _show(
      id,
      download.status,
      progress: download.progress,
      file: download.file,
      sizeBytes: download.sizeBytes,
    );
  }

  Future<void> _forget(String id) async {
    _saved.remove(id);
    await _store.remove(id);
  }

  /// Clears up what was written after [id] was cancelled or deleted, unless
  /// it has been started again.
  Future<void> _forgetIfGone(String id) async {
    if (!_downloads.value.containsKey(id)) await _forget(id);
  }

  @override
  Future<void> useMobileData(Episode episode) async {
    if (_isActive(episode.id)) await _engine.useMobileData(episode.id);
  }

  @override
  Future<void> cancel(Episode episode) async {
    final id = episode.id;
    if (!_isActive(id)) return;
    _cancelled.add(id);
    _targets.remove(id);
    _hide(id);
    await _engine.cancel(id);
    // It may have finished at the same moment.
    final file = await _find(id);
    if (file != null && _cancelled.contains(id)) await _remove(file);
    await _forgetIfGone(id);
  }

  @override
  Future<void> delete(Episode episode) async {
    final file = _downloads.value[episode.id]?.file;
    if (file == null) return;
    if (!await _remove(File.fromUri(file))) return;
    _hide(episode.id);
    await _forgetIfGone(episode.id);
  }

  /// False if the file is still there.
  Future<bool> _remove(File file) async {
    try {
      await file.delete();
    } on PathNotFoundException {
      // Already gone, which is what was asked for.
    } on Object catch (e) {
      _log.event('delete-failed', {'error': e.runtimeType});
      return false;
    }
    return true;
  }

  Future<void> _onUpdate(TransferUpdate update) async {
    final id = update.id;
    if (_cancelled.contains(id)) return;
    final now = _downloads.value[id]?.status;
    if (now == DownloadStatus.downloaded) return;
    switch (update.phase) {
      case TransferPhase.done:
        final file = _targets.remove(id) ?? await _find(id);
        if (file != null && await file.exists()) {
          final download = await _downloaded(id, file);
          if (!_cancelled.contains(id)) _put(id, download);
        } else {
          _log.event('file-missing');
          _show(id, DownloadStatus.failed);
        }
      case TransferPhase.failed:
        _targets.remove(id);
        _log.event('transfer-failed');
        _show(id, DownloadStatus.failed);
      case TransferPhase.waiting:
        _show(id, DownloadStatus.waiting);
      case TransferPhase.waitingForWifi:
        _show(id, DownloadStatus.waitingForWifi);
      case TransferPhase.running:
        _show(id, DownloadStatus.running, progress: update.progress);
    }
  }

  bool _isActive(String id) => _downloads.value[id]?.status.isActive ?? false;

  /// Shows [id] with the details kept for it.
  void _show(
    String id,
    DownloadStatus status, {
    double? progress,
    Uri? file,
    int? sizeBytes,
  }) => _put(
    id,
    EpisodeDownload(
      status,
      progress: progress,
      file: file,
      sizeBytes: sizeBytes,
      episode: _saved[id]?.episode,
      artwork: _saved[id]?.artwork,
    ),
  );

  void _put(String id, EpisodeDownload download) =>
      _downloads.value = Map.unmodifiable({..._downloads.value, id: download});

  void _hide(String id) =>
      _downloads.value = Map.unmodifiable({..._downloads.value}..remove(id));

  Future<EpisodeDownload> _downloaded(String id, File file) async {
    final sizeBytes = await file.length();
    return EpisodeDownload(
      DownloadStatus.downloaded,
      progress: 1,
      file: file.absolute.uri,
      sizeBytes: sizeBytes,
      episode: _saved[id]?.episode,
      artwork: _saved[id]?.artwork,
    );
  }

  Future<Directory> _folder() async =>
      Directory('${(await _directory()).path}/$folder');

  /// The id is encoded, because it may hold characters a file name can't.
  /// The ending stays: iPhones need it to know the audio format.
  Future<File> _fileFor(Episode episode) async {
    final ending = RegExp(r'\.([A-Za-z0-9]{1,5})$').firstMatch(episode.file);
    final name = base64Url.encode(utf8.encode(episode.id));
    return File(
      '${(await _folder()).path}/$name.${ending?[1]!.toLowerCase() ?? 'mp3'}',
    );
  }

  /// The finished file of [id], if there is one.
  Future<File?> _find(String id) async {
    final directory = await _folder();
    if (!await directory.exists()) return null;
    await for (final entry in directory.list()) {
      if (entry is File && _idOf(entry) == id) return entry;
    }
    return null;
  }

  /// The episode id a file is named after, or null for any other file.
  static String? _idOf(File file) {
    final name = file.uri.pathSegments.last;
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return null;
    try {
      return utf8.decode(base64Url.decode(name.substring(0, dot)));
    } on FormatException {
      return null;
    }
  }
}
