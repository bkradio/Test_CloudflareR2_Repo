import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';
import 'package:radiomadhuban/domain/models/program.dart';

/// What fills the Programs screen.
enum ProgramsView { loading, list, empty, offline, failed }

/// The line above the list, when there is something to say.
enum ProgramsNote { sample, offline, failed }

/// Programs under one heading. [name] is null for those with no group.
typedef ProgramGroup = ({String? name, List<ProgramRecordings> programs});

/// The station's programs and albums.
class ProgramsViewModel extends ChangeNotifier {
  ProgramsViewModel({required this._episodes}) {
    _episodes.state.addListener(_onState);
    _sort();
    unawaited(_episodes.load());
  }

  final EpisodeRepository _episodes;

  EpisodeCatalog? _sorted;
  List<ProgramGroup> _groups = const [];

  /// Groups in the order the station first names them, and its order inside
  /// each. Programs with no group come last.
  List<ProgramGroup> get groups => _groups;

  List<ProgramRecordings> _albums = const [];

  /// In the station's order.
  List<ProgramRecordings> get albums => _albums;

  Uri? artworkOf(Program program) => _episodes.artworkUrl(program.artwork);

  ProgramsView get view {
    final (:catalog, :refresh) = _episodes.state.value;
    if (catalog != null) {
      return groups.isEmpty && albums.isEmpty
          ? ProgramsView.empty
          : ProgramsView.list;
    }
    return switch (refresh) {
      CatalogRefresh.offline => ProgramsView.offline,
      CatalogRefresh.failed => ProgramsView.failed,
      CatalogRefresh.running || CatalogRefresh.done => ProgramsView.loading,
    };
  }

  /// Null when the list is up to date.
  ProgramsNote? get note {
    if (_episodes.isSample) return ProgramsNote.sample;
    return switch (_episodes.state.value.refresh) {
      CatalogRefresh.offline => ProgramsNote.offline,
      CatalogRefresh.failed => ProgramsNote.failed,
      CatalogRefresh.running || CatalogRefresh.done => null,
    };
  }

  /// Pull to refresh, and Try again.
  Future<void> refresh() => _episodes.load();

  void _onState() {
    _sort();
    notifyListeners();
  }

  void _sort() {
    final catalog = _episodes.state.value.catalog;
    if (identical(catalog, _sorted)) return;
    _sorted = catalog;
    _albums = catalog?.byAlbum() ?? const [];
    final byName = <String, ProgramGroup>{};
    final ungrouped = <ProgramRecordings>[];
    for (final recordings
        in catalog?.byProgram() ?? const <ProgramRecordings>[]) {
      final name = recordings.program.group;
      if (name == null) {
        ungrouped.add(recordings);
      } else {
        byName
            .putIfAbsent(Program.keyOf(name), () => (name: name, programs: []))
            .programs
            .add(recordings);
      }
    }
    _groups = [
      ...byName.values,
      if (ungrouped.isNotEmpty) (name: null, programs: ungrouped),
    ];
  }

  @override
  void dispose() {
    _episodes.state.removeListener(_onState);
    super.dispose();
  }
}
