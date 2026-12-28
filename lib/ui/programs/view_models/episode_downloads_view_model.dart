import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_download_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_player_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';

/// Each row's download button.
class EpisodeDownloadsViewModel extends ChangeNotifier {
  EpisodeDownloadsViewModel({
    required this._downloads,
    required this._player,
    required this._episodes,
  }) {
    _downloads.downloads.addListener(notifyListeners);
    _downloads.kept.addListener(notifyListeners);
  }

  final EpisodeDownloadRepository _downloads;
  final EpisodePlayerRepository _player;
  final EpisodeRepository _episodes;

  /// Null when [episode] was never downloaded.
  EpisodeDownload? downloadOf(Episode episode) =>
      _downloads.downloads.value[episode.id];

  /// Whether to show the button. One already on the phone keeps it even if
  /// the station withdraws it, so it can still be deleted.
  bool canDownload(Episode episode) =>
      _downloads.canDownload &&
      (episode.downloadable || downloadOf(episode) != null);

  /// False once the station has taken [episode] out of its list. Without a
  /// list there is no telling, so true.
  bool isListed(Episode episode) =>
      _episodes.state.value.catalog?.episodes.any((e) => e.id == episode.id) ??
      true;

  /// Whether to offer to delete the recording in [playback]: played to the
  /// end, on the phone, and still online if it is wanted again.
  bool offersDelete(EpisodePlayback playback) {
    final episode = playback.episode;
    return playback.status == EpisodeStatus.completed &&
        downloadOf(episode)?.status == DownloadStatus.downloaded &&
        !_downloads.kept.value.contains(episode.id) &&
        isListed(episode);
  }

  /// Stops offering to delete [episode].
  void keep(Episode episode) => _downloads.keep(episode);

  StorageLimit get storageLimit => _downloads.storageLimit.value;

  /// False if [storageLimit] leaves no room for it.
  Future<bool> download(Episode episode) => _downloads.download(episode);
  Future<void> useMobileData(Episode episode) =>
      _downloads.useMobileData(episode);
  Future<void> cancel(Episode episode) => _downloads.cancel(episode);

  /// Stops [episode] first if it is in the player, which may be reading the
  /// file.
  Future<void> delete(Episode episode) async {
    if (_player.playback.value?.episode.id == episode.id) await _player.stop();
    await _downloads.delete(episode);
  }

  @override
  void dispose() {
    _downloads.downloads.removeListener(notifyListeners);
    _downloads.kept.removeListener(notifyListeners);
    super.dispose();
  }
}
