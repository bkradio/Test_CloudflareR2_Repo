import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_download_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';
import 'package:radiomadhuban/ui/programs/view_models/kind_filter.dart';

/// One row. [episode] is null only when nothing is known about the
/// recording but its [id].
typedef DownloadEntry = ({
  String id,
  Episode? episode,
  EpisodeDownload download,
  Uri? artwork,
});

/// Everything downloaded or on its way (the main app's OND-19), the Wi-Fi
/// setting (OND-20) and the storage limit.
class DownloadsViewModel extends ChangeNotifier {
  DownloadsViewModel({required this._downloads, required this._episodes}) {
    _downloads.downloads.addListener(_onChange);
    _downloads.wifiOnly.addListener(notifyListeners);
    _downloads.storageLimit.addListener(notifyListeners);
    _episodes.state.addListener(_onChange);
    _update();
  }

  final EpisodeDownloadRepository _downloads;
  final EpisodeRepository _episodes;

  EpisodeCatalog? _catalog;
  Map<String, Episode> _listed = const {};
  List<DownloadEntry> _entries = const [];
  final _filter = KindFilter();

  bool get isEmpty => _entries.isEmpty;

  /// Unfinished ones first, then by title; only those of [kind].
  List<DownloadEntry> get entries => [
    for (final entry in _entries)
      if (_filter.shows(_kindOf(entry))) entry,
  ];

  /// Whether there are both audio and video downloads.
  bool get offersKinds => _filter.isOffered;

  /// Null for all.
  EpisodeKind? get kind => _filter.chosen;
  void choose(EpisodeKind? kind) {
    _filter.chosen = kind;
    notifyListeners();
  }

  static EpisodeKind _kindOf(DownloadEntry entry) =>
      entry.episode?.kind ?? EpisodeKind.audio;

  /// How many are finished, and the space they take.
  ({int count, int bytes}) get stored {
    final finished = _entries.where(
      (entry) => entry.download.status == DownloadStatus.downloaded,
    );
    return (
      count: finished.length,
      bytes: finished.fold(0, (sum, e) => sum + (e.download.sizeBytes ?? 0)),
    );
  }

  bool get wifiOnly => _downloads.wifiOnly.value;
  Future<void> setWifiOnly(bool value) => _downloads.setWifiOnly(value);

  StorageLimit get storageLimit => _downloads.storageLimit.value;
  Future<void> setStorageLimit(StorageLimit limit) =>
      _downloads.setStorageLimit(limit);

  void _onChange() {
    _update();
    notifyListeners();
  }

  void _update() {
    // Progress arrives often, the catalogue rarely.
    final catalog = _episodes.state.value.catalog;
    if (!identical(catalog, _catalog)) {
      _catalog = catalog;
      _listed = catalog?.byId() ?? const {};
    }
    _entries = [
      for (final MapEntry(key: id, value: download)
          in _downloads.downloads.value.entries)
        _entry(id, download),
    ]..sort(_compare);
    _filter.update(_entries.map(_kindOf));
  }

  /// The station's list wins, as it may have been corrected since.
  DownloadEntry _entry(String id, EpisodeDownload download) {
    final episode = _listed[id] ?? download.episode;
    return (
      id: id,
      episode: episode,
      download: download,
      artwork: download.artwork ?? _episodes.artworkUrl(episode?.artwork),
    );
  }

  static int _compare(DownloadEntry a, DownloadEntry b) {
    int group(DownloadEntry entry) =>
        entry.download.status == DownloadStatus.downloaded ? 1 : 0;
    final byGroup = group(a).compareTo(group(b));
    if (byGroup != 0) return byGroup;
    final byTitle = (a.episode?.title ?? '').toLowerCase().compareTo(
      (b.episode?.title ?? '').toLowerCase(),
    );
    return byTitle != 0 ? byTitle : a.id.compareTo(b.id);
  }

  @override
  void dispose() {
    _downloads.downloads.removeListener(_onChange);
    _downloads.wifiOnly.removeListener(notifyListeners);
    _downloads.storageLimit.removeListener(notifyListeners);
    _episodes.state.removeListener(_onChange);
    super.dispose();
  }
}
