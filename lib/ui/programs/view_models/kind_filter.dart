import 'package:radiomadhuban/domain/models/episode.dart';

/// Shows all recordings of a list, or only its audio or video.
class KindFilter {
  EpisodeKind? _chosen;
  bool _isMixed = false;

  /// Whether there is anything to choose between.
  bool get isOffered => _isMixed;

  /// Null for all.
  EpisodeKind? get chosen => _isMixed ? _chosen : null;
  set chosen(EpisodeKind? kind) => _chosen = kind;

  /// Call with every kind in the list each time it changes.
  void update(Iterable<EpisodeKind> kinds) =>
      _isMixed = kinds.toSet().length > 1;

  bool shows(EpisodeKind kind) => chosen == null || chosen == kind;
}
