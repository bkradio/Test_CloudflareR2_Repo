import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/view_models/programs_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/list_heading.dart';
import 'package:radiomadhuban/ui/programs/widgets/program_row.dart';

/// The station's programs, and its albums in a second tab if it has any.
/// Pull down to refresh.
class ProgramsScreen extends StatelessWidget {
  const ProgramsScreen({
    super.key,
    required this.viewModel,
    required this.onOpen,
    required this.onOpenSearch,
    required this.onOpenLibrary,
    required this.onOpenDownloads,
    required this.playerBar,
  });

  final ProgramsViewModel viewModel;
  final ValueChanged<Program> onOpen;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenDownloads;

  /// Null until a recording is chosen.
  final Widget? playerBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasAlbums = viewModel.albums.isNotEmpty;
    final hasTabs = hasAlbums && viewModel.groups.isNotEmpty;
    final screen = Scaffold(
      appBar: AppBar(
        title: Text(
          hasTabs
              ? l10n.recordingsTitle
              : hasAlbums
              ? l10n.albumsTitle
              : l10n.programsTitle,
        ),
        actions: [
          IconButton(
            onPressed: onOpenSearch,
            tooltip: l10n.searchTitle,
            icon: const Icon(Icons.search),
          ),
          IconButton(
            onPressed: onOpenLibrary,
            tooltip: l10n.libraryTitle,
            icon: const Icon(Icons.favorite_border),
          ),
          IconButton(
            onPressed: onOpenDownloads,
            tooltip: l10n.downloadsTitle,
            icon: const Icon(Icons.download_for_offline_outlined),
          ),
        ],
        bottom: hasTabs
            ? TabBar(
                tabs: [
                  Tab(text: l10n.programsTitle),
                  Tab(text: l10n.albumsTitle),
                ],
              )
            : null,
      ),
      bottomNavigationBar: playerBar,
      body: SafeArea(
        child: switch (viewModel.view) {
          ProgramsView.loading => const Center(
            child: CircularProgressIndicator(),
          ),
          ProgramsView.list => _content(l10n, hasTabs: hasTabs),
          ProgramsView.empty => _message(l10n, l10n.programsEmpty),
          ProgramsView.offline => _message(l10n, l10n.programsOffline),
          ProgramsView.failed => _message(l10n, l10n.programsFailed),
        },
      ),
    );
    return hasTabs ? DefaultTabController(length: 2, child: screen) : screen;
  }

  Widget _content(AppLocalizations l10n, {required bool hasTabs}) {
    final groups = viewModel.groups;
    // With no groups at all, a plain list needs no heading.
    final hasHeadings = groups.any((group) => group.name != null);
    final rows = [
      for (final group in groups) ...[
        if (hasHeadings) ListHeading(group.name ?? l10n.programsUngrouped),
        for (final recordings in group.programs)
          ProgramRow(
            recordings: recordings,
            artwork: viewModel.artworkOf(recordings.program),
            onTap: () => onOpen(recordings.program),
          ),
      ],
    ];
    final albums = viewModel.albums;
    final programList = _list('programs', rows.length, (index) => rows[index]);
    final albumList = _list('albums', albums.length, (index) {
      final ProgramRecordings(:program) = albums[index];
      return ProgramRow(
        recordings: albums[index],
        artwork: viewModel.artworkOf(program),
        onTap: () => onOpen(program),
      );
    });
    final note = switch (viewModel.note) {
      null => null,
      ProgramsNote.sample => l10n.programsNoteSample,
      ProgramsNote.offline => l10n.programsNoteOffline,
      ProgramsNote.failed => l10n.programsNoteFailed,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null)
          ColoredBox(
            color: AppTheme.blue50,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(note, style: AppTheme.episodeNote),
            ),
          ),
        Expanded(
          child: hasTabs
              ? TabBarView(children: [programList, albumList])
              : albums.isNotEmpty
              ? albumList
              : programList,
        ),
      ],
    );
  }

  /// Keeps its place under [name] when the other tab is shown.
  Widget _list(String name, int count, Widget Function(int index) row) {
    return RefreshIndicator(
      onRefresh: viewModel.refresh,
      child: ListView.separated(
        key: PageStorageKey(name),
        // So a short list can be pulled down too.
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: AppTheme.divider),
        itemBuilder: (_, index) => row(index),
      ),
    );
  }

  Widget _message(AppLocalizations l10n, String text) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          spacing: 16,
          children: [
            Text(text, style: AppTheme.message, textAlign: TextAlign.center),
            FilledButton(
              onPressed: viewModel.refresh,
              child: Text(l10n.tryAgain),
            ),
          ],
        ),
      ),
    );
  }
}
