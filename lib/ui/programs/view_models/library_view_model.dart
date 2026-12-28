import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_player_repository.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/repositories/library_repository.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/ui/programs/view_models/kind_filter.dart';

/// My library: what the listener started, follows and likes.
class LibraryViewModel extends ChangeNotifier {
  LibraryViewModel({
    required this._library,
    required this._episodes,
    required this._player,
  }) {
    _library.followed.addListener(_onChange);
    _library.liked.addListener(_onChange);
    _player.places.addListener(_onChange);
    _episodes.state.addListener(_onChange);
    _update();
  }

  final LibraryRepository _library;
  final EpisodeRepository _episodes;
  final EpisodePlayerRepository _player;
  final _filter = KindFilter();

  List<Episode> _started = const [];
  List<ProgramRecordings> _programs = const [];
  List<Episode> _recordings = const [];
  List<Episode> _liked = const [];

  /// Started and not finished, the latest first (OND-04).
  List<Episode> get started => _started;

  /// Followed programs, then followed podcasts, in the station's order.
  List<ProgramRecordings> get programs => _programs;

  /// Of everything followed, newest first; those without a date last.
  List<Episode> get recordings => [
    for (final episode in _recordings)
      if (_filter.shows(episode.kind)) episode,
  ];

  /// The latest liked first.
  List<Episode> get liked => _liked;

  bool get isEmpty => _started.isEmpty && _programs.isEmpty && _liked.isEmpty;

  /// Whether [recordings] has both audio and video.
  bool get offersKinds => _filter.isOffered;

  /// Null for all.
  EpisodeKind? get kind => _filter.chosen;
  void choose(EpisodeKind? kind) {
    _filter.chosen = kind;
    notifyListeners();
  }

  Uri? artworkOf(String? path) => _episodes.artworkUrl(path);

  Future<void> refresh() => _episodes.load();

  void _onChange() {
    _update();
    notifyListeners();
  }

  void _update() {
    final catalog = _episodes.state.value.catalog;
    if (catalog == null) return;
    final byId = catalog.byId();
    List<Episode> latest(Iterable<String> ids) => [
      for (final id in ids.toList().reversed) ?byId[id],
    ];
    _started = latest(_player.places.value.keys);
    _liked = latest(_library.liked.value);
    _programs = catalog.withKeys(_library.followed.value);
    _recordings = catalog.latestOf(_programs);
    _filter.update(_recordings.map((episode) => episode.kind));
  }

  @override
  void dispose() {
    _library.followed.removeListener(_onChange);
    _library.liked.removeListener(_onChange);
    _player.places.removeListener(_onChange);
    _episodes.state.removeListener(_onChange);
    super.dispose();
  }
}
