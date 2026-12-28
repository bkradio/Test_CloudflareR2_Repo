import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode_playback.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_downloads_view_model.dart';
import 'package:radiomadhuban/ui/programs/view_models/episode_player_view_model.dart';
import 'package:radiomadhuban/ui/programs/widgets/artwork.dart';
import 'package:radiomadhuban/ui/programs/widgets/download_button.dart';
import 'package:radiomadhuban/ui/programs/widgets/play_button.dart';
import 'package:radiomadhuban/ui/programs/widgets/seek_bar.dart';

/// The chosen recording: its picture, program, seek bar and buttons.
class EpisodePlayerBar extends StatelessWidget {
  const EpisodePlayerBar({
    super.key,
    required this.viewModel,
    required this.downloads,
    required this.playback,
    this.onOpenDownloads,
  });

  final EpisodePlayerViewModel viewModel;
  final EpisodeDownloadsViewModel downloads;
  final EpisodePlayback playback;

  /// Null on the Downloads screen itself.
  final VoidCallback? onOpenDownloads;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isLiked = viewModel.isLiked(playback.episode);
    final who = [?playback.episode.programme, ?playback.episode.rj];
    // Any larger and the player would hide the whole list on a small phone.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Material(
        color: AppTheme.blue50,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    Artwork(url: playback.artwork, size: 48),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            playback.episode.title,
                            style: AppTheme.playerTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (who.isNotEmpty)
                            Text(
                              who.join(' · '),
                              style: AppTheme.episodeDetail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    if (downloads.canDownload(playback.episode))
                      DownloadButton(
                        viewModel: downloads,
                        episode: playback.episode,
                        onOpenDownloads: onOpenDownloads,
                      ),
                  ],
                ),
                if (playback.status == EpisodeStatus.failed)
                  Text(l10n.playFailed, style: AppTheme.playerError),
                if (downloads.offersDelete(playback)) _deleteOffer(l10n),
                SeekBar(
                  // A drag never carries over to the next recording.
                  key: ValueKey(playback.episode.id),
                  position: viewModel.position,
                  duration: playback.duration,
                  onSeek: viewModel.seek,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    PopupMenuButton<double>(
                      onSelected: viewModel.setSpeed,
                      tooltip: l10n.speed,
                      initialValue: viewModel.speed,
                      itemBuilder: (_) => [
                        for (final speed in EpisodePlayerViewModel.speeds)
                          PopupMenuItem(
                            value: speed,
                            child: Text(l10n.speedTimes(speed)),
                          ),
                      ],
                      child: Text(l10n.speedTimes(viewModel.speed)),
                    ),
                    IconButton(
                      onPressed: viewModel.back,
                      tooltip: l10n.back15,
                      icon: const Icon(Icons.fast_rewind),
                    ),
                    PlayButton(
                      status: playback.status,
                      onPressed: () => viewModel.toggle(playback.episode),
                    ),
                    IconButton(
                      onPressed: viewModel.forward,
                      tooltip: l10n.forward30,
                      icon: const Icon(Icons.fast_forward),
                    ),
                    IconButton(
                      onPressed: () => viewModel.toggleLike(playback.episode),
                      tooltip: isLiked ? l10n.unlike : l10n.like,
                      icon: Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                      ),
                    ),
                    Builder(
                      builder: (context) => IconButton(
                        onPressed: () => _share(context),
                        tooltip: l10n.share,
                        icon: const Icon(Icons.share),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _share(BuildContext button) {
    final box = button.findRenderObject()! as RenderBox;
    viewModel.share(
      playback.episode,
      origin: box.localToGlobal(Offset.zero) & box.size,
    );
  }

  /// The question comes here and not in a dialog: a recording often ends
  /// with the phone locked, and nothing should be in the way afterwards.
  Widget _deleteOffer(AppLocalizations l10n) {
    final episode = playback.episode;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.finishedDeleteOffer, style: AppTheme.episodeNote),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => downloads.keep(episode),
                child: Text(l10n.keep),
              ),
              TextButton(
                onPressed: () => downloads.delete(episode),
                child: Text(l10n.delete),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
