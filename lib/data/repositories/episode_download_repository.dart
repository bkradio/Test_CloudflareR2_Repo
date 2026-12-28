import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/downloads/episode_download_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';

/// Recordings kept on the phone, as ViewModels see them.
class EpisodeDownloadRepository {
  EpisodeDownloadRepository(this._service, {this._baseUrl});

  final EpisodeDownloadService _service;

  /// The bucket's address; null with the sample list, which has no files.
  final Uri? _baseUrl;

  bool get canDownload => _baseUrl != null;

  /// By episode id. No entry means not downloaded.
  ValueListenable<Map<String, EpisodeDownload>> get downloads =>
      _service.downloads;

  ValueListenable<bool> get wifiOnly => _service.wifiOnly;
  Future<void> setWifiOnly(bool value) => _service.setWifiOnly(value);

  ValueListenable<StorageLimit> get storageLimit => _service.storageLimit;
  Future<void> setStorageLimit(StorageLimit limit) =>
      _service.setStorageLimit(limit);

  final _kept = ValueNotifier<Set<String>>(const {});

  /// Ids the listener chose to keep after finishing them. Not asked about
  /// again until the app restarts.
  ValueListenable<Set<String>> get kept => _kept;
  void keep(Episode episode) => _kept.value = {..._kept.value, episode.id};

  /// The picture of [episode] on the phone, if it was saved.
  Uri? artworkOf(Episode episode) => downloads.value[episode.id]?.artwork;

  /// [episode] on the phone, or null if it has to be streamed.
  Uri? fileOf(Episode episode) => downloads.value[episode.id]?.file;

  /// Does nothing for a recording the station hasn't cleared for download.
  /// False if the storage limit leaves no room for it.
  Future<bool> download(Episode episode) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null || !episode.downloadable) return true;
    return _service.download(
      episode,
      MediaConfig.fileUrl(baseUrl, episode.file),
      artwork: switch (episode.artwork) {
        null => null,
        final path => MediaConfig.fileUrl(baseUrl, path),
      },
    );
  }

  Future<void> useMobileData(Episode episode) =>
      _service.useMobileData(episode);
  Future<void> cancel(Episode episode) => _service.cancel(episode);
  Future<void> delete(Episode episode) => _service.delete(episode);
}
