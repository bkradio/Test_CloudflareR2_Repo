import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/episodes/catalog_source.dart';
import 'package:radiomadhuban/data/services/episodes/saved_catalog_store.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

/// How the last refresh ended.
enum CatalogRefresh { running, done, offline, failed }

/// The list the app shows ([catalog], null when there is none) and how the
/// last refresh went.
typedef CatalogState = ({EpisodeCatalog? catalog, CatalogRefresh refresh});

/// The station's recordings, as ViewModels see them.
///
/// The copy saved on the phone shows at once, and the downloaded one
/// replaces it. A failed download never removes a list already showing.
class EpisodeRepository {
  /// [saved] is null for the sample list, which must never be kept as if it
  /// were the station's.
  EpisodeRepository(
    this._source, {
    this._saved,
    this._baseUrl,
    this.isSample = false,
  });

  final CatalogSource _source;
  final SavedCatalogStore? _saved;

  /// The bucket's address; null with the sample list, which has no files.
  final Uri? _baseUrl;

  /// The address of the picture at [path] in the bucket, if there is one.
  Uri? artworkUrl(String? path) {
    final baseUrl = _baseUrl;
    if (baseUrl == null || path == null) return null;
    return MediaConfig.fileUrl(baseUrl, path);
  }

  /// True while the app shows its built-in sample list.
  final bool isSample;

  final _state = ValueNotifier<CatalogState>((
    catalog: null,
    refresh: CatalogRefresh.running,
  ));

  Future<void>? _loading;

  ValueListenable<CatalogState> get state => _state;

  /// Loads or refreshes the list. Calls at the same time share one download.
  /// Never throws.
  Future<void> load() => _loading ??= _load().whenComplete(() {
    _loading = null;
  });

  Future<void> _load() async {
    _show(_state.value.catalog, CatalogRefresh.running);
    if (_state.value.catalog == null) {
      final saved = await _saved?.load();
      if (saved != null) _show(saved, CatalogRefresh.running);
    }
    switch (await _source.download()) {
      case CatalogDownloaded(:final catalog):
        _show(catalog, CatalogRefresh.done);
        await _saved?.save(catalog);
      case CatalogUnreachable():
        _show(_state.value.catalog, CatalogRefresh.offline);
      case CatalogRejected():
        _show(_state.value.catalog, CatalogRefresh.failed);
    }
  }

  void _show(EpisodeCatalog? catalog, CatalogRefresh refresh) =>
      _state.value = (catalog: catalog, refresh: refresh);
}
