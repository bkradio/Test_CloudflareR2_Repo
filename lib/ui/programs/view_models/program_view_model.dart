import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/repositories/library_repository.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/program.dart';

/// The page of one program or album.
class ProgramViewModel extends ChangeNotifier {
  ProgramViewModel({
    required this._episodes,
    required this._library,
    required this.programKey,
  }) {
    _library.followed.addListener(notifyListeners);
    _episodes.state.addListener(_onState);
    _find();
  }

  final EpisodeRepository _episodes;
  final LibraryRepository _library;
  final String programKey;

  ProgramRecordings? _recordings;

  /// Null if there is no such program. One that a refresh removes stays
  /// until the page is left.
  ProgramRecordings? get recordings => _recordings;

  /// The picture of [episode], or the program's if it has none.
  Uri? artworkOf(Episode episode) => _episodes.artworkUrl(episode.artwork);

  Uri? get artwork => _episodes.artworkUrl(_recordings?.program.artwork);

  /// Not for recordings that are in no program.
  bool get canFollow => !(_recordings?.program.isOther ?? true);
  bool get isFollowed => _library.followed.value.contains(programKey);
  Future<void> toggleFollow() => _library.toggleFollow(programKey);

  Future<void> refresh() => _episodes.load();

  void _onState() {
    _find();
    notifyListeners();
  }

  void _find() {
    _recordings =
        _episodes.state.value.catalog?.withKey(programKey) ?? _recordings;
  }

  @override
  void dispose() {
    _library.followed.removeListener(notifyListeners);
    _episodes.state.removeListener(_onState);
    super.dispose();
  }
}
