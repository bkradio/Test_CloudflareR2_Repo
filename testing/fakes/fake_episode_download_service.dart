import 'package:flutter/foundation.dart';
import 'package:radiomadhuban/data/services/downloads/episode_download_service.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';

/// Downloads that wait until [set] moves them on.
class FakeEpisodeDownloadService implements EpisodeDownloadService {
  @override
  final ValueNotifier<Map<String, EpisodeDownload>> downloads =
      ValueNotifier<Map<String, EpisodeDownload>>({});

  @override
  final ValueNotifier<bool> wifiOnly = ValueNotifier<bool>(true);

  @override
  Future<void> setWifiOnly(bool value) async => wifiOnly.value = value;

  @override
  final ValueNotifier<StorageLimit> storageLimit = ValueNotifier<StorageLimit>(
    StorageLimit.standard,
  );

  @override
  Future<void> setStorageLimit(StorageLimit limit) async =>
      storageLimit.value = limit;

  /// Refuses every download, as when the limit is reached.
  bool full = false;

  final List<Uri> urls = [];

  void set(String id, EpisodeDownload? download) =>
      downloads.value = {...downloads.value, id: ?download}
        ..removeWhere((key, _) => key == id && download == null);

  @override
  Future<void> start() async {}

  @override
  Future<bool> download(Episode episode, Uri url, {Uri? artwork}) async {
    if (full) return false;
    urls.add(url);
    set(episode.id, EpisodeDownload(DownloadStatus.waiting, episode: episode));
    return true;
  }

  @override
  Future<void> useMobileData(Episode episode) async =>
      set(episode.id, const EpisodeDownload(DownloadStatus.running));

  @override
  Future<void> cancel(Episode episode) async => set(episode.id, null);

  @override
  Future<void> delete(Episode episode) async => set(episode.id, null);
}
