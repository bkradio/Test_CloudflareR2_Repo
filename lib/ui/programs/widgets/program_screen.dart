import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_player_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/program_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/artwork.dart';
import 'package:radiomadhuban/ui/programs/widgets/download_button.dart';
import 'package:radiomadhuban/ui/programs/widgets/episode_row.dart';

/// One program or album and its recordings. Pull down to refresh.
class ProgramScreen extends StatelessWidget {
  const ProgramScreen({
    super.key,
    required this.viewModel,
    required this.player,
    required this.downloads,
    required this.onOpenVideo,
    required this.onOpenDownloads,
    required this.playerBar,
  });

  final ProgramViewModel viewModel;
  final EpisodePlayerViewModel player;
  final EpisodeDownloadsViewModel downloads;
  final ValueChanged<Episode> onOpenVideo;
  final VoidCallback onOpenDownloads;

  /// Null until a recording is chosen.
  final Widget? playerBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recordings = viewModel.recordings;
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: playerBar,
      body: SafeArea(
        child: recordings == null
            ? Center(child: Text(l10n.programsEmpty, style: AppTheme.message))
            : _list(l10n, recordings),
      ),
    );
  }

  Widget _list(AppLocalizations l10n, ProgramRecordings recordings) {
    final ProgramRecordings(:program, :episodes) = recordings;
    return RefreshIndicator(
      onRefresh: viewModel.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: episodes.length + 1,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: AppTheme.divider),
        itemBuilder: (_, index) => index == 0
            ? _header(l10n, program, isEmpty: episodes.isEmpty)
            : _row(program, episodes[index - 1]),
      ),
    );
  }

  Widget _header(
    AppLocalizations l10n,
    Program program, {
    required bool isEmpty,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 16,
            children: [
              Artwork(
                url: viewModel.artwork,
                size: 104,
                icon: program.isAlbum ? Icons.folder : Icons.radio,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        program.isOther ? l10n.programOther : program.name,
                        style: AppTheme.programTitle,
                      ),
                    ),
                    if (program.rj case final rj?)
                      Text(rj, style: AppTheme.episodeDetail),
                    if (program.broadcastTime case final time?)
                      Text(
                        l10n.programTime(time),
                        style: AppTheme.episodeDetail,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (viewModel.canFollow)
            viewModel.isFollowed
                ? FilledButton.tonalIcon(
                    onPressed: viewModel.toggleFollow,
                    icon: const Icon(Icons.check),
                    label: Text(l10n.followingTitle),
                  )
                : OutlinedButton.icon(
                    onPressed: viewModel.toggleFollow,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.followProgram),
                  ),
          if (program.description case final text?)
            Text(text, style: AppTheme.episodeDetail),
          if (isEmpty) Text(l10n.programsEmpty, style: AppTheme.message),
        ],
      ),
    );
  }

  Widget _row(Program program, Episode episode) {
    final isVideo = episode.kind == EpisodeKind.video;
    return EpisodeRow(
      key: ValueKey(episode.id),
      episode: episode,
      artwork: viewModel.artworkOf(episode),
      programRj: program.rj,
      status: player.statusOf(episode),
      onToggle: !player.canPlay
          ? null
          : isVideo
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
