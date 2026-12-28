import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_download_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/repositories/library_repository.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/domain/search/catalog_search.dart';

/// Where to search.
enum SearchScope { programs, podcasts, library }

/// The programs or podcasts, and the recordings, found in one scope.
typedef ScopeResults = ({
  List<SearchHit<ProgramRecordings>> programs,
  List<SearchHit<Episode>> episodes,
});

/// Searches the list already on the phone, so it works offline and what is
/// typed is never sent anywhere.
class SearchViewModel extends ChangeNotifier {
  SearchViewModel({
    required this._episodes,
    required this._library,
    required this._downloads,
  }) {
    _episodes.state.addListener(_onCatalog);
    _downloads.downloads.addListener(_onDownloads);
    _library.followed.addListener(notifyListeners);
    _library.liked.addListener(notifyListeners);
    _library.searches.addListener(notifyListeners);
    _read();
  }

  final EpisodeRepository _episodes;
  final LibraryRepository _library;
  final EpisodeDownloadRepository _downloads;

  EpisodeCatalog? _catalog;
  Set<String> _downloaded = const {};
  late CatalogSearch _search;

  String _query = '';
  SearchResults? _results;
  SearchScope _scope = SearchScope.programs;

  SearchScope get scope => _scope;
  set scope(SearchScope scope) {
    _scope = scope;
    notifyListeners();
  }

  /// What was typed. Results follow at once.
  String get query => _query;
  set query(String text) {
    _query = text;
    _find();
    notifyListeners();
  }

  /// Null until enough is typed.
  SearchResults? get results => _results;

  /// Results in [scope]. The same words can be tried in another scope, so
  /// a screen can show how many each has.
  ScopeResults resultsIn(SearchScope scope) {
    final results = _results;
    if (results == null) return (programs: const [], episodes: const []);
    return switch (scope) {
      SearchScope.programs => (
        programs: results.programs,
        episodes: results.programEpisodes,
      ),
      SearchScope.podcasts => (
        programs: results.podcasts,
        episodes: results.podcastEpisodes,
      ),
      SearchScope.library => _inLibrary(results),
    };
  }

  int countIn(SearchScope scope) {
    final (:programs, :episodes) = resultsIn(scope);
    return programs.length + episodes.length;
  }

  /// The latest first.
  List<String> get recent => _library.searches.value.toList().reversed.toList();

  /// Call when the search was of use: a result opened, or Search pressed.
  Future<void> remember() async {
    if (_results != null) await _library.addSearch(_query.trim());
  }

  Future<void> clearRecent() => _library.clearSearches();

  Uri? artworkOf(String? path) => _episodes.artworkUrl(path);

  ScopeResults _inLibrary(SearchResults results) {
    final followed = _library.followed.value;
    final kept = {..._library.liked.value, ..._downloaded};
    // One in a program and a podcast is found twice.
    final episodes = <String, SearchHit<Episode>>{};
    for (final hit in [
      ...results.programEpisodes,
      ...results.podcastEpisodes,
      ...results.savedEpisodes,
    ]) {
      if (kept.contains(hit.item.id)) {
        episodes.putIfAbsent(hit.item.id, () => hit);
      }
    }
    return (
      programs: [
        for (final hit in [...results.programs, ...results.podcasts])
          if (followed.contains(hit.item.program.key)) hit,
      ]..sort((a, b) => b.score.compareTo(a.score)),
      episodes: episodes.values.toList()
        ..sort((a, b) => b.score.compareTo(a.score)),
    );
  }

  void _onCatalog() {
    if (identical(_episodes.state.value.catalog, _catalog)) return;
    _read();
    notifyListeners();
  }

  /// Progress arrives often; only a new or deleted download matters here.
  void _onDownloads() {
    if (setEquals(_downloadedNow(), _downloaded)) return;
    _read();
    notifyListeners();
  }

  Set<String> _downloadedNow() => {
    for (final MapEntry(key: id, value: download)
        in _downloads.downloads.value.entries)
      if (download.status == DownloadStatus.downloaded) id,
  };

  void _read() {
    _catalog = _episodes.state.value.catalog;
    _downloaded = _downloadedNow();
    _search = CatalogSearch(
      _catalog ?? const EpisodeCatalog([]),
      saved: [
        for (final id in _downloaded) ?_downloads.downloads.value[id]?.episode,
      ],
    );
    _find();
  }

  void _find() =>
      _results = CatalogSearch.isEnough(_query) ? _search.find(_query) : null;

  @override
  void dispose() {
    _episodes.state.removeListener(_onCatalog);
    _downloads.downloads.removeListener(_onDownloads);
    _library.followed.removeListener(notifyListeners);
    _library.liked.removeListener(notifyListeners);
    _library.searches.removeListener(notifyListeners);
    super.dispose();
  }
}
