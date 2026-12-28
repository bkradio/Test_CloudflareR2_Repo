import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/formatting/episode_text.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';
import 'package:radiomadhuban/ui/programs/widgets/artwork.dart';
import 'package:radiomadhuban/ui/programs/widgets/expandable_text.dart';
import 'package:radiomadhuban/ui/programs/widgets/play_button.dart';

/// One recording on its program's page: its name, then whatever else the
/// catalogue gives.
class EpisodeRow extends StatelessWidget {
  const EpisodeRow({
    super.key,
    required this.episode,
    this.artwork,
    this.programRj,
    this.programme,
    this.sizeBytes,
    this.status,
    this.onToggle,
    this.download,
    this.onUseMobileData,
    this.downloadButton,
  });

  final Episode episode;

  /// Its own picture or the program's.
  final Uri? artwork;

  /// The program's usual RJ, shown above the list. The row names only
  /// another one.
  final String? programRj;

  /// The program's name, where the list mixes programs.
  final String? programme;

  /// The size on the phone, instead of the catalogue's.
  final int? sizeBytes;

  /// Null unless this is the chosen recording.
  final EpisodeStatus? status;

  /// Null when it can't be played, and then there is no button.
  final VoidCallback? onToggle;

  /// Null when it was never downloaded.
  final EpisodeDownload? download;

  /// Offered while the download waits for Wi-Fi.
  final VoidCallback? onUseMobileData;

  /// Null when it can't be downloaded.
  final Widget? downloadButton;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVideo = episode.kind == EpisodeKind.video;
    final aired = switch (episode.broadcastAt) {
      null => null,
      final at when at.hasTime => l10n.broadcastDateTime(
        at.wallClock,
        at.wallClock,
      ),
      final at => l10n.broadcastDate(at.wallClock),
    };
    final file = [
      isVideo ? l10n.video : l10n.audio,
      if (episode.duration case final duration?) durationText(duration),
      if (sizeBytes ?? episode.sizeBytes case final bytes?)
        l10n.fileSizeMegabytes(megabytesText(bytes)),
    ];
    final onToggle = this.onToggle;
    final downloadNote = switch (download?.status) {
      DownloadStatus.waitingForWifi => l10n.downloadWaitingForWifi,
      DownloadStatus.downloaded => l10n.downloaded,
      DownloadStatus.failed => l10n.downloadFailed,
      DownloadStatus.waiting || DownloadStatus.running || null => null,
    };
    final text = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(episode.title, style: AppTheme.episodeTitle),
          for (final line in [
            [?programme],
            [
              if (episode.number case final number?) l10n.episodeNumber(number),
              if (episode.rj != programRj) ?episode.rj,
            ],
            [if (episode.guest case final guest?) l10n.episodeGuest(guest)],
            [?aired],
          ])
            if (line.isNotEmpty)
              Text(line.join(' · '), style: AppTheme.episodeDetail),
          Text.rich(
            TextSpan(
              children: [
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(
                    isVideo ? Icons.videocam_outlined : Icons.headphones,
                    size: 16,
                    color: AppTheme.grey,
                  ),
                ),
                TextSpan(text: ' ${file.join(' · ')}'),
              ],
            ),
            style: AppTheme.episodeDetail,
          ),
          if (downloadNote != null)
            Text(
              downloadNote,
              style: download?.status == DownloadStatus.failed
                  ? AppTheme.playerError
                  : AppTheme.episodeNote,
            ),
        ],
      ),
    );
    return InkWell(
      onTap: onToggle,
      excludeFromSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 12,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Artwork(url: artwork, size: 56),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text,
                  if (episode.description case final description?)
                    ExpandableText(description, style: AppTheme.episodeDetail),
                  if (download?.status == DownloadStatus.waitingForWifi)
                    TextButton(
                      onPressed: onUseMobileData,
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: Text(l10n.downloadUseMobileData),
                    ),
                ],
              ),
            ),
            Column(
              children: [
                if (onToggle != null)
                  PlayButton(status: status, onPressed: onToggle),
                ?downloadButton,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
