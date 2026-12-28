import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_player_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/library_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/download_button.dart';
import 'package:radiomadhuban/ui/programs/widgets/episode_row.dart';
import 'package:radiomadhuban/ui/programs/widgets/kind_chips.dart';
import 'package:radiomadhuban/ui/programs/widgets/list_heading.dart';
import 'package:radiomadhuban/ui/programs/widgets/program_row.dart';

/// What the listener started, follows and likes. Pull down to refresh.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.viewModel,
    required this.player,
    required this.downloads,
    required this.onOpen,
    required this.onOpenVideo,
    required this.onOpenDownloads,
    required this.playerBar,
  });

  final LibraryViewModel viewModel;
  final EpisodePlayerViewModel player;
  final EpisodeDownloadsViewModel downloads;
  final ValueChanged<Program> onOpen;
  final ValueChanged<Episode> onOpenVideo;
  final VoidCallback onOpenDownloads;

  /// Null until a recording is chosen.
  final Widget? playerBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final programs = viewModel.programs;
    final recordings = viewModel.recordings;
    final top = [
      if (viewModel.isEmpty)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.libraryEmpty,
            style: AppTheme.message,
            textAlign: TextAlign.center,
          ),
        ),
      if (viewModel.started.isNotEmpty) ...[
        ListHeading(l10n.libraryContinue),
        for (final episode in viewModel.started) _row(episode),
      ],
      if (viewModel.liked.isNotEmpty) ...[
        ListHeading(l10n.libraryLiked),
        for (final episode in viewModel.liked) _row(episode),
      ],
      if (programs.isNotEmpty) ListHeading(l10n.followingTitle),
      for (final recordings in programs)
        ProgramRow(
          recordings: recordings,
          artwork: viewModel.artworkOf(recordings.program.artwork),
          onTap: () => onOpen(recordings.program),
        ),
      if (recordings.isNotEmpty) ListHeading(l10n.followingLatest),
      if (viewModel.offersKinds)
        KindChips(chosen: viewModel.kind, onChoose: viewModel.choose),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.libraryTitle)),
      bottomNavigationBar: playerBar,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: viewModel.refresh,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: top.length + recordings.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, color: AppTheme.divider),
            itemBuilder: (_, index) => index < top.length
                ? top[index]
                : _row(recordings[index - top.length]),
          ),
        ),
      ),
    );
  }

  Widget _row(Episode episode) {
    return EpisodeRow(
      episode: episode,
      artwork: viewModel.artworkOf(episode.artwork),
      programme: episode.programme,
      status: player.statusOf(episode),
      onToggle: !player.canPlay
          ? null
          : episode.kind == EpisodeKind.video
          ? () => onOpenVideo(episode)
          : () => player.toggle(episode),
      download: downloads.downloadOf(episode),
      onUseMobileData: () => downloads.useMobileData(episode),
      downloadButton: downloads.canDownload(episode)
          ? DownloadButton(
              viewModel: downloads,
              episode: episode,
              onOpenDownloads: onOpenDownloads,
            )
          : null,
    );
  }
}
